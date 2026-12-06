import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false
    property int monthOffset: 0

    readonly property date today: clock.date

    readonly property date displayedMonth: new Date(
        today.getFullYear(),
        today.getMonth() + monthOffset,
        1
    )

    readonly property int firstDayOffset:
        (displayedMonth.getDay() + 6) % 7

    readonly property int daysInMonth: new Date(
        displayedMonth.getFullYear(),
        displayedMonth.getMonth() + 1,
        0
    ).getDate()

    signal closeRequested()

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    onPanelActiveChanged: {
        if (panelActive)
            monthOffset = 0
    }

    component ActionButton: C.Button {
        id: control

        implicitHeight: 32
        implicitWidth: Math.max(34, buttonLabel.implicitWidth + 20)

        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        padding: 8

        contentItem: Text {
            id: buttonLabel

            text: control.text
            color: "#cdd6f4"
            font.family: "Inter"
            font.pixelSize: 13

            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 6

            color: control.down ? "#585b70"
                : control.hovered ? "#45475a"
                : "#313244"
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Text {
            Layout.fillWidth: true

            text: Qt.formatDateTime(clock.date, "HH:mm")

            font.family: "Inter"
            font.pixelSize: 42
            font.bold: true
            color: "#cdd6f4"

            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            Layout.fillWidth: true

            text: Qt.formatDateTime(
                clock.date,
                "dddd, d MMMM yyyy"
            )

            font.family: "Inter"
            font.pixelSize: 13
            color: "#a6adc8"

            horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ActionButton {
                text: "‹"
                onClicked: panel.monthOffset--
            }

            Text {
                Layout.fillWidth: true

                text: Qt.formatDate(
                    panel.displayedMonth,
                    "MMMM yyyy"
                )

                font.family: "Inter"
                font.pixelSize: 15
                font.bold: true
                color: "#cdd6f4"

                horizontalAlignment: Text.AlignHCenter
            }

            ActionButton {
                text: "›"
                onClicked: panel.monthOffset++
            }
        }

        GridLayout {
            Layout.fillWidth: true

            columns: 7
            rowSpacing: 4
            columnSpacing: 4

            Repeater {
                model: [
                    "Mon", "Tue", "Wed", "Thu",
                    "Fri", "Sat", "Sun"
                ]

                delegate: Text {
                    required property string modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 24

                    text: modelData

                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 10

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Repeater {
                model: 42

                delegate: Rectangle {
                    id: dayCell

                    required property int index

                    readonly property int dayNumber:
                        index - panel.firstDayOffset + 1

                    readonly property bool validDay:
                        dayNumber >= 1 &&
                        dayNumber <= panel.daysInMonth

                    readonly property bool isToday:
                        validDay &&
                        panel.monthOffset === 0 &&
                        dayNumber === panel.today.getDate()

                    readonly property bool weekend:
                        index % 7 >= 5

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 30

                    radius: 6

                    color: isToday
                        ? "#cba6f7"
                        : "transparent"

                    Text {
                        anchors.centerIn: parent

                        text: dayCell.validDay
                            ? dayCell.dayNumber
                            : ""

                        color: dayCell.isToday
                            ? "#1e1e2e"
                            : dayCell.weekend
                                ? "#a6adc8"
                                : "#cdd6f4"

                        font.family: "Inter"
                        font.pixelSize: 13
                        font.bold: dayCell.isToday
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        RowLayout {
            Layout.fillWidth: true

            ActionButton {
                text: "Back to today"
                onClicked: panel.monthOffset = 0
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
