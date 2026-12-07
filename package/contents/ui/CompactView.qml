pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../code/Sensors.js" as Sensors

Item {
    id: panel

    required property var parentRef

    readonly property var settings: parentRef.settings
    readonly property var gpu: parentRef.selectedGpu
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int availableSize: !vertical && height > 0
        ? Math.max(5, Math.floor((height - 2) / 2.35)) : 24
    readonly property int automaticSize: vertical
        ? (width > 0 ? Math.floor(width / 6) : 11) : (height > 0 ? availableSize : 11)
    readonly property int textSize: Math.min(availableSize, settings.automaticPanelTextSize
        ? Math.max(8, Math.min(24, automaticSize)) : settings.panelTextSize)
    readonly property int iconSize: Math.round(textSize * 1.33)
    readonly property int sectionPadding: Math.max(2, Math.floor(Kirigami.Units.smallSpacing / 2))
    readonly property string metricSeparator: "\u2009·\u2009"
    readonly property string temperatureExample: settings.fahrenheit ? "199 °F" : "99 °C"
    readonly property var sections: [
        { title: "CPU", icon: "am-cpu-symbolic", page: 0, metrics: [
            [settings.showCpuUsage, "Usage", parentRef.metric(parentRef.cpuUsageAvailable ? parentRef.cpuTotal : null, "%"), "100%"],
            [settings.showCpuTemperature, settings.cpuTemperatureSensor ? "Temperature" : parentRef.cpuPackageTemperatureLabel,
                parentRef.temp(parentRef.cpuTemperature), temperatureExample,
                parentRef.temperatureColor(parentRef.cpuTemperature, settings.cpuWarning, settings.cpuCritical, parentRef.panelColor)],
            [settings.showCpuPower, "Package power", parentRef.metric(parentRef.cpuPower, "W"), "999 W"]
        ] },
        { title: "GPU", icon: "am-gpu-symbolic", page: 5, metrics: [
            [settings.showGpuUsage, "Usage", parentRef.gpuUsageText(), "100%"],
            [settings.showGpuHotspot, settings.gpuTemperatureSensor ? "Temperature" : "Hotspot",
                parentRef.temp(parentRef.gpuTemperature), temperatureExample,
                parentRef.temperatureColor(parentRef.gpuTemperature, settings.gpuWarning, settings.gpuCritical, parentRef.panelColor)],
            [settings.showGpuPower, "Power", parentRef.metric(gpu?.power ?? null, "W"), "999 W"]
        ] },
        { title: "VRAM", icon: "am-memory-symbolic", page: 5, metrics: [
            [settings.showVramPercent, "Used", parentRef.metric(ratioPercent, "%"), "100%"],
            [settings.showVramUsed, "Memory used", parentRef.memory(gpu?.memoryUsedMiB ?? null),
                parentRef.memory(gpu?.memoryTotalMiB ?? null)],
            [settings.showVramTemperature, "Memory temperature", parentRef.temp(parentRef.vramTemperature), temperatureExample,
                parentRef.temperatureColor(parentRef.vramTemperature, settings.vramWarning, settings.vramCritical, parentRef.panelColor)]
        ] },
        { title: "RAM", icon: "am-memory-symbolic", page: 1, metrics: [
            [settings.showRamPercent, "Used", parentRef.ramUsageText(), "100%"],
            [settings.showRamUsed, "Memory used", parentRef.memory(parentRef.ramFraction === null ? null : parentRef.ramUsed),
                parentRef.memory(parentRef.ramFraction === null ? null : parentRef.ramTotal)]
        ] }
    ]
    readonly property var vramFraction: Sensors.fraction(gpu?.memoryUsedMiB ?? null, gpu?.memoryTotalMiB ?? null)
    readonly property var ratioPercent: vramFraction === null ? null : vramFraction * 100
    // Keep the delegate model stable as the display values update.
    readonly property var activeSections: {
        const enabled = [
            settings.showCpuUsage || settings.showCpuTemperature || settings.showCpuPower,
            settings.showGpuUsage || settings.showGpuHotspot || settings.showGpuPower,
            settings.showVramPercent || settings.showVramUsed || settings.showVramTemperature,
            settings.showRamPercent || settings.showRamUsed
        ];
        return [0, 1, 2, 3].filter(index => enabled[index]);
    }

    implicitWidth: sectionsLayout.implicitWidth
    implicitHeight: vertical ? sectionsLayout.implicitHeight
        : Math.ceil((settings.automaticPanelTextSize ? 11 : settings.panelTextSize) * 2.35) + 2
    Layout.minimumWidth: vertical ? 0 : implicitWidth
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    function withCompactUnit(metric) {
        return metric.replace(/ (?=\S+$)/, "\u202f");
    }

    GridLayout {
        id: sectionsLayout

        anchors.fill: parent
        columns: panel.vertical ? 1 : -1
        rows: panel.vertical ? -1 : 1
        flow: panel.vertical ? GridLayout.LeftToRight : GridLayout.TopToBottom
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: panel.activeSections

            delegate: Item {
                id: section

                required property int index
                required property int modelData

                readonly property var component: panel.sections[modelData]
                readonly property var metrics: component.metrics.filter(metric => metric[0])
                readonly property bool firstLineMetric: component.metrics[0][0] && metrics.length > 1
                readonly property var secondLine: firstLineMetric ? metrics.slice(1) : metrics
                readonly property bool last: index === panel.activeSections.length - 1

                Layout.fillWidth: panel.vertical
                Layout.fillHeight: !panel.vertical
                Layout.preferredWidth: button.implicitWidth + (panel.vertical || last ? 0 : 1)
                Layout.preferredHeight: button.implicitHeight + (!panel.vertical || last ? 0 : 1)

                CompactSection {
                    id: button

                    anchors.fill: parent
                    anchors.rightMargin: panel.vertical || section.last ? 0 : 1
                    anchors.bottomMargin: !panel.vertical || section.last ? 0 : 1
                    title: section.component.title
                    summary: section.metrics.map(metric => metric[1] + " " + metric[2]).join("\n")
                    hoverColor: panel.parentRef.themeHoverColor
                    tooltipActive: !panel.parentRef.expanded
                    horizontalPadding: panel.sectionPadding
                    contentSpacing: panel.sectionPadding
                    verticalPadding: 1
                    onClicked: panel.parentRef.openSection(section.component.page)

                    SvgIcon {
                        name: section.component.icon
                        implicitWidth: panel.iconSize
                        implicitHeight: panel.iconSize
                        visible: !panel.vertical || button.width >= panel.iconSize + 44
                    }

                    Column {
                        Layout.fillWidth: panel.vertical
                        Layout.preferredWidth: Math.ceil(Math.max(firstWidth.advanceWidth, secondWidth.advanceWidth,
                            firstLabel.implicitWidth, secondLabel.implicitWidth))
                        spacing: 0

                        TextMetrics {
                            id: firstWidth
                            font: firstLabel.font
                            text: section.component.title + (section.firstLineMetric ? " " + section.metrics[0][3] : "")
                        }

                        TextMetrics {
                            id: secondWidth
                            font: secondLabel.font
                            text: section.secondLine.map(metric => panel.withCompactUnit(metric[3])).join(panel.metricSeparator)
                        }

                        Text {
                            id: firstLabel
                            width: parent.width
                            text: section.component.title + (section.firstLineMetric ? " " + section.metrics[0][2] : "")
                            color: panel.parentRef.panelColor
                            font.bold: true
                            font.pixelSize: panel.textSize
                            fontSizeMode: panel.vertical ? Text.HorizontalFit : Text.FixedSize
                            minimumPixelSize: 5
                            elide: Text.ElideRight
                        }

                        Text {
                            id: secondLabel
                            width: parent.width
                            textFormat: Text.StyledText
                            text: section.secondLine.map(metric => {
                                const text = panel.withCompactUnit(metric[2]);
                                return metric[4] && !Qt.colorEqual(metric[4], panel.parentRef.panelColor)
                                    ? '<font color="' + metric[4] + '">' + text + "</font>" : text;
                            }).join(panel.metricSeparator)
                            color: panel.parentRef.panelColor
                            font.pixelSize: panel.textSize
                            fontSizeMode: panel.vertical ? Text.HorizontalFit : Text.FixedSize
                            minimumPixelSize: 5
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    visible: !section.last
                    x: panel.vertical ? section.width * 0.15 : section.width - 1
                    y: panel.vertical ? section.height - 1 : section.height * 0.2
                    width: panel.vertical ? section.width * 0.7 : 1
                    height: panel.vertical ? 1 : section.height * 0.6
                    color: panel.parentRef.themeTrackColor
                }
            }
        }

        CompactSection {
            visible: panel.activeSections.length === 0
            title: Plasmoid.title
            hoverColor: panel.parentRef.themeHoverColor
            onClicked: panel.parentRef.openSection(0)

            SvgIcon {
                name: "am-system-monitor-symbolic"
                implicitWidth: panel.iconSize
                implicitHeight: panel.iconSize
            }
        }
    }
}
