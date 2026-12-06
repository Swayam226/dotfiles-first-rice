import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false
    property bool loaded: false

    property var stats: ({})
    property var history: []

    property string sortMode: "cpu"
    property string errorMessage: ""

    signal closeRequested()

    function gib(value) {
        return Number(value || 0).toFixed(1) + " GiB"
    }

    function percent(used, total) {
        return total > 0 ? 100 * used / total : 0
    }

    function usageText(used, total) {
        return Number(used || 0).toFixed(1) +
            " / " + gib(total)
    }

    function diskText(disk) {
        return disk
            ? usageText(disk.used, disk.total)
            : "Unavailable"
    }

    onPanelActiveChanged: {
        if (panelActive) {
            history = []
            loaded = false
            errorMessage = ""
        }
    }

    Process {
        id: monitor

        running: panel.panelActive

        command: [
            "/usr/bin/python3",
            Quickshell.shellPath("resources.py")
        ]

        stdout: SplitParser {
            onRead: function(data) {
                if (!panel.panelActive)
                    return

                try {
                    const result = JSON.parse(data)

                    panel.stats = result

                    panel.history = panel.history
                        .concat([result.cpu])
                        .slice(-30)

                    panel.loaded = true
                    panel.errorMessage = ""

                } catch (error) {
                    panel.errorMessage =
                        "Unable to read resource statistics."
                }
            }
        }

        onExited: function(code, status) {
            if (panel.panelActive)
                panel.errorMessage = "Monitoring process stopped."
        }
    }

    component ActionButton: C.Button {
        id: control

        implicitHeight: 30
        implicitWidth: Math.max(
            48, buttonLabel.implicitWidth + 22
        )

        padding: 7
        focusPolicy: Qt.NoFocus
        hoverEnabled: true

        contentItem: Text {
            id: buttonLabel

            text: control.text

            color: control.highlighted
                ? "#cba6f7"
                : "#cdd6f4"

            font.family: "Inter"
            font.pixelSize: 12

            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 6

            color: control.down ? "#585b70"
                : control.hovered || control.highlighted
                    ? "#45475a"
                    : "#313244"
        }
    }

    component UsageRow: ColumnLayout {
        id: usage

        property string statTitle
        property string statValue
        property real amount: 0
        property color accent: "#cba6f7"

        spacing: 5

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true

                text: usage.statTitle
                color: "#cdd6f4"
                font.family: "Inter"
                font.pixelSize: 12
            }

            Text {
                text: usage.statValue

                color: "#a6adc8"
                font.family: "Inter"
                font.pixelSize: 11
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 5

            radius: 3
            color: "#45475a"

            Rectangle {
                width: parent.width *
                    Math.max(
                        0,
                        Math.min(100, usage.amount)
                    ) / 100

                height: parent.height
                radius: 3
                color: usage.accent
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true

                text: "System resources"
                color: "#cdd6f4"
                font.family: "Inter"
                font.pixelSize: 20
                font.bold: true
            }

            Text {
                text: panel.loaded ? "Live" : "Sampling..."
                color: "#a6e3a1"
                font.family: "Inter"
                font.pixelSize: 11
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        Text {
            Layout.fillWidth: true
            visible: !panel.loaded || panel.errorMessage.length > 0

            text: panel.errorMessage ||
                "Collecting system statistics..."

            color: "#a6adc8"
            font.family: "Inter"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Flickable {
            id: scrollArea

            Layout.fillWidth: true
            Layout.fillHeight: true

            visible: panel.loaded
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
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: "CPU utilization"
                            color: "#a6adc8"
                            font.family: "Inter"
                            font.pixelSize: 11
                        }

                        Text {
                            text: Number(
                                panel.stats.cpu || 0
                            ).toFixed(1) + "%"

                            color: "#cba6f7"
                            font.family: "Inter"
                            font.pixelSize: 30
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        spacing: 3

                        Text {
                            text: "Temperature"
                            color: "#a6adc8"
                            font.family: "Inter"
                            font.pixelSize: 11
                        }

                        Text {
                            text: panel.stats.temperature == null
                                ? "N/A"
                                : Math.round(
                                    panel.stats.temperature
                                  ) + "°C"

                            color: panel.stats.temperature >= 90
                                ? "#f38ba8"
                                : panel.stats.temperature >= 75
                                    ? "#f9e2af"
                                    : "#a6e3a1"

                            font.family: "Inter"
                            font.pixelSize: 25
                            font.bold: true
                        }
                    }
                }

                Rectangle {
                    id: graph

                    Layout.fillWidth: true
                    Layout.preferredHeight: 75

                    radius: 7
                    color: "#181825"

                    Repeater {
                        model: 3

                        delegate: Rectangle {
                            required property int index

                            x: 6
                            y: (index + 1) * graph.height / 4
                            width: graph.width - 12
                            height: 1
                            color: "#313244"
                        }
                    }

                    Repeater {
                        model: 30

                        delegate: Rectangle {
                            required property int index

                            readonly property int sampleIndex:
                                index - (30 - panel.history.length)

                            readonly property real sampleValue:
                                sampleIndex >= 0
                                    ? panel.history[sampleIndex]
                                    : 0

                            visible: sampleIndex >= 0

                            x: 5 + index * (graph.width - 10) / 30

                            width: Math.max(
                                1,
                                (graph.width - 10) / 30 - 3
                            )

                            height: Math.max(
                                1,
                                (graph.height - 10) *
                                Math.min(100, sampleValue) / 100
                            )

                            y: graph.height - height - 5

                            radius: 2
                            color: "#cba6f7"
                        }
                    }
                }

                Text {
                    text: "CPU history · last " +
                        panel.history.length * 2 + " seconds"

                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 10
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#45475a"
                }

                UsageRow {
                    Layout.fillWidth: true

                    statTitle: "Memory"

                    statValue: panel.usageText(
                        panel.stats.ramUsed,
                        panel.stats.ramTotal
                    )

                    amount: panel.percent(
                        panel.stats.ramUsed,
                        panel.stats.ramTotal
                    )

                    accent: "#89b4fa"
                }

                Text {
                    text: panel.gib(
                        panel.stats.ramAvailable
                    ) + " available"

                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                }

                UsageRow {
                    Layout.fillWidth: true

                    statTitle: "Swap"

                    statValue: panel.usageText(
                        panel.stats.swapUsed,
                        panel.stats.swapTotal
                    )

                    amount: panel.percent(
                        panel.stats.swapUsed,
                        panel.stats.swapTotal
                    )

                    accent: "#f9e2af"
                }

                Text {
                    text: panel.stats.zramMemory == null
                        ? "ZRAM statistics unavailable"
                        : "ZRAM physical memory: " +
                            panel.gib(panel.stats.zramMemory)

                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                }

                UsageRow {
                    Layout.fillWidth: true

                    statTitle: "Fedora storage"
                    statValue: panel.diskText(panel.stats.rootDisk)

                    amount: panel.stats.rootDisk
                        ? panel.stats.rootDisk.percent
                        : 0

                    accent: "#a6e3a1"
                }

                UsageRow {
                    Layout.fillWidth: true

                    statTitle: "My Space"

                    statValue: panel.stats.sharedDisk
                        ? panel.diskText(panel.stats.sharedDisk)
                        : "Not mounted"

                    amount: panel.stats.sharedDisk
                        ? panel.stats.sharedDisk.percent
                        : 0

                    accent: "#a6e3a1"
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

                        text: "Top processes"
                        color: "#cdd6f4"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.bold: true
                    }

                    ActionButton {
                        text: "CPU"
                        highlighted: panel.sortMode === "cpu"

                        onClicked: panel.sortMode = "cpu"
                    }

                    ActionButton {
                        text: "RAM"
                        highlighted: panel.sortMode === "ram"

                        onClicked: panel.sortMode = "ram"
                    }
                }

                Repeater {
                    model: panel.sortMode === "cpu"
                        ? panel.stats.topCpu || []
                        : panel.stats.topRam || []

                    delegate: Rectangle {
                        id: processRow

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 33

                        radius: 6
                        color: "#313244"

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Text {
                                Layout.fillWidth: true

                                text: processRow.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight

                                color: "#cdd6f4"
                                font.family: "Inter"
                                font.pixelSize: 12
                            }

                            Text {
                                text: "PID " +
                                    processRow.modelData.pid

                                color: "#6c7086"
                                font.family: "Inter"
                                font.pixelSize: 10
                            }

                            Text {
                                Layout.preferredWidth: 75

                                text: panel.sortMode === "cpu"
                                    ? processRow.modelData.cpu
                                        .toFixed(1) + "%"
                                    : processRow.modelData.ram +
                                        " MiB"

                                horizontalAlignment: Text.AlignRight

                                color: panel.sortMode === "cpu"
                                    ? "#cba6f7"
                                    : "#89b4fa"

                                font.family: "Inter"
                                font.pixelSize: 12
                            }
                        }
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

                text: "Linux system statistics · 2s refresh"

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
