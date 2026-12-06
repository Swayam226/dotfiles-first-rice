import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false

    property var snapshot: ({
        enabled: false,
        hardware: true,
        available: false,
        networks: []
    })

    property bool loaded: false
    property var selectedNetwork: null
    property string pendingRequest: ""
    property string message: ""
    property bool messageError: false

    signal closeRequested()

    function refresh() {
        if (panelActive && !reader.running && !worker.running)
            reader.running = true
    }

    function perform(request) {
        if (worker.running)
            return

        message = "Working..."
        messageError = false
        pendingRequest = JSON.stringify(request) + "\n"
        worker.running = true
    }

    function chooseNetwork(network) {
        if (network.connected) {
            perform({operation: "disconnect"})
            return
        }

        if (network.saved ||
            network.keyMgmt === "" ||
            network.keyMgmt === "owe") {

            perform({
                operation: "connect",
                path: network.path
            })

            return
        }

        if (network.keyMgmt === "wpa-psk" ||
            network.keyMgmt === "sae") {

            selectedNetwork = network
            passwordField.text = ""
            message = ""

            Qt.callLater(function() {
                passwordField.forceActiveFocus()
            })

            return
        }

        message = "Use advanced settings for this network."
        messageError = true
    }

    function submitPassword() {
        if (!selectedNetwork || !passwordField.text.length)
            return

        perform({
            operation: "connect",
            path: selectedNetwork.path,
            password: passwordField.text
        })

        passwordField.text = ""
        selectedNetwork = null
    }

    onPanelActiveChanged: {
        if (panelActive) {
            message = ""
            refresh()
        } else {
            selectedNetwork = null
            passwordField.text = ""
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: panel.panelActive
        onTriggered: panel.refresh()
    }

    Timer {
        id: refreshDelay
        interval: 400
        onTriggered: panel.refresh()
    }

    Process {
        id: reader

        command: [
            "/usr/bin/python3",
            Quickshell.shellPath("network.py"),
            "list"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)

                    if (data.ok === false) {
                        panel.message = data.message
                        panel.messageError = true
                    } else {
                        if (JSON.stringify(panel.snapshot) !==
                            JSON.stringify(data)) {
                            panel.snapshot = data
                        }

                        panel.loaded = true
                    }
                } catch (error) {
                    panel.message = "Unable to read network status."
                    panel.messageError = true
                }
            }
        }

        onExited: function(code, status) {
            if (code !== 0) {
                panel.message = "Network backend failed."
                panel.messageError = true
            }
        }
    }

    Process {
        id: worker

        command: [
            "/usr/bin/python3",
            Quickshell.shellPath("network.py"),
            "action"
        ]

        stdinEnabled: true

        onStarted: {
            write(panel.pendingRequest)
            panel.pendingRequest = ""
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    panel.message = result.message
                    panel.messageError = !result.ok
                } catch (error) {
                    panel.message = "Network operation failed."
                    panel.messageError = true
                }
            }
        }

        onExited: function(code, status) {
            panel.pendingRequest = ""

            if (code !== 0) {
                panel.message = "Network operation failed."
                panel.messageError = true
            }

            refreshDelay.restart()
        }
    }

    component ActionButton: C.Button {
        id: control

        implicitHeight: 32
        implicitWidth: Math.max(65, buttonLabel.implicitWidth + 22)

        padding: 8
        focusPolicy: Qt.NoFocus
        hoverEnabled: true

        contentItem: Text {
            id: buttonLabel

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

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: "Wi-Fi"
                    font.family: "Inter"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#cdd6f4"
                }

                Text {
                    text: !panel.loaded
                        ? "Loading..."
                        : !panel.snapshot.hardware
                            ? "Hardware blocked"
                            : !panel.snapshot.available
                                ? "Adapter unavailable"
                                : panel.snapshot.enabled
                                    ? "Wi-Fi enabled"
                                    : "Wi-Fi disabled"

                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#a6adc8"
                }
            }

            ActionButton {
                text: panel.snapshot.enabled ? "Turn off" : "Turn on"

                highlighted: panel.snapshot.enabled

                enabled: panel.loaded &&
                    panel.snapshot.available &&
                    panel.snapshot.hardware &&
                    !worker.running

                onClicked: panel.perform({
                    operation: "radio",
                    enabled: !panel.snapshot.enabled
                })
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
                text: "AVAILABLE NETWORKS"
                font.family: "Inter"
                font.pixelSize: 11
                font.bold: true
                color: "#a6adc8"
            }

            ActionButton {
                text: reader.running ? "Loading..." : "Scan"
                enabled: panel.snapshot.enabled &&
                    !reader.running &&
                    !worker.running

                onClicked: panel.perform({
                    operation: "scan"
                })
            }
        }

        Text {
            Layout.fillWidth: true

            visible: panel.loaded &&
                panel.snapshot.networks.length === 0

            text: panel.snapshot.enabled
                ? "No networks found. Try scanning."
                : "Turn on Wi-Fi to see nearby networks."

            wrapMode: Text.WordWrap
            font.family: "Inter"
            font.pixelSize: 12
            color: "#a6adc8"
        }

        ListView {
            id: networkList

            Layout.fillWidth: true
            Layout.fillHeight: true

            clip: true
            spacing: 7
            boundsBehavior: Flickable.StopAtBounds

            model: panel.snapshot.networks

            C.ScrollBar.vertical: C.ScrollBar {
                policy: C.ScrollBar.AsNeeded
            }

            delegate: Rectangle {
                id: networkRow

                required property var modelData

                width: Math.max(0, networkList.width - 10)
                height: 70
                radius: 7
                color: "#313244"

                border.width: modelData.connected ? 1 : 0
                border.color: "#a6e3a1"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 9

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 4

                        Text {
                            Layout.fillWidth: true

                            text: networkRow.modelData.name
                            elide: Text.ElideRight
                            font.family: "Inter"
                            font.pixelSize: 13
                            color: "#cdd6f4"
                        }

                        Text {
                            Layout.fillWidth: true

                            text: networkRow.modelData.connected
                                ? "Connected"
                                : networkRow.modelData.saved
                                    ? "Saved network"
                                    : networkRow.modelData.security

                            font.family: "Inter"
                            font.pixelSize: 11

                            color: networkRow.modelData.connected
                                ? "#a6e3a1"
                                : "#a6adc8"
                        }

                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 65
                                height: 4
                                radius: 2
                                color: "#45475a"

                                Rectangle {
                                    width: parent.width *
                                        Math.max(0, Math.min(
                                            100, networkRow.modelData.signal
                                        )) / 100

                                    height: parent.height
                                    radius: 2

                                    color: networkRow.modelData.signal >= 60
                                        ? "#a6e3a1"
                                        : networkRow.modelData.signal >= 30
                                            ? "#f9e2af"
                                            : "#f38ba8"
                                }
                            }

                            Text {
                                text: networkRow.modelData.signal + "%"
                                font.pixelSize: 10
                                color: "#a6adc8"
                            }
                        }
                    }

                    ActionButton {
                        text: networkRow.modelData.connected
                            ? "Disconnect"
                            : "Connect"

                        highlighted: !networkRow.modelData.connected
                        enabled: !worker.running

                        onClicked: panel.chooseNetwork(
                            networkRow.modelData
                        )
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: passwordLayout.implicitHeight + 20

            visible: panel.selectedNetwork !== null

            radius: 7
            color: "#313244"

            ColumnLayout {
                id: passwordLayout

                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Text {
                    Layout.fillWidth: true

                    text: panel.selectedNetwork
                        ? "Password for " + panel.selectedNetwork.name
                        : ""

                    elide: Text.ElideRight
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#cdd6f4"
                }

                C.TextField {
                    id: passwordField

                    Layout.fillWidth: true
                    implicitHeight: 34

                    placeholderText: "Wi-Fi password"
                    placeholderTextColor: "#6c7086"

                    echoMode: TextInput.Password

                    inputMethodHints:
                        Qt.ImhHiddenText |
                        Qt.ImhNoPredictiveText |
                        Qt.ImhSensitiveData

                    color: "#cdd6f4"
                    font.family: "Inter"
                    font.pixelSize: 13

                    background: Rectangle {
                        radius: 5
                        color: "#181825"
                        border.color: "#585b70"
                    }

                    onAccepted: panel.submitPassword()

                    Keys.onEscapePressed: panel.closeRequested()
                }

                RowLayout {
                    Layout.fillWidth: true

                    ActionButton {
                        text: "Cancel"

                        onClicked: {
                            passwordField.text = ""
                            panel.selectedNetwork = null
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ActionButton {
                        text: "Connect"
                        highlighted: true

                        enabled: passwordField.text.length > 0 &&
                            !worker.running

                        onClicked: panel.submitPassword()
                    }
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

            color: panel.messageError
                ? "#f38ba8"
                : "#a6adc8"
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
                    Quickshell.execDetached([
                        "nm-connection-editor"
                    ])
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
