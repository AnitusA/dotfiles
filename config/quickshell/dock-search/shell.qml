import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

ShellRoot {
    id: root

    property string searchText: ""
    property var allApps: []

    FileView {
        id: appsFile
        path: "/tmp/opencode/dock-apps.json"
    }

    Component.onCompleted: {
        loadApps();
    }

    function loadApps() {
        try {
            var txt = appsFile.text();
            if (!txt || !txt.trim()) return;
            var parsed = JSON.parse(txt);
            root.allApps = parsed;
            appsModel.clear();
            for (var i = 0; i < parsed.length; i++) {
                appsModel.append(parsed[i]);
            }
        } catch (e) {
            console.log("Failed to load apps:", e);
        }
    }

    function launch(execCmd) {
        if (!execCmd) return;
        Quickshell.execDetached(["sh", "-c", execCmd]);
    }

    ListModel { id: appsModel }

    PanelWindow {
        id: dock
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: 70
        color: "transparent"
        exclusiveZone: 0

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.12, 0.12, 0.18, 0.9)
            radius: 0

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                // Left: search box
                Rectangle {
                    Layout.preferredWidth: 260
                    Layout.fillHeight: true
                    radius: 12
                    color: Qt.rgba(1,1,1,0.12)
                    border.color: Qt.rgba(1,1,1,0.25)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "🔍"
                            color: "white"
                            font.pixelSize: 14
                        }
                        TextField {
                            id: searchField
                            Layout.fillWidth: true
                            placeholderText: "Search apps..."
                            color: "white"
                            background: null
                            onTextChanged: root.searchText = text
                            Keys.onEscapePressed: text = ""
                        }
                    }
                }

                // Right: apps
                ListView {
                    id: appList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    orientation: ListView.Horizontal
                    spacing: 10
                    clip: true
                    model: appsModel

                    delegate: Item {
                        width: visible ? 58 : 0
                        height: parent ? parent.height : 60
                        visible: {
                            if (root.searchText === "") return true;
                            return (model.name || "").toLowerCase().indexOf(root.searchText.toLowerCase()) >= 0;
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 34
                                height: 34
                                source: model.icon
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: model.name
                                color: "white"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                width: 56
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.launch(model.exec)
                        }
                    }
                }
            }
        }
    }
}
