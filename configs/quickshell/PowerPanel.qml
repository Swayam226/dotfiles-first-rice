import Quickshell
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

Item {
    id: panel

    property bool panelActive: false

    readonly property var battery: UPower.displayDevice

    readonly property bool batteryReady:
        !!battery && battery.ready && battery.isLaptopBattery

    readonly property real charge:
        batteryReady
            ? Math.max(0, Math.min(1, battery.percentage))
            : 0

    readonly property color chargeColor:
        charge <= 0.15 ? "#f38ba8"
        : charge <= 0.30 ? "#f9e2af"
        : "#a6e3a1"

    signal closeRequested()

    function formatTime(seconds) {
        if (!seconds || seconds <= 0)
            return "Calculating..."

        const minutes = Math.round(seconds / 60)
        const hours = Math.floor(minutes / 60)
        const remainder = minutes % 60

        return hours > 0
            ? hours + "h " + remainder + "m"
            : remainder + "m"
    }

    function batteryStatus() {
        if (!batteryReady)
            return "Battery unavailable"

        switch (battery.state) {
        case UPowerDeviceState.Charging:
            return "Charging"
        case UPowerDeviceState.Discharging:
            return "On battery"
        case UPowerDeviceState.FullyCharged:
            return "Fully charged"
        case UPowerDeviceState.PendingCharge:
            return "Plugged in"
        default:
            return UPower.onBattery ? "On battery" : "Plugged in"
        }
    }

    function remainingTime() {
        if (!batteryReady)
            return "No battery information"

        if (battery.state === UPowerDeviceState.Charging)
            return formatTime(battery.timeToFull) + " until full"

        if (battery.state === UPowerDeviceState.Discharging)
            return formatTime(battery.timeToEmpty) + " remaining"

        if (battery.state === UPowerDeviceState.FullyCharged)
            return "Charging complete"

        return "Connected to external power"
    }

    component ProfileButton: C.Button {
        id: control

        property int profileValue
        property string description
        property color accent: "#cba6f7"

        readonly property bool selected:
            PowerProfiles.profile === profileValue

        implicitHeight: 56
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        padding: 10

        contentItem: RowLayout {
            spacing: 12

            Rectangle {
                width: 8
                height: 28
                radius: 4
                color: control.accent
                opacity: control.enabled ? 1 : 0.3
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: control.text
                    color: control.enabled
                        ? "#cdd6f4" : "#6c7086"
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.bold: control.selected
                }

                Text {
                    Layout.fillWidth: true
                    text: control.description
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            Text {
                text: control.selected ? "Selected" : ""
                color: control.accent
                font.family: "Inter"
                font.pixelSize: 11
            }
        }

        background: Rectangle {
            radius: 7
            color: control.down ? "#585b70"
                : control.hovered ? "#45475a"
                : "#313244"

            border.width: control.selected ? 1 : 0
            border.color: control.accent
        }

        onClicked: PowerProfiles.profile = profileValue
    }

    component StatCard: Rectangle {
        id: stat

        property string label
        property string reading

        implicitHeight: 54
        radius: 7
        color: "#313244"

        Column {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Text {
                text: stat.label
                color: "#a6adc8"
                font.family: "Inter"
                font.pixelSize: 11
            }

            Text {
                text: stat.reading
                color: "#cdd6f4"
                font.family: "Inter"
                font.pixelSize: 15
                font.bold: true
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 9

        Text {
            text: "Power management"
            font.family: "Inter"
            font.pixelSize: 20
            font.bold: true
            color: "#cdd6f4"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: panel.batteryReady
                    ? Math.round(panel.charge * 100) + "%"
                    : "--%"

                font.family: "Inter"
                font.pixelSize: 34
                font.bold: true
                color: panel.chargeColor
            }

            Item {
                Layout.fillWidth: true
            }

            ColumnLayout {
                spacing: 3

                Text {
                    text: panel.batteryStatus()
                    color: "#cdd6f4"
                    font.family: "Inter"
                    font.pixelSize: 13
                }

                Text {
                    text: panel.remainingTime()
                    color: "#a6adc8"
                    font.family: "Inter"
                    font.pixelSize: 11
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 7
            radius: 4
            color: "#45475a"

            Rectangle {
                width: parent.width * panel.charge
                height: parent.height
                radius: 4
                color: panel.chargeColor
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            StatCard {
                Layout.fillWidth: true

                label: UPower.onBattery
                    ? "Power draw" : "Battery power"

                reading: panel.batteryReady
                    ? Math.abs(panel.battery.changeRate).toFixed(1) + " W"
                    : "Unavailable"
            }

            StatCard {
                Layout.fillWidth: true

                label: "Stored energy"

                reading: panel.batteryReady
                    ? panel.battery.energy.toFixed(1) + " Wh"
                    : "Unavailable"
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#45475a"
        }

        Text {
            text: "POWER PROFILES"
            color: "#a6adc8"
            font.family: "Inter"
            font.pixelSize: 11
            font.bold: true
        }

        ProfileButton {
            Layout.fillWidth: true

            text: "Power Saver"
            description: "Reduce power consumption"
            profileValue: PowerProfile.PowerSaver
            accent: "#a6e3a1"
        }

        ProfileButton {
            Layout.fillWidth: true

            text: "Balanced"
            description: "Everyday computing"
            profileValue: PowerProfile.Balanced
            accent: "#cba6f7"
        }

        ProfileButton {
            Layout.fillWidth: true

            text: "Performance"

            description: PowerProfiles.hasPerformanceProfile
                ? "Prioritize system performance"
                : "Not supported by this system"

            profileValue: PowerProfile.Performance
            accent: "#f9e2af"
            enabled: PowerProfiles.hasPerformanceProfile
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

            Text {
                Layout.fillWidth: true
                text: "Managed by system power services"
                font.family: "Inter"
                font.pixelSize: 10
                color: "#a6adc8"
                elide: Text.ElideRight
            }

            C.Button {
                text: "Close"
                implicitWidth: 65
                implicitHeight: 30
                focusPolicy: Qt.NoFocus

                contentItem: Text {
                    text: "Close"
                    color: "#cdd6f4"
                    font.family: "Inter"
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    radius: 6
                    color: "#313244"
                }

                onClicked: panel.closeRequested()
            }
        }
    }
}
