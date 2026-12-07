import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page

    implicitWidth: Kirigami.Units.gridUnit * 32
    implicitHeight: Kirigami.Units.gridUnit * 24

    property alias cfg_showCpuUsage: showCpuUsage.checked
    property alias cfg_showCpuTemperature: showCpuTemperature.checked
    property alias cfg_showCpuPower: showCpuPower.checked
    property alias cfg_showGpuUsage: showGpuUsage.checked
    property alias cfg_showGpuHotspot: showGpuHotspot.checked
    property alias cfg_showGpuPower: showGpuPower.checked
    property alias cfg_showVramPercent: showVramPercent.checked
    property alias cfg_showVramUsed: showVramUsed.checked
    property alias cfg_showVramTemperature: showVramTemperature.checked
    property alias cfg_showRamPercent: showRamPercent.checked
    property alias cfg_showRamUsed: showRamUsed.checked
    property alias cfg_updateInterval: updateInterval.value
    property alias cfg_panelTextSize: panelTextSize.value
    property alias cfg_customPanelColor: customPanelColor.checked
    property alias cfg_panelColor: panelColor.swatch
    property alias cfg_graphColor: graphColor.swatch
    property alias cfg_graphSecondaryColor: graphSecondaryColor.swatch
    property alias cfg_showGraphs: showGraphs.checked
    property alias cfg_binaryMemory: binaryMemory.checked
    property alias cfg_fahrenheit: fahrenheit.checked
    property alias cfg_gpuSelector: gpuSelector.text
    property bool cfg_showCpuUsageDefault
    property bool cfg_showCpuTemperatureDefault
    property bool cfg_showCpuPowerDefault
    property bool cfg_showGpuUsageDefault
    property bool cfg_showGpuHotspotDefault
    property bool cfg_showGpuPowerDefault
    property bool cfg_showVramPercentDefault
    property bool cfg_showVramUsedDefault
    property bool cfg_showVramTemperatureDefault
    property bool cfg_showRamPercentDefault
    property bool cfg_showRamUsedDefault
    property int cfg_updateIntervalDefault
    property int cfg_panelTextSizeDefault
    property bool cfg_customPanelColorDefault
    property color cfg_panelColorDefault
    property color cfg_graphColorDefault
    property color cfg_graphSecondaryColorDefault
    property bool cfg_showGraphsDefault
    property bool cfg_binaryMemoryDefault
    property bool cfg_fahrenheitDefault
    property string cfg_gpuSelectorDefault

    ColorDialog {
        id: colors
        property ColorButton control
        onAccepted: control.swatch = selectedColor
    }

    component ColorButton: QQC2.Button {
        id: button
        property color swatch: "white"
        required property string description

        text: String(swatch)
        Accessible.name: description
        onClicked: {
            colors.control = button;
            colors.selectedColor = swatch;
            colors.open();
        }

        contentItem: RowLayout {
            Rectangle {
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                color: button.swatch
                border.color: Kirigami.Theme.disabledTextColor
            }

            QQC2.Label {
                text: button.text
            }
        }
    }

    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Panel metrics"
        }

        RowLayout {
            Kirigami.FormData.label: "CPU"
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox { id: showCpuUsage; text: "Usage (%)" }
            QQC2.CheckBox { id: showCpuTemperature; text: "Tctl" }
            QQC2.CheckBox { id: showCpuPower; text: "Power (W)" }
        }

        RowLayout {
            Kirigami.FormData.label: "GPU"
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox { id: showGpuUsage; text: "Usage (%)" }
            QQC2.CheckBox { id: showGpuHotspot; text: "Hotspot" }
            QQC2.CheckBox { id: showGpuPower; text: "Power (W)" }
        }

        RowLayout {
            Kirigami.FormData.label: "VRAM"
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox { id: showVramPercent; text: "Used (%)" }
            QQC2.CheckBox { id: showVramUsed; text: "Used memory" }
            QQC2.CheckBox { id: showVramTemperature; text: "Memory temperature" }
        }

        RowLayout {
            Kirigami.FormData.label: "RAM"
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox { id: showRamPercent; text: "Used (%)" }
            QQC2.CheckBox { id: showRamUsed; text: "Used memory" }
        }

        QQC2.Label {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Display"
        }

        QQC2.SpinBox {
            id: panelTextSize
            Kirigami.FormData.label: "Panel text size"
            from: 8
            to: 24
            editable: true
        }

        QQC2.CheckBox {
            id: customPanelColor
            Kirigami.FormData.label: "Panel text color"
            text: "Use custom color"
        }

        ColorButton {
            id: panelColor
            description: "Choose panel text color"
            enabled: customPanelColor.checked
        }

        QQC2.CheckBox {
            id: binaryMemory
            Kirigami.FormData.label: "Units"
            text: "Use GiB instead of GB"
        }

        QQC2.CheckBox {
            id: fahrenheit
            text: "Use Fahrenheit instead of Celsius"
        }

        QQC2.CheckBox {
            id: showGraphs
            Kirigami.FormData.label: "Popup graphs"
            text: "Show history graphs"
        }

        ColorButton {
            id: graphColor
            Kirigami.FormData.label: "Main graph color"
            description: "Choose main graph color"
            enabled: showGraphs.checked
        }

        ColorButton {
            id: graphSecondaryColor
            Kirigami.FormData.label: "Secondary graph color"
            description: "Choose secondary graph color"
            enabled: showGraphs.checked
        }

        QQC2.Label {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Sampling"
        }

        QQC2.SpinBox {
            id: updateInterval
            Kirigami.FormData.label: "Update interval (ms)"
            from: 500
            to: 10000
            stepSize: 500
            editable: true
        }

        QQC2.TextField {
            id: gpuSelector
            Kirigami.FormData.label: "GPU PCI identifier"
            placeholderText: "1002:7550:1458:2424"
            selectByMouse: true
            maximumLength: 19
            validator: RegularExpressionValidator {
                regularExpression: /(?:[0-9a-fA-F]{4}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}\.[0-7]|(?:[0-9a-fA-F]{4}:){3}[0-9a-fA-F]{4})/
            }
        }
    }
}
