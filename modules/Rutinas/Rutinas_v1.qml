import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore

// Panel de rutinas de movete: una personal trainer que va dictando la rutina con TTS.
// Las rutinas son archivos JSON en la carpeta rutinas/ con el nombre <Usuario>_<numero>.json
// El usuario es el que se registró en movete (apps.usuario).
// Al tocar Terminar, se registran en la base de movete las series completadas.
Rectangle {
    id: r
    color: 'black'
    visible: false

    property real fs: Math.min(r.width, r.height) * 0.05
    //Márgenes por si Android igual muestra la barra de arriba o los botones de abajo
    property real mArriba: r.fs * 0.4 + SafeArea.margins.top
    property real mAbajo: r.fs * 0.6 + SafeArea.margins.bottom
    property string vista: 'lista'      // 'lista' o 'clase'
    property string usuario: apps.usuario

    // ---------- Rutina elegida ----------
    property var listaRutinas: []       // [{archivo, ruta, nombre, resumen, datos}]
    property string archivo: ''         // ej: Ricardo_1.json
    property string nombreRutina: ''
    property var rutina: []             // ejercicios
    property int segDescanso: 30
    property var listaSeries: armarLista(rutina)
    property int totalSeries: listaSeries.length
    property var hechasFlags: []        // true en cada serie completada (para registrar)
    property int hechas: contarHechas(hechasFlags)
    property int serieActual: -1
    property int serieGuardada: 0
    property int porcentaje: totalSeries > 0 ? Math.round(100 * hechas / totalSeries) : 0

    // ---------- Velocidad ----------
    property var nombresVel: ['Lento', 'Normal', 'Rápido']
    property var factoresVel: [1.5, 1.0, 0.7]     // multiplica los tiempos de cada repetición
    property var ratesVel: [-0.25, 0.0, 0.25]     // velocidad de la voz
    property int velocidad: cfg.velocidad
    onVelocidadChanged: {
        if (tts) { try { tts.rate = ratesVel[velocidad] } catch (e) { } }
        cfg.velocidad = velocidad
    }

    Settings {
        id: cfg
        category: 'movete_rutinas'
        property string datos: '{}'     // { "Ricardo_1.json": {serie, hechas:[índices]} }
        property int velocidad: 1
    }

    // ---------- Estado de la clase ----------
    property var pasos: []
    property int pasoActual: -1
    property bool enMarcha: false
    property bool pausado: false
    property string titulo: ''
    property string mensaje: ''

    // ---------- Voz ----------
    property var tts: null
    property string pendiente: ''
    property bool esperandoVoz: false
    property bool vozEmpezo: false

    // =====================================================================
    // Apertura, lista de rutinas y elección
    // =====================================================================
    function abrir() {
        r.visible = true
        if (!tts) crearTts()
        cargarLista()
        vista = 'lista'
        if (listaRutinas.length > 0)
            hablar('Hola, ' + usuario + '. Elegí una rutina.')
        else
            hablar('Hola, ' + usuario + '. Todavía no tenés rutinas.')
    }

    function cerrar() {
        detener()
        r.visible = false
    }

    function cargarLista() {
        let l = []
        let pre = (usuario + '_').toLowerCase()
        let archivos = []
        try { archivos = unik.getFileList('./rutinas', ['*.json']) } catch (e) { archivos = [] }
        for (let i = 0; i < archivos.length; i++) {
            let ruta = '' + archivos[i]
            let nom = ruta.split('/').pop()
            if (nom.toLowerCase().indexOf(pre) !== 0) continue
            let txt = unik.getFile(ruta)
            let d = null
            try { d = JSON.parse(txt) } catch (e) { d = null }
            if (!d || !d.ejercicios || d.ejercicios.length === 0) continue
            let partes = []
            for (let k = 0; k < d.ejercicios.length; k++) {
                let ej = d.ejercicios[k]
                partes.push(ej.series + 'x' + ej.reps + (ej.unidad === 'segundos' ? ' seg' : '') + ' ' + ej.nombre)
            }
            let num = parseInt(nom.slice(pre.length)) || 0
            l.push({ archivo: nom, ruta: ruta, num: num,
                     nombre: d.nombre ? d.nombre : nom.replace('.json', ''),
                     descripcion: d.descripcion ? d.descripcion : '',
                     resumen: partes.join(', '), datos: d })
        }
        l.sort(function (a, b) { return a.num - b.num })
        listaRutinas = l
    }

    function leerDatos() {
        try { return JSON.parse(cfg.datos) } catch (e) { return {} }
    }
    function guardar() {
        if (archivo === '') return
        let d = leerDatos()
        let idx = []
        for (let i = 0; i < hechasFlags.length; i++) if (hechasFlags[i]) idx.push(i)
        d[archivo] = { serie: serieGuardada, hechas: idx }
        cfg.datos = JSON.stringify(d)
    }

    function elegirRutina(item) {
        detener()
        archivo = item.archivo
        nombreRutina = item.nombre
        segDescanso = item.datos.segDescanso > 0 ? item.datos.segDescanso : 30
        rutina = item.datos.ejercicios
        // progreso guardado (si la app se cerró a medio camino)
        let d = leerDatos()[archivo] || {}
        let f = []
        for (let i = 0; i < totalSeries; i++) f.push(false)
        if (d.hechas) for (let j = 0; j < d.hechas.length; j++) if (d.hechas[j] < totalSeries) f[d.hechas[j]] = true
        hechasFlags = f
        serieGuardada = (d.serie > 0 && d.serie < totalSeries) ? d.serie : 0
        serieActual = -1
        vista = 'clase'
        titulo = nombreRutina
        if (serieGuardada > 0) {
            mensaje = 'La última vez quedaste en ' + listaSeries[serieGuardada].etiqueta +
                      '. Tocá Empezar para seguir desde ahí, o elegí una serie de la lista.'
        } else {
            mensaje = 'Tocá Empezar cuando estés listo.'
        }
        hablar(titulo + '. ' + mensaje)
    }

    function volverALista() {
        detener()
        vista = 'lista'
        cargarLista()
    }

    function armarLista(rr) {
        let l = []
        if (!rr) return l
        for (let i = 0; i < rr.length; i++) {
            for (let s = 1; s <= rr[i].series; s++) {
                let nom = rr[i].nombre.charAt(0).toUpperCase() + rr[i].nombre.slice(1)
                l.push({ ej: i, s: s, n: rr[i].series,
                         etiqueta: nom + ', serie ' + s + ' de ' + rr[i].series })
            }
        }
        return l
    }
    function contarHechas(f) {
        let c = 0
        for (let i = 0; i < f.length; i++) if (f[i]) c++
        return c
    }
    function marcarHecha(k) {
        let f = hechasFlags.slice()
        f[k] = true
        hechasFlags = f
    }

    // =====================================================================
    // Voz
    // =====================================================================
    function crearTts() {
        try {
            tts = Qt.createQmlObject('import QtTextToSpeech; TextToSpeech { }', r, 'tts')
            try { tts.locale = Qt.locale('es_AR') } catch (e) { }
            try { tts.rate = ratesVel[velocidad] } catch (e) { }
            tts.stateChanged.connect(alCambiarVoz)
        } catch (e) {
            tts = null
            mensaje = 'Falta el módulo Qt TextToSpeech en Runik.'
            console.log('movete rutinas: ' + e)
        }
    }

    // Estados de TextToSpeech: 0 Ready, 1 Speaking, 2 Paused, 3 Error, 4 Synthesizing
    function alCambiarVoz() {
        if (!tts) return
        if (tts.state === 0 && pendiente !== '') {
            let t = pendiente
            pendiente = ''
            vozEmpezo = false
            tts.say(t)
            return
        }
        if (tts.state === 1) vozEmpezo = true
        if (tts.state === 0 && esperandoVoz && vozEmpezo) {
            esperandoVoz = false
            programarSiguiente()
        }
        if (tts.state === 3 && esperandoVoz) {
            esperandoVoz = false
            timerVoz.stop()
            tmr.interval = estimarMs(pasos[pasoActual].decir) + esperaDe(pasos[pasoActual])
            tmr.start()
        }
    }

    function estimarMs(t) { return Math.max(800, t.length * 70 * factoresVel[velocidad]) }
    function esperaDe(p) { return p.fijo ? p.espera : Math.round(p.espera * factoresVel[velocidad]) }

    // Habla sin avanzar la rutina (saludos, avisos)
    function hablar(t) {
        if (!tts) return
        if (tts.state === 0 || tts.state === 1) {
            vozEmpezo = false
            tts.say(t)
        } else {
            pendiente = t
        }
    }

    // Dice un paso de la rutina y, al terminar, programa el siguiente
    function decir(t) {
        esperandoVoz = true
        vozEmpezo = false
        if (!tts || tts.state === 3) {
            esperandoVoz = false
            tmr.interval = estimarMs(t) + esperaDe(pasos[pasoActual])
            tmr.start()
            return
        }
        if (tts.state === 0) tts.say(t)
        else pendiente = t
        timerVoz.interval = estimarMs(t) * 3 + 5000   // por si el motor nunca avisa
        timerVoz.restart()
    }

    function programarSiguiente() {
        timerVoz.stop()
        if (!enMarcha || pausado) return
        tmr.interval = Math.max(1, esperaDe(pasos[pasoActual]))
        tmr.start()
    }

    // =====================================================================
    // Armado de los pasos
    // =====================================================================
    // ej: "tres series de 10 abdominales" o "una serie de 30 segundos de sentadilla contra la pared"
    function descEj(ej, series) {
        let s = series === undefined ? ej.series : series
        return (s === 1 ? 'una serie de ' : numero(s) + ' series de ') + ej.reps +
               (ej.unidad === 'segundos' ? ' segundos de ' : ' ') + ej.nombre
    }
    function numero(n) {
        return ['cero', 'una', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho', 'nueve', 'diez'][n] || ('' + n)
    }

    // desde: índice en listaSeries. Si comienzo es true, hace la presentación completa.
    function armarPasos(desde, comienzo) {
        let p = []
        function add(o) { p.push(o) }
        let rr = rutina
        let L = listaSeries

        if (comienzo) {
            add({ decir: 'Preparado', espera: 900, titulo: 'Preparado...' })
            add({ decir: 'Listo', espera: 900, titulo: 'Listo...' })
            add({ decir: '¡Ya!', espera: 1200, titulo: '¡Ya!' })
            let partes = []
            for (let i = 0; i < rr.length; i++)
                partes.push(descEj(rr[i]))
            let resumen = partes.length > 1
                ? partes.slice(0, -1).join(', ') + ' y ' + partes[partes.length - 1]
                : partes[0]
            add({ decir: 'Vamos, ' + usuario + '. Hoy hacemos ' + resumen + '. Entre serie y serie descansamos ' +
                         segDescanso + ' segundos. Yo te voy contando. ¡Empecemos!',
                  espera: 2000, titulo: 'Rutina de hoy' })
        } else {
            add({ decir: 'Retomamos en ' + L[desde].etiqueta + '.', espera: 1200, titulo: 'Retomamos', fijo: true })
            add({ decir: 'Preparado', espera: 900, titulo: 'Preparado...' })
            add({ decir: 'Listo', espera: 900, titulo: 'Listo...' })
            add({ decir: '¡Ya!', espera: 1200, titulo: '¡Ya!' })
        }

        let ordinales = ['Primer', 'Segundo', 'Tercer', 'Cuarto', 'Quinto', 'Sexto', 'Séptimo', 'Octavo', 'Noveno', 'Décimo', 'Undécimo', 'Duodécimo']
        for (let k = desde; k < L.length; k++) {
            let it = L[k]
            let ej = rr[it.ej]
            let tit = it.etiqueta
            if (it.s === 1 || k === desde) {
                let nom = ej.nombre.charAt(0).toUpperCase() + ej.nombre.slice(1)
                add({ decir: (ordinales[it.ej] || 'Siguiente') + ' ejercicio: ' + ej.nombre + '. ' + (ej.explicacion || ''),
                      espera: 2500, titulo: nom, fijo: true })
            }
            let porTiempo = ej.unidad === 'segundos'
            // por tiempo: cuenta de a 5 segundos (o de a 1 si no es múltiplo de 5)
            let paso = porTiempo ? (ej.reps % 5 === 0 ? 5 : 1) : 1
            let segRep = ej.segRep > 0 ? ej.segRep : 3
            let inicio = { decir: 'Serie ' + it.s + ' de ' + it.n + ' de ' + ej.nombre + '. ¡Vamos!',
                           espera: 1000, titulo: tit, inicioSerie: k }
            if (porTiempo) { inicio.espera = Math.max(300, paso * 1000 - 700); inicio.fijo = true }
            add(inicio)
            for (let rep = paso; rep <= ej.reps; rep += paso) {
                let txt = '' + rep
                let o = porTiempo
                    ? { espera: Math.max(300, paso * 1000 - 700), fijo: true,
                        titulo: tit + '\n' + rep + ' / ' + ej.reps + ' segundos' }
                    : { espera: Math.max(300, segRep * 1000 - 700), titulo: tit + '\n' + rep + ' / ' + ej.reps }
                if (!porTiempo && rep === ej.reps - 2 && ej.reps >= 6) txt = rep + ', ¡faltan dos!'
                if (porTiempo && ej.reps - rep === 10 && ej.reps >= 30) txt = rep + ', ¡quedan diez!'
                if (rep === ej.reps) {
                    let pct = Math.round(100 * (k + 1) / L.length)
                    txt = (porTiempo ? '¡Tiempo! ' : rep + '. ') + '¡Muy bien! Serie terminada. ' +
                          (k + 1 < L.length ? 'Llevamos el ' + pct + ' por ciento de la rutina.' : '¡Completaste el cien por ciento!')
                    o.finSerie = k
                    o.espera = 800
                    o.fijo = true
                }
                o.decir = txt
                add(o)
            }
            if (k + 1 < L.length) {
                add({ decir: 'Descansamos ' + segDescanso + ' segundos. Después sigue ' + L[k + 1].etiqueta + '.',
                      espera: Math.max(1000, (segDescanso - 13) * 1000), titulo: 'Descanso', fijo: true })
                add({ decir: 'Quedan diez segundos. Preparate.', espera: 6000,
                      titulo: 'Descanso\nquedan 10 segundos', fijo: true })
                add({ decir: 'Tres', espera: 600, titulo: 'Descanso\n3', fijo: true })
                add({ decir: 'Dos', espera: 600, titulo: 'Descanso\n2', fijo: true })
                add({ decir: 'Uno', espera: 600, titulo: 'Descanso\n1', fijo: true })
            }
        }
        add({ decir: '¡Terminamos, ' + usuario + '! Excelente trabajo. Tomá un poco de agua y estirá suavemente. ' +
                     'Tocá Terminar para registrar lo que hiciste.',
              espera: 500, titulo: '¡Terminamos!', fijo: true })
        return p
    }

    // =====================================================================
    // Control
    // =====================================================================
    function arrancarEn(k, comienzo) {
        tmr.stop()
        timerVoz.stop()
        pendiente = ''
        esperandoVoz = false
        if (tts) tts.stop()
        pasos = armarPasos(k, comienzo)
        pasoActual = -1
        serieActual = k
        serieGuardada = k
        guardar()
        enMarcha = true
        pausado = false
        siguiente('')
    }

    function play() {
        if (!enMarcha) {
            arrancarEn(serieGuardada, serieGuardada === 0 && hechas === 0)
        } else if (pausado) {
            pausado = false
            pasoActual--                 // repetimos el paso en el que se pausó
            siguiente('Seguimos. ')
        } else {
            pausado = true
            tmr.stop()
            timerVoz.stop()
            pendiente = ''
            esperandoVoz = false
            guardar()
            mensaje = 'En pausa. Tocá Seguir cuando vuelvas, o Terminar para registrar lo que hiciste.'
            hablar('Pausa. Tocá seguir cuando vuelvas.')
        }
    }

    function retomarEn(k) {
        if (k < 0 || k >= totalSeries) return
        arrancarEn(k, false)
    }

    function detener() {
        enMarcha = false
        pausado = false
        tmr.stop()
        timerVoz.stop()
        pendiente = ''
        esperandoVoz = false
        if (tts) tts.stop()
    }

    function siguiente(prefijo) {
        if (!enMarcha || pausado) return
        pasoActual++
        if (pasoActual >= pasos.length) {
            enMarcha = false
            serieActual = -1
            serieGuardada = 0
            guardar()
            mensaje = 'Rutina completa. Tocá Terminar para registrar lo que hiciste.'
            return
        }
        let p = pasos[pasoActual]
        if (p.inicioSerie !== undefined) {
            serieActual = p.inicioSerie
            serieGuardada = p.inicioSerie
            guardar()
        }
        if (p.finSerie !== undefined) {
            marcarHecha(p.finSerie)
            serieGuardada = p.finSerie + 1 < totalSeries ? p.finSerie + 1 : 0
            guardar()
        }
        titulo = p.titulo
        mensaje = p.decir
        decir((prefijo || '') + p.decir)
    }

    // Registra en la base de movete las series completadas, una actividad por ejercicio
    function terminar() {
        detener()
        serieActual = -1
        if (hechas === 0) {
            titulo = nombreRutina
            mensaje = 'Todavía no completaste ninguna serie, así que no hay nada para registrar.'
            hablar(mensaje)
            return
        }
        if (!app.sqlOpen) {
            mensaje = 'La base de datos de movete no está abierta. No se pudo registrar.'
            hablar(mensaje)
            return
        }
        let cuenta = []
        for (let i = 0; i < rutina.length; i++) cuenta.push(0)
        for (let k = 0; k < listaSeries.length; k++) if (hechasFlags[k]) cuenta[listaSeries[k].ej]++

        let n = new Date(Date.now())
        let fecha = n.getDate() + '/' + (n.getMonth() + 1) + '/' + n.getFullYear()
        let partes = []
        let ok = true
        for (let e = 0; e < rutina.length; e++) {
            if (cuenta[e] === 0) continue
            let ej = rutina[e]
            let datos = { actividad: ej.actividad, usuario: usuario, series: cuenta[e], cantidad: ej.reps,
                          ms: n.getTime(), rutina: archivo.replace('.json', '') }
            if (ej.unidad) datos.unidad = ej.unidad
            let json = JSON.stringify(datos).replace(/'/g, "''")
            let sql = "INSERT INTO registros (fecha, json) VALUES ('" + fecha + "', '" + json + "');"
            if (unik.sqlQuery(sql)) {
                let act = ('' + ej.actividad).replace(/'/g, "''")
                unik.sqlQuery("INSERT INTO actividades (act) VALUES ('" + act + "');")
                partes.push(descEj(ej, cuenta[e]))
            } else {
                ok = false
            }
        }
        // se limpia el progreso: lo hecho ya quedó registrado
        let f = []
        for (let j = 0; j < totalSeries; j++) f.push(false)
        hechasFlags = f
        serieGuardada = 0
        guardar()
        app.actualizarCeldas()

        let resumen = partes.length > 1
            ? partes.slice(0, -1).join(', ') + ' y ' + partes[partes.length - 1]
            : (partes.length === 1 ? partes[0] : '')
        titulo = 'Registrado'
        mensaje = (resumen !== '' ? 'Quedó registrado en el día de hoy: ' + resumen + '.' : '') +
                  (ok ? '' : ' Hubo un error al guardar alguna actividad.')
        hablar(mensaje)
    }

    // Cancela la rutina: no registra nada, borra el progreso guardado y vuelve a la lista.
    // La próxima vez que se abra, empieza desde cero.
    function cancelar() {
        detener()
        serieActual = -1
        let f = []
        for (let j = 0; j < totalSeries; j++) f.push(false)
        hechasFlags = f
        serieGuardada = 0
        guardar()
        vista = 'lista'
        cargarLista()
        hablar('Rutina cancelada. No se registró nada.')
    }

    Timer { id: tmr; repeat: false; onTriggered: r.siguiente('') }
    Timer {
        id: timerVoz
        repeat: false
        onTriggered: {
            if (r.esperandoVoz) {
                r.esperandoVoz = false
                r.pendiente = ''
                r.programarSiguiente()
            }
        }
    }

    MouseArea { anchors.fill: parent }   // no deja tocar lo que está detrás del panel

    // =====================================================================
    // Componentes
    // =====================================================================
    component BotonGrande: Button {
        id: b
        property bool marcado: false
        property real tam: r.fs
        Accessible.name: text
        contentItem: Text {
            text: b.text
            color: b.marcado ? 'black' : 'white'
            font.pixelSize: b.tam
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            color: b.marcado ? 'white' : (b.pressed ? '#333333' : 'black')
            border.color: 'white'
            border.width: 3
            radius: r.fs * 0.3
        }
    }

    // =====================================================================
    // Vista: lista de rutinas del usuario
    // =====================================================================
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: r.fs * 0.4
        anchors.topMargin: r.mArriba
        anchors.bottomMargin: r.mAbajo
        spacing: r.fs * 0.4
        visible: r.vista === 'lista'

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: 'Rutinas de ' + r.usuario
                color: 'white'
                font.pixelSize: r.fs * 1.1
                font.bold: true
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            BotonGrande {
                text: 'Cerrar'
                tam: r.fs * 0.8
                Layout.preferredHeight: r.fs * 1.8
                onClicked: r.cerrar()
            }
        }
        ListView {
            id: listaRut
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: r.fs * 0.3
            model: r.listaRutinas
            delegate: Rectangle {
                width: listaRut.width
                height: colRut.height + r.fs * 0.8
                color: maRut.pressed ? '#333333' : 'black'
                border.color: 'white'
                border.width: 3
                radius: r.fs * 0.3
                Column {
                    id: colRut
                    anchors.centerIn: parent
                    width: parent.width - r.fs
                    spacing: r.fs * 0.2
                    Text {
                        width: parent.width
                        text: modelData.nombre
                        color: 'white'
                        font.pixelSize: r.fs * 1.2
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        text: modelData.descripcion
                        visible: text !== ''
                        color: 'white'
                        font.pixelSize: r.fs * 0.8
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        text: modelData.resumen
                        color: 'white'
                        font.pixelSize: r.fs * 0.75
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }
                }
                MouseArea {
                    id: maRut
                    anchors.fill: parent
                    onClicked: r.elegirRutina(modelData)
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData.nombre + '. ' + modelData.descripcion + ' ' + modelData.resumen
                Accessible.onPressAction: r.elegirRutina(modelData)
            }
        }
        Text {
            Layout.fillWidth: true
            visible: r.listaRutinas.length === 0
            text: 'No hay rutinas para ' + r.usuario + '.\nTienen que estar en la carpeta rutinas con el nombre ' +
                  r.usuario + '_1.json, ' + r.usuario + '_2.json, etc.'
            color: 'white'
            font.pixelSize: r.fs * 0.8
            font.bold: true
            wrapMode: Text.WordWrap
        }
        Text {
            Layout.fillWidth: true
            text: r.tts === null ? 'Falta el módulo Qt TextToSpeech en Runik.' : ''
            visible: text !== ''
            color: 'white'
            font.pixelSize: r.fs * 0.7
            font.bold: true
            wrapMode: Text.WordWrap
        }
    }

    // =====================================================================
    // Vista: clase con la personal trainer
    // =====================================================================
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: r.fs * 0.4
        anchors.topMargin: r.mArriba
        anchors.bottomMargin: r.mAbajo
        spacing: r.fs * 0.3
        visible: r.vista === 'clase'

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: r.nombreRutina + ' · ' + r.usuario
                color: 'white'
                font.pixelSize: r.fs * 1.1
                font.bold: true
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            BotonGrande {
                text: 'Rutinas'
                tam: r.fs * 0.7
                Layout.preferredHeight: r.fs * 1.6
                onClicked: r.volverALista()
            }
        }

        // Texto de lo que se está diciendo
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: r.height * 0.25
            color: 'black'
            border.color: 'white'
            border.width: 3
            radius: r.fs * 0.2
            Flickable {
                anchors.fill: parent
                anchors.margins: r.fs * 0.3
                contentHeight: colTexto.height
                clip: true
                Column {
                    id: colTexto
                    width: parent.width
                    spacing: r.fs * 0.3
                    Text {
                        width: parent.width
                        text: r.titulo
                        color: 'white'
                        font.pixelSize: r.fs * 1.2
                        font.bold: true
                        wrapMode: Text.WordWrap
                        Accessible.name: text
                    }
                    Text {
                        width: parent.width
                        text: r.mensaje
                        color: 'white'
                        font.pixelSize: r.fs * 0.8
                        font.bold: true
                        wrapMode: Text.WordWrap
                        Accessible.name: text
                    }
                }
            }
        }

        // Lista de series: tocar una para retomar desde ahí
        ListView {
            id: lista
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: r.fs * 0.15
            model: r.listaSeries
            currentIndex: r.serieActual
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Rectangle {
                id: item
                width: lista.width - r.fs * 3.6     // deja lugar al círculo verde
                height: r.fs * 1.6
                property bool actual: index === r.serieActual && r.enMarcha
                property bool hecha: r.hechasFlags[index] === true
                color: actual ? 'white' : 'black'
                border.color: 'white'
                border.width: 2
                radius: r.fs * 0.2
                Text {
                    anchors.fill: parent
                    anchors.leftMargin: r.fs * 0.3
                    verticalAlignment: Text.AlignVCenter
                    text: (item.hecha ? '✓ ' : (index + 1) + '. ') + modelData.etiqueta
                    color: item.actual ? 'black' : 'white'
                    font.pixelSize: r.fs * 0.75
                    font.bold: true
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: r.retomarEn(index)
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData.etiqueta + (item.hecha ? ', hecha' : '') + '. Tocá para retomar acá.'
                Accessible.onPressAction: r.retomarEn(index)
            }
        }

        // Velocidad
        RowLayout {
            Layout.fillWidth: true
            spacing: r.fs * 0.2
            Repeater {
                model: 3
                BotonGrande {
                    Layout.fillWidth: true
                    Layout.preferredHeight: r.fs * 1.8
                    tam: r.fs * 0.8
                    text: r.nombresVel[index]
                    marcado: r.velocidad === index
                    Accessible.name: 'Velocidad ' + text + (marcado ? ', elegida' : '')
                    onClicked: {
                        r.velocidad = index
                        r.hablar('Velocidad ' + r.nombresVel[index])
                    }
                }
            }
        }

        // Empezar/Parar, Terminar (registra lo hecho) y Cancelar (no registra nada y resetea)
        RowLayout {
            Layout.fillWidth: true
            spacing: r.fs * 0.2
            BotonGrande {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: r.fs * 2.4
                tam: r.fs * 0.9
                text: !r.enMarcha ? 'Empezar' : (r.pausado ? 'Seguir' : 'Parar')
                onClicked: r.play()
            }
            BotonGrande {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: r.fs * 2.4
                tam: r.fs * 0.9
                text: 'Terminar'
                Accessible.name: 'Terminar y registrar las series hechas'
                onClicked: r.terminar()
            }
            BotonGrande {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: r.fs * 2.4
                tam: r.fs * 0.9
                text: 'Cancelar'
                Accessible.name: 'Cancelar la rutina sin registrar nada'
                onClicked: r.cancelar()
            }
        }
    }

    // Círculo verde de avance, a la derecha a media altura
    Rectangle {
        visible: r.vista === 'clase'
        width: r.fs * 3.2
        height: width
        radius: width / 2
        color: '#00c853'
        border.color: 'white'
        border.width: 3
        anchors.right: parent.right
        anchors.rightMargin: r.fs * 0.3
        anchors.verticalCenter: parent.verticalCenter
        z: 10
        Text {
            anchors.centerIn: parent
            text: r.porcentaje + '%'
            color: 'black'
            font.pixelSize: parent.width * 0.32
            font.bold: true
        }
        Accessible.role: Accessible.StaticText
        Accessible.name: 'Avance ' + r.porcentaje + ' por ciento'
    }
}
