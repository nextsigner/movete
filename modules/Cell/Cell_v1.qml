import QtQuick
import FormAddAct 1.0
import ActsView 1.0

Rectangle{
    id: r
    width: 50
    height: col.height+app.fs
    color: r.selected?'green':'black'
    border.width: 2
    border.color: apps.fontColor
    objectName: 'cell_'+r.ni
    property bool isCell: true
    property int ni: -1
    property var aDias: ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sabado', 'Domingo']
    property int d: -1
    property int m: -1
    property int a: -1
    property int altoBotones: ((r.width-app.fs*0.5)-(flowActs.spacing*(cantCols-1)))/cantCols
    property int cantCols: 4
    property bool selected: (app.dSelected!==r.d || app.mSelected!==r.m || app.aSelected!==r.a)?false:(app.ciHoy===r.ni || (app.dSelected===r.d && app.mSelected===r.m && app.aSelected===r.a))
    onDChanged: actualizar()
    //onMChanged: actualizar()
    //onAChanged: actualizar()
    ActsView{
        id: actsView
        d: r.d
        m: r.m
        a: r.a
        parent: visible?xApp:r
    }
    FormAddAct{
        id: formAddAct;
        d: r.d
        m: r.m
        a: r.a
        parent: visible?xApp:r
    }
    MouseArea{
        anchors.fill: parent
        onClicked: {
            app.dateSelected=new Date(r.a, r.m-1, r.d)
            app.dSelected=r.d
            app.mSelected=r.m
            app.aSelected=r.a
            //log.text+='Seleccionado: '+app.dateSelected.toString()
        }
    }
    Column{
        id: col
        spacing: app.fs*0.25
        anchors.centerIn: parent
        Text{
            id: txt0
            text: r.aDias[r.ni]+' '+r.d+'/'+r.m+'/'+r.a//+' S: '+r.selected//+'\napp.ciHoy: '+app.ciHoy+' r.ni: '+r.ni
            font.pixelSize: r.selected?app.fs*2:app.fs
            color: apps.fontColor
            anchors.horizontalCenter: parent.horizontalCenter

        }
        Flow{
            id: flowActs
            spacing: app.fs*0.25
            width: r.width-app.fs*0.5
            anchors.horizontalCenter: parent.horizontalCenter
            visible: r.selected
            //visible: app.ciHoy===r.ni
            Repeater{
                id: repActividades
                Rectangle{
                    id: xCell
                    width: r.altoBotones
                    height: r.altoBotones
                    border.width: 1
                    border.color: 'white'
                    color: 'transparent'
                    property var j: JSON.parse(modelData)
                    //Solo las actividades físicas muestran series y cantidad.
                    property bool conSeries: app.esFisica(xCell.j.data.actividad) && xCell.j.data.series!==undefined
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            actsView.j=j
                            //log.text+='JSON: '+JSON.stringify(j, null, 2)
                            //r.selectedIndex = index
                            //r.cAct = (""+modelData).replace('.jpeg', '')
                        }
                    }
                    Image{
                        width: parent.width
                        height: width
                        source: 'file:./imgs/'+xCell.j.data.actividad+'.jpeg'
                        anchors.centerIn: parent
                    }
                    Rectangle{
                        width: app.fs*2
                        height: width
                        border.width: 2
                        border.color: apps.fontColor
                        radius: width*0.5
                        color: apps.backgroundColor
                        visible: xCell.conSeries
                        Text{
                            text: ''+xCell.j.data.series
                            font.pixelSize: parent.width*0.6
                            color: apps.fontColor
                            anchors.centerIn: parent
                        }
                    }
                    Rectangle{
                        width: app.fs*2
                        height: width
                        border.width: 2
                        border.color: apps.fontColor
                        radius: width*0.5
                        color: apps.backgroundColor
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: xCell.conSeries
                        Text{
                            text: ''+xCell.j.data.cantidad
                            font.pixelSize: parent.width*0.6
                            color: apps.fontColor
                            anchors.centerIn: parent
                        }
                    }
                    Text{
                        text: JSON.parse(modelData).data.actividad
                        color: 'black'
                        font.pixelSize: 10
                        anchors.centerIn: parent
                        visible: false
                    }
                }
            }

        }

    }

//    Rectangle{
//        width: txt0.contentHeight-4
//        height: width
//        anchors.right: parent.right
//        anchors.rightMargin: 2
//        //anchors.verticalCenter: parent.verticalCenter
//        MouseArea{
//            anchors.fill: parent
//            onClicked: {
//                //let sql='DELETE from registros'
//                const fechaAEliminar = ""+r.d+"/"+r.m+"/"+r.a//"9/10/2026";

//                // El string de la consulta SQL directa
//                let sql = 'DELETE FROM registros WHERE fecha = "'+fechaAEliminar+'";'
//                let ejecutado = unik.sqlQuery(sql)
//                if(ejecutado){
//                    actualizar()
//                }
//            }
//        }
//        Text{
//            text: "X"
//            font.pixelSize: parent.width*0.9
//            color: 'black'
//            anchors.centerIn: parent
//        }

//    }

    Timer{
        running: app.ciHoy===r.ni || (app.dSelected===r.d && app.mSelected===r.m && app.aSelected===r.a)
        repeat: false
        interval: 1000
        onTriggered: {
            actualizar()
            //r.opacity-=0.1
        }
    }

    function actualizar(){
        if(!app.sqlOpen)return
        let sql='SELECT id, json FROM registros WHERE fecha = "'+r.d+'/'+r.m+'/'+r.a+'";'
        let cons=unik.getSqlData(sql);
        //if(cons.length>0){
        let a=[]
        let json={}
        for(var i=0;i<cons.length;i++){
            //txt1.text+=' L:'+cons[0].col[0]
            json.id=cons[i].col[0]
            json.data=JSON.parse(cons[i].col[1])
            a.push(JSON.stringify(json))
        }
        //txt0.text+=a.toString()
        repActividades.model=a
    }
    function showAddActForm(){
        formAddAct.visible=true
    }
}
