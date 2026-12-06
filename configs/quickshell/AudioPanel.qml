import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var micNode: Pipewire.defaultAudioSource

    readonly property var outputDevices:
        Pipewire.nodes.values.filter(
            n => n.audio && n.isSink && !n.isStream
        )

    readonly property var inputDevices:
        Pipewire.nodes.values.filter(
            n => n.audio && !n.isSink && !n.isStream
        )

    property int brightness: 0
    property bool brightnessReady: false
    property int pendingBrightness: -1
    property string brightnessDevice: ""
    property string message: ""

    signal closeRequested()

    PwObjectTracker {
        objects: panel.panelActive
            ? [panel.sink, panel.micNode].filter(n => !!n)
            : []
    }

    function refreshBrightness() {
        if (panelActive &&
            !brightnessReader.running &&
            !brightnessWriter.running &&
            pendingBrightness < 0 &&
            !brightnessSlider.pressed) {

            brightnessReader.running = true
        }
    }

    function queueBrightness(value) {
        brightness = Math.max(5, Math.min(100, Math.round(value)))
        pendingBrightness = brightness
        brightnessDelay.restart()
    }

    function applyBrightness() {
        if (brightnessWriter.running || pendingBrightness < 0)
            return

        const target = pendingBrightness
        pendingBrightness = -1

        brightnessWriter.command = [
            "brightnessctl",
            "-c", "backlight",
            "-d", brightnessDevice,
            "set", target + "%"
        ]

        brightnessWriter.running = true
    }

    onPanelActiveChanged: {
        if (panelActive) {
            message = ""
            refreshBrightness()
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: panel.panelActive
        onTriggered: panel.refreshBrightness()
    }

    Timer {
        id: brightnessDelay
        interval: 120
        onTriggered: panel.applyBrightness()
    }

    Process {
        id: brightnessReader

        command: [
            "brightnessctl",
            "-c", "backlight",
            "-m", "info"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("\n")[0].split(",")

                if (fields.length >= 5) {
                    const value = parseInt(fields[3], 10)

                    if (!isNaN(value)) {
                        panel.brightnessDevice = fields[0]
                        panel.brightnessReady = true

                        if (!brightnessSlider.pressed &&
                            panel.pendingBrightness < 0 &&
                            !brightnessWriter.running) {

                            panel.brightness = value
                        }
                    }
                }
            }
        }

        onExited: function(code, status) {
            if (code !== 0) {
                panel.brightnessReady = false
                panel.message = "Backlight information unavailable."
            }
        }
    }

    Process {
        id: brightnessWriter

        onExited: function(code, status) {
            if (code !== 0)
                panel.message = "Unable to change brightness."
            else
                panel.message = ""

            if (panel.pendingBrightness >= 0)
                brightnessDelay.restart()
            else
                panel.refreshBrightness()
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
            color: control.down ? "#585b70"
                : control.hovered ? "#45475a"
                : "#313244"

            opacity: control.enabled ? 1 : 0.6
        }
    }

    component ControlSlider: C.Slider {
        id: control

        property color accent: "#cba6f7"

        implicitHeight: 24
        from: 0
        to: 100
        stepSize: 1
        focusPolicy: Qt.NoFocus

        background: Rectangle {
            x: control.leftPadding
            y: control.topPadding +
                (control.availableHeight - height) / 2

            width: control.availableWidth
            height: 6
            radius: 3
            color: "#45475a"

            Rectangle {
                width: control.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: control.accent
            }
        }

        handle: Rectangle {
            x: control.leftPadding +
                control.visualPosition *
                (control.availableWidth - width)

            y: control.topPadding +
                (control.availableHeight - height) / 2

            width: 15
            height: 15
            radius: 8

            color: control.pressed
                ? "#cdd6f4"
                : control.accent
        }
    }

    component DeviceButton: C.Button {
        id: deviceButton

        property var nodeRef
        property bool selectedDevice: false

        implicitHeight: 42
        padding: 10
        focusPolicy: Qt.NoFocus
        hoverEnabled: true

        contentItem: RowLayout {
            spacing: 8

            Text {
                Layout.fillWidth: true

                text: deviceButton.nodeRef
                    ? (deviceButton.nodeRef.description ||
                       deviceButton.nodeRef.nickname ||
                       deviceButton.nodeRef.name)
                    : "Unknown device"

                elide: Text.ElideRight
                font.family: "Inter"
                font.pixelSize: 12
                color: "#cdd6f4"
            }

            Text {
                text: deviceButton.selectedDevice ? "Active" : ""
                color: "#a6e3a1"
                font.family: "Inter"
                font.pixelSize: 11
            }
        }

        background: Rectangle {
            radius: 6

            color: deviceButton.hovered
                ? "#45475a" : "#313244"

            border.width: deviceButton.selectedDevice ? 1 : 0
            border.color: "#a6e3a1"
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Text {
            text: "Sound & display"
            color: "#cdd6f4"
            font.family: "Inter"
            font.pixelSize: 20
            font.bold: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        Flickable {
            id: scrollArea

            Layout.fillWidth: true
            Layout.fillHeight: true

            clip: true
            contentWidth: width
            contentHeight: controls.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            C.ScrollBar.vertical: C.ScrollBar {
                policy: C.ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: controls

                width: Math.max(0, scrollArea.width - 10)
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Output volume"
                        color: "#cdd6f4"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Text {
                        text: panel.sink && panel.sink.audio
                            ? Math.round(panel.sink.audio.volume * 100) + "%"
                            : "--%"

                        color: "#a6adc8"
                        font.family: "Inter"
                        font.pixelSize: 12
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    ActionButton {
                        text: panel.sink && panel.sink.audio &&
                            panel.sink.audio.muted
                                ? "Unmute" : "Mute"

                        enabled: !!panel.sink && !!panel.sink.audio

                        onClicked: {
                            if (panel.sink && panel.sink.audio)
                                panel.sink.audio.muted =
                                    !panel.sink.audio.muted
                        }
                    }

                    ControlSlider {
                        Layout.fillWidth: true

                        enabled: !!panel.sink && !!panel.sink.audio

                        value: enabled
                            ? panel.sink.audio.volume * 100
                            : 0

                        onMoved: {
                            if (panel.sink && panel.sink.audio)
                                panel.sink.audio.volume = value / 100
                        }
                    }
                }

                Text {
                    text: "OUTPUT DEVICES"
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: panel.outputDevices

                    delegate: DeviceButton {
                        required property var modelData

                        Layout.fillWidth: true
                        nodeRef: modelData
                        selectedDevice: modelData === panel.sink

                        onClicked: {
                            Pipewire.preferredDefaultAudioSink = nodeRef
                        }
                    }
                }

                Text {
                    visible: panel.outputDevices.length === 0
                    text: "No audio output available."
                    color: "#a6adc8"
                    font.pixelSize: 12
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
                        text: "Microphone"
                        color: "#cdd6f4"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Text {
                        text: panel.micNode && panel.micNode.audio
                            ? Math.round(
                                panel.micNode.audio.volume * 100
                            ) + "%"
                            : "--%"

                        color: "#a6adc8"
                        font.pixelSize: 12
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    ActionButton {
                        text: panel.micNode && panel.micNode.audio &&
                            panel.micNode.audio.muted
                                ? "Unmute" : "Mute"

                        enabled: !!panel.micNode &&
                            !!panel.micNode.audio

                        onClicked: {
                            if (panel.micNode && panel.micNode.audio)
                                panel.micNode.audio.muted =
                                    !panel.micNode.audio.muted
                        }
                    }

                    ControlSlider {
                        Layout.fillWidth: true
                        accent: "#89b4fa"

                        enabled: !!panel.micNode &&
                            !!panel.micNode.audio

                        value: enabled
                            ? panel.micNode.audio.volume * 100
                            : 0

                        onMoved: {
                            if (panel.micNode && panel.micNode.audio)
                                panel.micNode.audio.volume = value / 100
                        }
                    }
                }

                Text {
                    text: "INPUT DEVICES"
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: panel.inputDevices

                    delegate: DeviceButton {
                        required property var modelData

                        Layout.fillWidth: true
                        nodeRef: modelData
                        selectedDevice: modelData === panel.micNode

                        onClicked: {
                            Pipewire.preferredDefaultAudioSource = nodeRef
                        }
                    }
                }

                Text {
                    visible: panel.inputDevices.length === 0
                    text: "No microphone available."
                    color: "#a6adc8"
                    font.pixelSize: 12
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
                        text: "Screen brightness"
                        color: "#cdd6f4"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Text {
                        text: panel.brightnessReady
                            ? panel.brightness + "%"
                            : "--%"

                        color: "#f9e2af"
                        font.pixelSize: 12
                    }
                }

                ControlSlider {
                    id: brightnessSlider

                    Layout.fillWidth: true
                    accent: "#f9e2af"
                    from: 5
                    to: 100

                    enabled: panel.brightnessReady
                    value: panel.brightness

                    onMoved: panel.queueBrightness(value)
                }

                Text {
                    Layout.fillWidth: true
                    visible: panel.message.length > 0

                    text: panel.message
                    wrapMode: Text.WordWrap
                    color: "#f9e2af"
                    font.pixelSize: 11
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
                text: "PipeWire · Display backlight"
                color: "#a6adc8"
                font.family: "Inter"
                font.pixelSize: 10
            }

            ActionButton {
                text: "Close"
                onClicked: panel.closeRequested()
            }
        }
    }
}
