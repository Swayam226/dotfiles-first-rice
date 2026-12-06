import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root
    property string activePanel: ""

    function togglePanel(name) {
        activePanel = activePanel === name ? "" : name
    }

    IpcHandler {
        target: "widgets"
        function toggle(name: string): void { root.togglePanel(name) }
        function close(): void { root.activePanel = "" }
    }

    PanelWindow {
        id: popup
        visible: root.activePanel !== ""
        anchors {
            top: true
            left: root.activePanel === "Media"
            right: root.activePanel !== "Calendar" && root.activePanel !== "Media"
        }
        margins { top: 8; right: 12; left: 12 }
        implicitWidth: root.activePanel === "Resources" ? 420 : root.activePanel === "Media" ? 400 : root.activePanel === "Calendar" ? 350 : root.activePanel === "Audio" ? 400 : root.activePanel === "Power" ? 390 : root.activePanel === "Network" ? 400 : root.activePanel === "Bluetooth" ? 390 : 340
        implicitHeight: root.activePanel === "Resources" ? 640 : root.activePanel === "Media" ? 450 : root.activePanel === "Calendar" ? 460 : root.activePanel === "Audio" ? 520 : root.activePanel === "Power" ? 470 : root.activePanel === "Network" ? 470 : root.activePanel === "Bluetooth" ? 420 : 220
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        WlrLayershell.namespace: "rice-widgets"

        HyprlandFocusGrab {
            windows: [popup]
            active: popup.visible
            onCleared: root.activePanel = ""
        }

        Rectangle {
            id: content
            anchors.fill: parent
            color: "#1e1e2e"
            radius: 10
            border.color: "#45475a"
            border.width: 1
            focus: true
            Keys.onEscapePressed: root.activePanel = ""

            BluetoothPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Bluetooth" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            NetworkPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Network" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            PowerPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Power" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            AudioPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Audio" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            CalendarPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Calendar" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            MediaPanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Media" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            ResourcePanel {
                anchors.fill: parent
                anchors.margins: 14
                panelActive: root.activePanel === "Resources" && popup.visible
                visible: panelActive
                onCloseRequested: root.activePanel = ""
            }

            Column {
                visible: root.activePanel !== "Bluetooth" && root.activePanel !== "Network" && root.activePanel !== "Power" && root.activePanel !== "Audio" && root.activePanel !== "Calendar" && root.activePanel !== "Media" && root.activePanel !== "Resources"
                anchors.centerIn: parent
                spacing: 12

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.activePanel
                    color: "#cba6f7"
                    font.family: "Inter"
                    font.pixelSize: 22
                    font.bold: true
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Interactive panel ready"
                    color: "#cdd6f4"
                    font.pixelSize: 14
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Press Escape or click outside to close"
                    color: "#a6adc8"
                    font.pixelSize: 11
                }
            }
        }

        onVisibleChanged: if (visible) content.forceActiveFocus()
    }
}
