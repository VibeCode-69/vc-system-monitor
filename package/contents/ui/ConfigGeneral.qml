import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import "../code/Sensors.js" as Sensors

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
    property alias cfg_automaticPanelTextSize: automaticPanelTextSize.checked
    property alias cfg_panelTextSize: panelTextSize.value
    property alias cfg_customPanelColor: customPanelColor.checked
    property alias cfg_panelColor: panelColor.swatch
    property alias cfg_graphColor: graphColor.swatch
    property alias cfg_graphSecondaryColor: graphSecondaryColor.swatch
    property alias cfg_showGraphs: showGraphs.checked
    property alias cfg_binaryMemory: binaryMemory.checked
    property alias cfg_fahrenheit: fahrenheit.checked
    property string cfg_gpuSelector
    property string cfg_cpuTemperatureSensor
    property string cfg_gpuTemperatureSensor
    property string cfg_vramTemperatureSensor
    property alias cfg_temperatureWarnings: temperatureWarnings.checked
    property alias cfg_cpuWarning: cpuThresholds.warning
    property alias cfg_cpuCritical: cpuThresholds.critical
    property alias cfg_gpuWarning: gpuThresholds.warning
    property alias cfg_gpuCritical: gpuThresholds.critical
    property alias cfg_vramWarning: vramThresholds.warning
    property alias cfg_vramCritical: vramThresholds.critical
    property alias cfg_warningColor: warningColor.swatch
    property alias cfg_criticalColor: criticalColor.swatch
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
    property bool cfg_automaticPanelTextSizeDefault
    property int cfg_panelTextSizeDefault
    property bool cfg_customPanelColorDefault
    property color cfg_panelColorDefault
    property color cfg_graphColorDefault
    property color cfg_graphSecondaryColorDefault
    property bool cfg_showGraphsDefault
    property bool cfg_binaryMemoryDefault
    property bool cfg_fahrenheitDefault
    property string cfg_gpuSelectorDefault
    property string cfg_cpuTemperatureSensorDefault
    property string cfg_gpuTemperatureSensorDefault
    property string cfg_vramTemperatureSensorDefault
    property bool cfg_temperatureWarningsDefault
    property int cfg_cpuWarningDefault
    property int cfg_cpuCriticalDefault
    property int cfg_gpuWarningDefault
    property int cfg_gpuCriticalDefault
    property int cfg_vramWarningDefault
    property int cfg_vramCriticalDefault
    property color cfg_warningColorDefault
    property color cfg_criticalColorDefault

    property var sensorCatalog: Sensors.catalog("")
    readonly property var activeGpu: Sensors.findGpu(sensorCatalog, cfg_gpuSelector)
    readonly property string catalogCommand: "/bin/bash " + Sensors.shellQuote(decodeURIComponent(
        String(Qt.resolvedUrl("../code/read-sensors.sh")).replace(/^file:\/\//, ""))) + " --list-sensors"

    P5Support.DataSource {
        id: discovery
        engine: "executable"
        onNewData: function (source, data) {
            discovery.disconnectSource(source);
            page.sensorCatalog = Sensors.catalog(data["stdout"] || "");
        }
    }

    Component.onCompleted: discovery.connectSource(catalogCommand)

    ColorDialog {
        id: colors
        property ColorButton control
        onAccepted: control.swatch = selectedColor
    }

    component ColorButton: RowLayout {
        id: colorField
        property color swatch: "white"
        required property string description

        spacing: Kirigami.Units.smallSpacing

        Rectangle {
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            color: colorField.swatch
            border.color: Kirigami.Theme.disabledTextColor
        }

        QQC2.Button {
            text: String(colorField.swatch)
            Accessible.name: colorField.description + " " + text
            onClicked: {
                colors.control = colorField;
                colors.selectedColor = colorField.swatch;
                colors.open();
            }
        }
    }

    component SensorChoice: QQC2.ComboBox {
        required property var options
        required property string selectedValue
        property string automaticLabel: "Automatic"
        property string savedLabel: "Unavailable · " + selectedValue
        readonly property var choices: {
            const choices = [{ label: automaticLabel, value: "" }].concat(options);
            if (selectedValue && !choices.some(choice => choice.value === selectedValue))
                choices.push({ label: savedLabel, value: selectedValue });
            return choices;
        }

        Layout.minimumWidth: 0
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.fillWidth: true
        model: choices
        textRole: "label"
        valueRole: "value"
        currentIndex: choices.findIndex(choice => choice.value === selectedValue)
    }

    component Thresholds: RowLayout {
        property alias warning: warningEntry.value
        property alias critical: criticalEntry.value

        QQC2.Label { text: "Warning" }
        QQC2.SpinBox {
            id: warningEntry
            from: 0
            to: 149
            editable: true
            Accessible.name: "Warning temperature in Celsius"
            onValueModified: criticalEntry.value = Math.max(criticalEntry.value, value + 1)
        }

        QQC2.Label { text: "Critical" }
        QQC2.SpinBox {
            id: criticalEntry
            from: 1
            to: 150
            editable: true
            Accessible.name: "Critical temperature in Celsius"
            onValueModified: warningEntry.value = Math.min(warningEntry.value, value - 1)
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
            QQC2.CheckBox { id: showCpuTemperature; text: "Temperature" }
            QQC2.CheckBox { id: showCpuPower; text: "Power (W)" }
        }

        RowLayout {
            Kirigami.FormData.label: "GPU"
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox { id: showGpuUsage; text: "Usage (%)" }
            QQC2.CheckBox { id: showGpuHotspot; text: "Temperature" }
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

        QQC2.CheckBox {
            id: automaticPanelTextSize
            Kirigami.FormData.label: "Panel text size"
            text: "Fit to panel"
        }

        QQC2.SpinBox {
            id: panelTextSize
            Kirigami.FormData.label: "Manual size (px)"
            enabled: !automaticPanelTextSize.checked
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
            Kirigami.FormData.label: "Temperature warnings (°C)"
        }

        QQC2.CheckBox {
            id: temperatureWarnings
            text: "Color temperatures at warning and critical levels"
        }

        Thresholds {
            id: cpuThresholds
            Kirigami.FormData.label: "CPU"
            enabled: temperatureWarnings.checked
        }
        Thresholds {
            id: gpuThresholds
            Kirigami.FormData.label: "GPU"
            enabled: temperatureWarnings.checked
        }
        Thresholds {
            id: vramThresholds
            Kirigami.FormData.label: "VRAM"
            enabled: temperatureWarnings.checked
        }
        ColorButton {
            id: warningColor
            Kirigami.FormData.label: "Warning color"
            description: "Choose warning color"
            enabled: temperatureWarnings.checked
        }
        ColorButton {
            id: criticalColor
            Kirigami.FormData.label: "Critical color"
            description: "Choose critical color"
            enabled: temperatureWarnings.checked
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

        QQC2.Label {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Sensors"
        }

        SensorChoice {
            Kirigami.FormData.label: "Graphics card"
            options: Sensors.gpuOptions(page.sensorCatalog)
            selectedValue: page.cfg_gpuSelector
            automaticLabel: "Automatic" + (page.sensorCatalog.automaticGpu
                ? " · " + (Sensors.findGpu(page.sensorCatalog, "")?.label ?? page.sensorCatalog.automaticGpu) : "")
            savedLabel: page.activeGpu ? page.activeGpu.label : "Unavailable · " + selectedValue
            onActivated: page.cfg_gpuSelector = currentValue
        }

        SensorChoice {
            Kirigami.FormData.label: "CPU temperature"
            options: Sensors.temperatureOptions(page.sensorCatalog, "")
            selectedValue: page.cfg_cpuTemperatureSensor
            automaticLabel: "Automatic (CPU package)"
            onActivated: page.cfg_cpuTemperatureSensor = currentValue
        }

        SensorChoice {
            Kirigami.FormData.label: "GPU temperature"
            options: Sensors.temperatureOptions(page.sensorCatalog, page.activeGpu?.id ?? "")
            selectedValue: page.cfg_gpuTemperatureSensor
            automaticLabel: "Automatic (hotspot)"
            onActivated: page.cfg_gpuTemperatureSensor = currentValue
        }

        SensorChoice {
            Kirigami.FormData.label: "VRAM temperature"
            options: Sensors.temperatureOptions(page.sensorCatalog, page.activeGpu?.id ?? "")
            selectedValue: page.cfg_vramTemperatureSensor
            automaticLabel: "Automatic (video memory)"
            onActivated: page.cfg_vramTemperatureSensor = currentValue
        }
    }
}
