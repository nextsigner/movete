import QtQuick
import QtQuick.Controls
import QtCore
import unik.Unik 1.0

import WeekDateSel 1.0
import Cell 1.0
import Rutinas 1.0

Window {
    id: app
    width: Qt.platform.os==='android'?640:608
    height: Qt.platform.os==='android'?480:1080
    visible: true
    //Pantalla completa en Android: oculta la barra de la hora y los botones del sistema
    visibility: Qt.platform.os === 'android' ? Window.FullScreen : Window.Windowed
    title: "MOVETE"
    color: apps.backgroundColor
    property int fs: width*0.035
    property date hoy
    property int ciHoy: -1
    property bool sqlOpen: false

    property date dateSelected
    property int dSelected: -1
    property int mSelected: -1
    property int aSelected: -1

    //Actividades físicas (de gym): solo estas guardan series y cantidad por serie.
    property var aActsFisicas: [
        "hidratarse",
        "bicicleta_fija",
        "abdominales",
        "saltando_en_el_lugar",
        "levantar_rodillas",
        "biceps_3kg",
        "biceps_6kg",

        "acostado_bicicleta",
        "acostado_tijera_1",
        "acostado_tijera_2",
        "acostado_circulo_1",
        "acostado_circulo_2",
        "pelvis_1",
        "pelvis_2",
        "marcha_en_el_lugar",
        "sentadilla_silla",
        "sentadilla_pared",
        "elevar_talones",
        "flexiones_pared",
        "zancada_atras",
        "subir_escalon",

        "rotar_cuello",
        "rotar_tronco",
        "rotar_hombros_1",
        "rotar_hombros_2",
        "rotar_hombros_3",
        "sentadillas_3kg",
        "sentadillas_6kg",
        "sentadillas",
        "flexiones",
        "vuelos_laterales_3kg",
        "pesandose",
        "judo_amateur",
        "judo_competitivo"
    ]
    function esFisica(act){
        if(!act)return false
        return app.aActsFisicas.indexOf((''+act).replace('.jpeg', ''))>=0
    }
    onDateSelectedChanged: {
        app.dSelected=app.dateSelected.getDate()
        app.mSelected=app.dateSelected.getMonth()+1
        app.aSelected=app.dateSelected.getFullYear()
    }
    Settings{
        id: apps
        property color backgroundColor: 'black'
        property color fontColor: 'white'
        property date currentWeek
        property int tipoActs: 0
        //Nombre del usuario: se pide la primera vez que se abre movete
        property string usuario: ''
        onCurrentWeekChanged: {
            app.ciHoy=-1
            let nd= new Date(currentWeek.getTime())
            for(var i=0;i<7;i++){
                if(i>=1){
                    nd.setDate(nd.getDate()+1)
                }
                let d=nd.getDate()
                let m=nd.getMonth()+1
                let a=nd.getFullYear()
                colDias.children[i].d=d
                colDias.children[i].m=m
                colDias.children[i].a=a
            }
        }
    }
    Connections{
        target: qmlErrorLogger
        onMessagesChanged:{
            let msg=qmlErrorLogger.messages[qmlErrorLogger.messages.length-1]
            //Avisos que no afectan a movete y no se muestran en el log:
            //- QSqlQuery::prepare (consultas antes de abrir la base)
            //- QIODevice::read (QSslSocket): device not open (lo genera la red de Runik, no movete)
            let omitir = msg.indexOf('QSqlQuery:')>=0 || (msg.indexOf('QSslSocket')>=0 && msg.indexOf('device not open')>=0)
            if(!omitir){
                log.text+=''+msg+'<br>'
            }
        }
    }
    Item{
        id: xApp
        width: parent.width-app.fs*4
        height: parent.height-app.fs*6
        anchors.centerIn: parent
        Text{
            id: status
            text: app.title
            font.pixelSize: app.fs
            color: apps.fontColor
            visible: false
        }
        Column{
            spacing: app.fs
            anchors.centerIn: parent
            WeekDateSel{
                id: wd
                width: xApp.width
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Column{
                id: colDias
                spacing: app.fs
                anchors.horizontalCenter: parent.horizontalCenter
                Repeater{
                    model: 7
                    Cell{
                        width: xApp.width
                        ni:index
                    }
                }
            }
        }
        Rectangle{
            id: btnAddAct
            width: app.fs*4
            height: width
            border.width: 1
            border.color: 'white'
            color: '#333'
            anchors.bottom: parent.bottom
            anchors.bottomMargin: app.fs
            anchors.right: parent.right
            anchors.rightMargin: app.fs
            visible: app.ciHoy>=0
            MouseArea{
                anchors.fill: parent
                onClicked: {
                    let d=app.dateSelected.getDate()
                    let m=app.dateSelected.getMonth()+1
                    let a=app.dateSelected.getFullYear()
                    for(var i=0;i<colDias.children.length;i++){
                        let hijo=colDias.children[i]
                        if (hijo.isCell) {
                            if(colDias.children[i].d===d && colDias.children[i].m===m && colDias.children[i].a === a){
                                colDias.children[i].showAddActForm()
                                break
                            }
                        }
                    }


                    /*return
                    const fecha = '9/10/2026';
                    const jsonData = JSON.stringify({ actividad: "Abdominales", realizado: false });
                    let sql = `INSERT INTO registros (fecha, json) VALUES ('${fecha}', '${jsonData}');`;
                    let ejecutado = unik.sqlQuery(sql)
                    //txt0.text+='e: '+ejecutado
                    if(ejecutado){
                        actualizar()
                    }*/
                }
            }
            Text{
                text: "<b>+</b>"
                font.pixelSize: parent.width*0.8
                color: apps.fontColor
                anchors.centerIn: parent
            }
        }
        //Botón R: abre el panel de rutinas del usuario
        Rectangle{
            id: btnRutinas
            width: app.fs*4
            height: width
            border.width: 1
            border.color: 'white'
            color: '#333'
            anchors.bottom: parent.bottom
            anchors.bottomMargin: app.fs
            anchors.left: parent.left
            anchors.leftMargin: app.fs
            visible: apps.usuario!==''
            Accessible.role: Accessible.Button
            Accessible.name: 'Rutinas'
            Accessible.onPressAction: panelRutinas.abrir()
            MouseArea{
                anchors.fill: parent
                onClicked: panelRutinas.abrir()
            }
            Text{
                text: "<b>R</b>"
                font.pixelSize: parent.width*0.7
                color: apps.fontColor
                anchors.centerIn: parent
            }
        }
    }
    //Saludo arriba a la izquierda. Tocándolo se puede cambiar el nombre.
    Text{
        id: txtUsuario
        text: '<b>Hola, '+apps.usuario+'</b>'
        visible: apps.usuario!==''
        font.pixelSize: app.fs*1.2
        color: apps.fontColor
        anchors.left: parent.left
        anchors.leftMargin: app.fs*2
        anchors.top: parent.top
        anchors.topMargin: app.fs*0.5
        Accessible.role: Accessible.Button
        Accessible.name: 'Usuario '+apps.usuario+'. Tocá para cambiar el nombre.'
        MouseArea{
            anchors.fill: parent
            onClicked: {
                tiNombre.text=apps.usuario
                xNombre.visible=true
            }
        }
    }
    Rutinas{
        id: panelRutinas
        anchors.fill: parent
        z: 50
    }
    //Pantalla para escribir el nombre (la primera vez o al tocar el saludo)
    Rectangle{
        id: xNombre
        anchors.fill: parent
        color: apps.backgroundColor
        z: 100
        visible: apps.usuario===''
        MouseArea{anchors.fill: parent} //no deja tocar lo que está detrás
        Column{
            anchors.centerIn: parent
            width: parent.width*0.85
            spacing: app.fs*1.5
            Text{
                width: parent.width
                text: '<b>¿Cómo te llamás?</b>'
                font.pixelSize: app.fs*2
                color: apps.fontColor
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                Accessible.role: Accessible.Heading
                Accessible.name: '¿Cómo te llamás?'
            }
            Rectangle{
                width: parent.width
                height: app.fs*4
                color: 'black'
                border.width: 3
                border.color: 'white'
                radius: app.fs*0.5
                TextInput{
                    id: tiNombre
                    anchors.fill: parent
                    anchors.margins: app.fs*0.5
                    font.pixelSize: app.fs*2
                    font.bold: true
                    color: 'white'
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    clip: true
                    maximumLength: 30
                    Accessible.role: Accessible.EditableText
                    Accessible.name: 'Nombre'
                    onAccepted: app.guardarNombre()
                }
            }
            Rectangle{
                width: parent.width
                height: app.fs*4
                color: maGuardar.pressed?'#333':'black'
                border.width: 3
                border.color: 'white'
                radius: app.fs*0.5
                opacity: tiNombre.text.trim()!==''?1.0:0.5
                Accessible.role: Accessible.Button
                Accessible.name: 'Guardar nombre'
                Accessible.onPressAction: app.guardarNombre()
                MouseArea{
                    id: maGuardar
                    anchors.fill: parent
                    onClicked: app.guardarNombre()
                }
                Text{
                    text: '<b>Guardar</b>'
                    font.pixelSize: app.fs*2
                    color: 'white'
                    anchors.centerIn: parent
                }
            }
        }
    }
    Item{
        id: itemSqlite
        Component.onCompleted: {
            //Se abre la base y se crean las tablas UNA sola vez.
            //Hasta que app.sqlOpen sea true, ningún componente consulta la base.
            let dataBaseFullPath=unik.getPath(3)+'/movete.sqlite'
            unik.sqliteInit(dataBaseFullPath)
            let sql='CREATE TABLE IF NOT EXISTS registros
                                (
                                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                                    fecha TEXT NOT NULL,
                                    json TEXT NOT NULL
                                )'
            let ejecutado = unik.sqlQuery(sql)
            if(ejecutado){
                sql='CREATE TABLE IF NOT EXISTS actividades
                                (
                                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                                    act TEXT NOT NULL
                                )'
                unik.sqlQuery(sql)
            }
            app.sqlOpen=ejecutado
            status.text='Ejecutado: '+app.sqlOpen
        }
    }
    Rectangle{
        id: xLog
        color: apps.backgroundColor
        width: parent.width-app.fs*4
        height: parent.height-app.fs*6
        anchors.centerIn: parent
        visible: false
        Flickable{
            width: parent.width
            height: parent.height
            contentWidth: width
            contentHeight: log.contentHeight
            anchors.centerIn: parent
            Text{
                id: log
                width: xLog.width-app.fs
                color: apps.fontColor
                wrapMode: Text.WordWrap
                textFormat: Text.RichText
                onTextChanged: {
                    if(log.text!=='')xLog.visible=true
                }
            }
            Rectangle{
                width: app.fs*2
                height: width
                anchors.right: parent.right
                MouseArea{
                    anchors.fill: parent
                    onClicked: xLog.visible=false
                }
                Text{
                    text: "X"
                    font.pixelSize: parent.width*0.8
                    color: 'black'
                    anchors.centerIn: parent
                }
            }
        }
        Button{
            text: 'Cerrar'
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            onClicked: xLog.visible=false
        }
    }



    Timer{
        id: tCheckHoy
        running: true
        repeat: true
        interval: 1000
        onTriggered: checkHoy()
    }
    Component.onCompleted: {
        let nd=new Date(Date.now())
        app.dateSelected = new Date(nd.getFullYear(), nd.getMonth(), nd.getDate())
        //if(!apps.currentWeek){
        apps.currentWeek=wd.toMonday(nd)
        //}
        app.hoy=new Date(Date.now())
        //        let dataBaseFullPath=unik.getPath(3)+'/movete.sqlite'
        //        unik.sqliteInit(dataBaseFullPath)
        //        let sql='CREATE TABLE IF NOT EXISTS registros
        //                            (
        //                                id INTEGER PRIMARY KEY AUTOINCREMENT,
        //                                fecha TEXT NOT NULL,
        //                                json TEXT NOT NULL
        //                            )'
        //        let ejecutado = unik.sqlQuery(sql)
        //        status.text='Ejecutado: '+ejecutado
        //        console.log('Ejecutado: '+ejecutado)


        //        const fecha = '9/10/2026';
        //        const jsonData = JSON.stringify({ actividad: "Abdominales", realizado: false });

        //        // Ojo: Si el json tiene comillas dobles, asegúrate de escapar o usar comillas simples adecuadamente
        //        sql = `INSERT INTO registros (fecha, json) VALUES ('${fecha}', '${jsonData}');`;
        //        ejecutado = unik.sqlQuery(sql)
        //app.color=ejecutado?'blue':'red'


    }
    Shortcut{
        sequence: 'Esc'
        onActivated: Qt.quit()
    }
    function checkHoy(){
        let d=app.hoy.getDate()
        let m=app.hoy.getMonth()+1
        let a=app.hoy.getFullYear()
        let sHoy=''+d+'/'+m+'/'+a
        for(var i=0;i<7;i++){
            let sCell=''+colDias.children[i].d+'/'+colDias.children[i].m+'/'+colDias.children[i].a
            if(sHoy===sCell){
                if(wd.cw!==wd.cws)app.ciHoy=i
            }
        }
        //Las tablas ya se crean una sola vez en itemSqlite
        wd.setCurrentWeek()
        //let nd=new Date(Date.now())
        //app.dateSelected = new Date(nd.getFullYear(), nd.getMonth(), nd.getDate())
    }
    function guardarNombre(){
        let n=tiNombre.text.trim()
        if(n==='')return
        n=n.charAt(0).toUpperCase()+n.slice(1)
        apps.usuario=n
        xNombre.visible=false
        Qt.inputMethod.hide()
    }
    //Refresca las actividades de los días (solo consulta el día seleccionado)
    function actualizarCeldas(){
        for(var i=0;i<colDias.children.length;i++){
            if(colDias.children[i].isCell)colDias.children[i].actualizar()
        }
    }
    onSqlOpenChanged: if(sqlOpen) actualizarCeldas()
    function insertarRegistro(fecha, jsonData){
        //const fecha = '9/10/2026';
        //const jsonData = JSON.stringify({ actividad: "Abdominales", realizado: false });
        // Ojo: Si el json tiene comillas dobles, asegúrate de escapar o usar comillas simples adecuadamente
        let sql = `INSERT INTO registros (fecha, json) VALUES ('${fecha}', '${jsonData}');`;
        return unik.sqlQuery(sql)
    }
}
