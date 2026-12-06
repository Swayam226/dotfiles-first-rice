import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter !== null && adapter !== undefined && adapter.enabled

    property bool ownsScan: false
    property bool showNearby: false
    property string message: ""

    signal closeRequested()

    function stopScan() {
        if (scanTimer) scanTimer.stop()

        if (ownsScan && adapter)
            adapter.discovering = false

        ownsScan = false
    }

    onPanelActiveChanged: {
        if (!panelActive) {
            stopScan()
            showNearby = false
            message = ""
        }
    }

    onPoweredChanged: if (!powered) stopScan()

    Component.onDestruction: stopScan()

    Timer {
        id: scanTimer
        interval: 20000
        onTriggered: panel.stopScan()
    }

    Timer {
        id: powerCheck
        interval: 2500

        onTriggered: {
            if (!panel.powered && panel.panelActive)
                panel.message = "Bluetooth is still off. Check rfkill or open advanced settings."
        }
    }

    Process {
        id: enableRadio

        // Fixed commands only. No sudo, no changes to stored pairings.
        command: ["sh", "-c", "rfkill unblock bluetooth; bluetoothctl power on"]

        onExited: function(exitCode, exitStatus) {
            if (panel.panelActive) powerCheck.restart()
        }
    }

    Process {
        id: advanced
        command: ["blueman-manager"]
    }

    component ActionButton: C.Button {
        id: control

        highlighted: false

        implicitHeight: 32
        implicitWidth: Math.max(65, label.implicitWidth + 22)

        padding: 8
        focusPolicy: Qt.NoFocus
        hoverEnabled: true

        contentItem: Text {
            id: label
            text: control.text
            font.family: "Inter"
            font.pixelSize: 12

            color: !control.enabled
                ? "#6c7086"
                : control.highlighted
                    ? "#cba6f7"
                    : "#cdd6f4"

            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 6

            color: control.down
                ? "#585b70"
                : control.hovered
                    ? "#45475a"
                    : "#313244"

            opacity: control.enabled ? 1 : 0.65
        }
    }

    component DeviceRow: Rectangle {
        id: deviceRow

        required property var modelData
        property bool savedSection: true

        readonly property bool saved: !!modelData && (
            modelData.paired ||
            modelData.bonded ||
            modelData.connected
        )

        readonly property bool busy: !!modelData && (
            modelData.pairing ||
            modelData.state === BluetoothDeviceState.Connecting ||
            modelData.state === BluetoothDeviceState.Disconnecting
        )

        visible: panel.powered && (
            savedSection
                ? saved
                : panel.showNearby && !saved
        )

        width: deviceColumn.width
        height: visible ? 60 : 0
        radius: 7
        color: "#313244"

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3

                Text {
                    Layout.fillWidth: true

                    text: deviceRow.modelData
                        ? (deviceRow.modelData.name || deviceRow.modelData.address)
                        : ""

                    elide: Text.ElideRight
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#cdd6f4"
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight

                    font.family: "Inter"
                    font.pixelSize: 11

                    color: deviceRow.modelData && deviceRow.modelData.connected
                        ? "#a6e3a1"
                        : "#a6adc8"

                    text: {
                        const d = deviceRow.modelData

                        if (!d) return ""

                        if (d.pairing)
                            return "Pairing…"

                        if (d.state === BluetoothDeviceState.Connecting)
                            return "Connecting…"

                        if (d.state === BluetoothDeviceState.Disconnecting)
                            return "Disconnecting…"

                        if (d.connected)
                            return "Connected" + (
                                d.batteryAvailable
                                    ? " · " + Math.round(d.battery * 100) + "%"
                                    : ""
                            )

                        if (d.blocked)
                            return "Blocked"

                        return deviceRow.saved
                            ? "Saved · Not connected"
                            : "Discovered device"
                    }
                }
            }

            ActionButton {
                text: !deviceRow.modelData
                    ? ""
                    : deviceRow.busy
                        ? "Working…"
                        : deviceRow.modelData.connected
                            ? "Disconnect"
                            : deviceRow.saved
                                ? "Connect"
                                : "Pair"

                enabled: !!deviceRow.modelData &&
                    !deviceRow.busy &&
                    !deviceRow.modelData.blocked

                highlighted: enabled && !deviceRow.modelData.connected

                onClicked: {
                    const d = deviceRow.modelData
                    panel.message = ""

                    if (d.connected)
                        d.disconnect()
                    else if (deviceRow.saved)
                        d.connect()
                    else
                        d.pair()
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: "Bluetooth"
                    font.family: "Inter"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#cdd6f4"
                }

                Text {
                    text: panel.powered
                        ? "Radio enabled"
                        : panel.adapter
                            ? "Radio disabled"
                            : "Adapter unavailable"

                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#a6adc8"
                }
            }

            ActionButton {
                text: enableRadio.running
                    ? "Enabling…"
                    : panel.powered
                        ? "Turn off"
                        : "Turn on"

                enabled: !enableRadio.running
                highlighted: panel.powered

                onClicked: {
                    panel.message = ""

                    if (panel.powered) {
                        panel.stopScan()
                        panel.adapter.enabled = false
                    } else {
                        enableRadio.running = true
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: "DEVICES"
                color: "#a6adc8"
                font.family: "Inter"
                font.pixelSize: 11
                font.bold: true
            }

            ActionButton {
                text: panel.ownsScan
                    ? "Stop scan"
                    : panel.adapter && panel.adapter.discovering
                        ? "Scanning…"
                        : "Scan nearby"

                enabled: panel.powered &&
                    (panel.ownsScan || !panel.adapter.discovering)

                onClicked: {
                    if (panel.ownsScan) {
                        panel.stopScan()
                    } else {
                        panel.message = ""
                        panel.showNearby = true
                        panel.ownsScan = true
                        panel.adapter.discovering = true
                        scanTimer.restart()
                    }
                }
            }
        }

        Flickable {
            id: deviceScroll

            Layout.fillWidth: true
            Layout.fillHeight: true

            clip: true
            contentWidth: width
            contentHeight: deviceColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            C.ScrollBar.vertical: C.ScrollBar {
                policy: C.ScrollBar.AsNeeded
            }

            Column {
                id: deviceColumn

                width: Math.max(0, deviceScroll.width - 10)
                spacing: 7

                Text {
                    visible: !panel.powered
                    width: parent.width
                    text: "Turn on Bluetooth to see your devices."
                    wrapMode: Text.WordWrap
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 13
                }

                Text {
                    visible: panel.powered
                    text: "Saved devices"
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 12
                }

                Repeater {
                    model: panel.adapter ? panel.adapter.devices : []

                    delegate: DeviceRow {
                        savedSection: true
                    }
                }

                Text {
                    visible: panel.powered && panel.showNearby
                    text: "Nearby devices"
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 12
                }

                Repeater {
                    model: panel.adapter ? panel.adapter.devices : []

                    delegate: DeviceRow {
                        savedSection: false
                    }
                }

                Text {
                    visible: panel.powered && !panel.showNearby
                    width: parent.width
                    text: "Use Scan nearby to find a new device."
                    wrapMode: Text.WordWrap
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: panel.message.length > 0
            text: panel.message
            wrapMode: Text.WordWrap
            font.family: "Inter"
            font.pixelSize: 11
            color: "#f9e2af"
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        RowLayout {
            Layout.fillWidth: true

            ActionButton {
                text: "Advanced settings"

                onClicked: {
                    panel.closeRequested()
                    advanced.startDetached()
                }
            }

            Item {
                Layout.fillWidth: true
            }

            ActionButton {
                text: "Close"
                onClicked: panel.closeRequested()
            }
        }
    }
}
