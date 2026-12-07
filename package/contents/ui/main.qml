import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import "../code/Sensors.js" as Sensors

PlasmoidItem {
    id: root

    //  Exposed data
    property real cpuTotal: 0
    property bool cpuUsageAvailable: false
    property var cpuPackageTemperature: null
    property string cpuPackageTemperatureLabel: "Package temperature"
    readonly property var cpuTemperature: settings.cpuTemperatureSensor
        ? Sensors.manualTemperature(_manualTemperatures, settings.cpuTemperatureSensor) : cpuPackageTemperature
    property var cpuPower: null
    property var ramFraction: null
    property var selectedGpu: null
    property var fans: []
    readonly property var settings: Plasmoid.configuration
    readonly property int pollInterval: Math.max(500, Math.min(10000, settings.updateInterval))
    readonly property int sampleLimit: 60
    readonly property color panelColor: settings.customPanelColor ? settings.panelColor : Kirigami.Theme.textColor
    readonly property color graphColor: settings.graphColor
    readonly property color graphSecondaryColor: settings.graphSecondaryColor
    readonly property string gpuSelector: {
        const value = settings.gpuSelector.trim().toLowerCase();
        const address = /^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$/;
        const hardwareId = /^(?:[0-9a-f]{4}:){3}[0-9a-f]{4}$/;
        return !value ? "auto" : address.test(value) || hardwareId.test(value) ? value : "invalid";
    }
    readonly property var gpuTemperature: settings.gpuTemperatureSensor
        ? Sensors.manualTemperature(_manualTemperatures, settings.gpuTemperatureSensor, selectedGpu)
        : selectedGpu?.hotspot ?? null
    readonly property var vramTemperature: settings.vramTemperatureSensor
        ? Sensors.manualTemperature(_manualTemperatures, settings.vramTemperatureSensor, selectedGpu)
        : selectedGpu?.memoryTemperature ?? null
    readonly property string _sensorScript: "/bin/bash " + Sensors.shellQuote(decodeURIComponent(
        String(Qt.resolvedUrl("../code/read-sensors.sh")).replace(/^file:\/\//, "")))
    readonly property string sampleCommand: [
        _sensorScript, gpuSelector, Sensors.shellQuote(settings.cpuTemperatureSensor),
        Sensors.shellQuote(settings.gpuTemperatureSensor), Sensors.shellQuote(settings.vramTemperatureSensor)
    ].join(" ")
    property string _pendingSample: ""
    property bool _ready: false
    property var _manualTemperatures: []
    property var _powerPrevious: null
    property var _gpuNames: ({})
    property real cpuUser: 0
    property real cpuSystem: 0
    property string cpuModel: ""
    property real cpuClockMHz: 0
    property var cpuCoreClocks: ({})
    property var cpuCores: []
    property var cpuHistory: []
    property var topProcesses: []
    property real ramTotal: 0
    property real ramUsed: 0
    property real ramFree: 0
    property real ramCached: 0
    property real swapTotal: 0
    property real swapUsed: 0
    property var ramHistory: []
    property var ramTopProcesses: []
    property string netUploadSpeed: "0 B/s"
    property string netDownloadSpeed: "0 B/s"
    property real netUploadRaw: 0
    property real netDownloadRaw: 0
    property var netHistory: []
    property var storageDevices: []
    property string storageReadSpeed: "0 B/s"
    property string storageWriteSpeed: "0 B/s"
    property real storageReadRaw: 0
    property real storageWriteRaw: 0
    property var storageHistory: []
    property var storageBlockDevices: []
    property var temperatures: []
    property string systemUptime: ""
    property var gpuUsage: selectedGpu ? selectedGpu.usage : null
    property var gpuProcesses: []
    property int selectedSection: -1
    //  Internal state
    property var _cpuPrev: ({})
    property var _netPrev: ({
            "rx": 0,
            "tx": 0,
            "time": 0
        })
    property var _diskPrev: ({
            "read": 0,
            "write": 0,
            "time": 0
        })
    property var _gpuHistory: []
    readonly property string _topProcessesCommand: "ps -eo pcpu=,comm= --sort=-pcpu 2>/dev/null | awk '$2 !~ /^(ps|awk|sh|bash|dash|zsh)$/ { print; count++; if (count == 5) exit }'"
    readonly property string _ramTopProcessesCommand: "ps -eo rss=,pmem=,comm= --sort=-rss 2>/dev/null | awk '$3 !~ /^(ps|awk|sh|bash|dash|zsh)$/ { print; count++; if (count == 5) exit }'"
    readonly property string _gpuProcessesCommand: selectedGpu
        ? _sensorScript + " --gpu-processes " + selectedGpu.id : ""
    //  Helpers
    readonly property color themeHoverColor: root.withAlpha(Kirigami.Theme.textColor, 0.06)
    readonly property color themeTrackColor: root.withAlpha(Kirigami.Theme.textColor, 0.12)
    readonly property color themeFaintTrackColor: root.withAlpha(Kirigami.Theme.textColor, 0.05)
    readonly property color themeBorderColor: root.withAlpha(Kirigami.Theme.textColor, 0.35)
    readonly property color themeGraphBackgroundColor: root.withAlpha(Kirigami.Theme.textColor, 0.08)
    readonly property color themeGraphGridColor: root.withAlpha(Kirigami.Theme.textColor, 0.12)
    readonly property color themeGraphLabelColor: root.withAlpha(Kirigami.Theme.textColor, 0.55)
    readonly property color themePlaceholderTextColor: root.withAlpha(Kirigami.Theme.textColor, 0.35)
    readonly property color themeBarLabelColor: Kirigami.Theme.highlightedTextColor

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha);
    }

    function openSection(sectionIndex) {
        if (root.expanded && root.selectedSection === sectionIndex) {
            root.expanded = false;
            return;
        }
        root.selectedSection = sectionIndex;
        root.expanded = true;
    }

    function metric(value, unit, decimals = 0) {
        return typeof value === "number" && Number.isFinite(value)
            ? value.toFixed(decimals) + (unit === "%" ? "%" : " " + unit) : "N/A";
    }

    function temp(value) {
        const fahrenheit = settings.fahrenheit;
        return metric(value === null ? null : fahrenheit ? value * 9 / 5 + 32 : value,
            fahrenheit ? "°F" : "°C");
    }

    function temperatureColor(value, warning, critical, normal) {
        switch (settings.temperatureWarnings ? Sensors.warningLevel(value, warning, critical) : 0) {
        case 2: return settings.criticalColor;
        case 1: return settings.warningColor;
        default: return normal;
        }
    }

    function memory(mib, decimals = 1) {
        return metric(mib === null ? null : mib / (settings.binaryMemory ? 1024 : 1e9 / 1048576),
            settings.binaryMemory ? "GiB" : "GB", decimals);
    }

    function ramUsageText() {
        return metric(ramFraction === null ? null : ramFraction * 100, "%");
    }

    function historySpan(samples) {
        const seconds = Math.round(Math.max(0, samples - 1) * pollInterval / 1000);
        return seconds < 60 ? seconds + " s ago" : Math.floor(seconds / 60) + " min " + seconds % 60 + " s ago";
    }

    function openSystemResourceMonitor() {
        exe.connectSource("kstart plasma-systemmonitor");
    }

    function openConfigurationWindow() {
        let configureAction = Plasmoid.internalAction("configure");
        if (configureAction)
            configureAction.trigger();
        else
            Plasmoid.requestConfiguration();
    }

    function formatRate(bytes) {
        if (bytes < 1024)
            return bytes.toFixed(0) + " B/s";

        if (bytes < 1.04858e+06)
            return (bytes / 1024).toFixed(1) + " KB/s";

        return (bytes / 1.04858e+06).toFixed(1) + " MB/s";
    }

    function formatMemoryKib(kib) {
        if (kib < 1024)
            return kib.toFixed(0) + " KB";

        if (kib < 1.04858e+06)
            return (kib / 1024).toFixed(kib < 10240 ? 1 : 0) + " MB";

        return (kib / 1.04858e+06).toFixed(1) + " GB";
    }

    function formatPercent(percent) {
        return percent < 1 ? percent.toFixed(1) + "%" : percent.toFixed(0) + "%";
    }

    function formatCpuClock(mhz) {
        if (mhz <= 0)
            return "";

        if (mhz < 1000)
            return mhz.toFixed(0) + " MHz";

        return (mhz / 1000).toFixed(2) + " GHz";
    }

    function cpuClockText() {
        return root.formatCpuClock(root.cpuClockMHz) || "unavailable";
    }

    function cpuCoreClockText(coreName) {
        return root.formatCpuClock(root.cpuCoreClocks[coreName] || 0);
    }

    function gpuUsageText() {
        return metric(gpuUsage, "%");
    }

    function gpuDeviceClockText(device) {
        return formatCpuClock(device.clockMHz || 0) || "N/A";
    }

    function gpuDeviceMemoryText(device) {
        return device.memoryTotalMiB > 0
            ? memory(device.memoryUsedMiB) + " / " + memory(device.memoryTotalMiB) : "N/A";
    }

    function formatStorageBytes(bytes) {
        if (bytes < 1024)
            return bytes.toFixed(0) + " B";

        if (bytes < 1.04858e+06)
            return (bytes / 1024).toFixed(1) + " KB";

        if (bytes < 1.07374e+09)
            return (bytes / 1.04858e+06).toFixed(1) + " MB";

        if (bytes < 1.09951e+12)
            return (bytes / 1.07374e+09).toFixed(1) + " GB";

        return (bytes / 1.09951e+12).toFixed(1) + " TB";
    }

    //  Parsers
    function parseCpuStat(raw) {
        let lines = raw.trim().split("\n");
        let cores = [];
        root.cpuUsageAvailable = false;
        for (let i = 0; i < lines.length; i++) {
            let line = lines[i];
            if (!line.startsWith("cpu"))
                break;

            let parts = line.split(/\s+/);
            if (parts.length < 8)
                continue;
            let name = parts[0];
            let user = parseInt(parts[1]) || 0;
            let nice = parseInt(parts[2]) || 0;
            let sys = parseInt(parts[3]) || 0;
            let idle = parseInt(parts[4]) || 0;
            let iowt = parseInt(parts[5]) || 0;
            let irq = parseInt(parts[6]) || 0;
            let sirq = parseInt(parts[7]) || 0;
            let total = user + nice + sys + idle + iowt + irq + sirq;
            let active = user + nice + sys + irq + sirq;
            let prev = root._cpuPrev[name];
            if (prev) {
                let dt = total - prev.total;
                if (dt > 0) {
                    let pct = (active - prev.active) / dt * 100;
                    let pctUser = (user + nice - prev.user - prev.nice) / dt * 100;
                    let pctSys = (sys - prev.sys) / dt * 100;
                    if (name === "cpu") {
                        root.cpuTotal = Math.max(0, Math.min(100, pct));
                        root.cpuUser = Math.max(0, Math.min(100, pctUser));
                        root.cpuSystem = Math.max(0, Math.min(100, pctSys));
                        root.cpuUsageAvailable = true;
                        root.cpuHistory = Sensors.withSample(root.cpuHistory, root.cpuTotal / 100, root.sampleLimit);
                    } else {
                        cores.push({
                            "name": name,
                            "usage": Math.max(0, Math.min(100, pct)),
                            "user": Math.max(0, Math.min(100, pctUser)),
                            "system": Math.max(0, Math.min(100, pctSys))
                        });
                    }
                }
            } else if (name !== "cpu") {
                cores.push({
                    "name": name,
                    "usage": 0,
                    "user": 0,
                    "system": 0
                });
            }
            let updated = Object.assign({}, root._cpuPrev);
            updated[name] = {
                "total": total,
                "active": active,
                "user": user,
                "nice": nice,
                "sys": sys
            };
            root._cpuPrev = updated;
        }
        root.cpuCores = cores;
        if (lines[0] === "")
            root._cpuPrev = ({});
    }

    function parseMemInfo(raw) {
        let info = {};
        raw.split("\n").forEach(function (line) {
            let m = line.match(/^(\S+):\s+(\d+)/);
            if (m)
                info[m[1]] = parseInt(m[2]);
        });
        root.ramTotal = (info["MemTotal"] || 0) / 1024;
        let buf = (info["Buffers"] || 0) / 1024;
        let cache = (info["Cached"] || 0) / 1024;
        let srec = (info["SReclaimable"] || 0) / 1024;
        let shmem = (info["Shmem"] || 0) / 1024;
        root.ramCached = cache + srec - shmem;
        const available = info["MemAvailable"];
        root.ramFree = Number.isFinite(available) ? available / 1024 : 0;
        root.ramUsed = Number.isFinite(available) ? Math.max(0, root.ramTotal - root.ramFree) : 0;
        root.ramFraction = Number.isFinite(available) ? Sensors.fraction(root.ramUsed, root.ramTotal) : null;
        root.swapTotal = (info["SwapTotal"] || 0) / 1024;
        root.swapUsed = root.swapTotal - (info["SwapFree"] || 0) / 1024;
        if (root.ramFraction !== null)
            root.ramHistory = Sensors.withSample(root.ramHistory, root.ramFraction, root.sampleLimit);
    }

    function parseNetDev(raw) {
        let now = Date.now();
        let totalRx = 0, totalTx = 0;
        raw.split("\n").forEach(function (line) {
            // /proc/net/dev: iface: rx_bytes ... tx_bytes
            // Column layout: iface, rx_bytes(1), rx_pkts(2)...rx_8(8), tx_bytes(9)
            let m = line.match(/^\s*([^:]+):\s*(\d+)(?:\s+\d+){7}\s+(\d+)/);
            if (m) {
                let iface = m[1].trim();
                if (iface !== "lo") {
                    totalRx += parseInt(m[2]) || 0;
                    totalTx += parseInt(m[3]) || 0;
                }
            }
        });
        let dt = root._netPrev.time > 0 ? (now - root._netPrev.time) / 1000 : 1;
        let rxRate = root._netPrev.time > 0 ? Math.max(0, (totalRx - root._netPrev.rx) / dt) : 0;
        let txRate = root._netPrev.time > 0 ? Math.max(0, (totalTx - root._netPrev.tx) / dt) : 0;
        root._netPrev = {
            "rx": totalRx,
            "tx": totalTx,
            "time": now
        };
        root.netDownloadRaw = rxRate;
        root.netUploadRaw = txRate;
        root.netDownloadSpeed = root.formatRate(rxRate);
        root.netUploadSpeed = root.formatRate(txRate);
        let maxRate = Math.max(rxRate, txRate, 1024);
        let hist = root.netHistory.slice();
        hist.push({
            "rx": rxRate / maxRate,
            "tx": txRate / maxRate
        });
        if (hist.length > 60)
            hist.shift();

        root.netHistory = hist;
    }

    function parseDf(raw) {
        let devs = [];
        let lines = raw.trim().split("\n");
        for (let i = 0; i < lines.length; i++) {
            let parts = lines[i].trim().split(/\s+/);
            if (parts.length >= 6 && parts[0].startsWith("/dev/")) {
                let mnt = parts[5];
                if (mnt === "/" || mnt.startsWith("/home") || mnt.startsWith("/mnt") || mnt.startsWith("/media") || mnt.startsWith("/run/media"))
                    devs.push({
                        "device": parts[0],
                        "size": parts[1],
                        "used": parts[2],
                        "avail": parts[3],
                        "percent": parseInt(parts[4]) || 0,
                        "mount": mnt
                    });
            }
        }
        root.storageDevices = devs;
    }

    function parseBlockDevices(raw) {
        function usageForNode(node) {
            let path = "/dev/" + node.name;
            for (let i = 0; i < root.storageDevices.length; i++) {
                if (root.storageDevices[i].device === path)
                    return root.storageDevices[i];
            }
            let children = node.children || [];
            for (let j = 0; j < children.length; j++) {
                let childUsage = usageForNode(children[j]);
                if (childUsage)
                    return childUsage;
            }
            return null;
        }

        let devs = [];
        try {
            let parsed = JSON.parse(raw);
            let blockDevices = parsed.blockdevices || [];
            blockDevices.forEach(function (device) {
                if (device.type !== "disk" || device.name.indexOf("zram") === 0)
                    return;

                let model = (device.model || "").trim();
                let transport = (device.tran || "").trim();
                let removable = device.rm === true;
                let usage = usageForNode(device);
                devs.push({
                    "name": model || device.name,
                    "path": "/dev/" + device.name,
                    "size": root.formatStorageBytes(parseFloat(device.size) || 0),
                    "detail": (transport ? transport.toUpperCase() : "Disk") + (removable ? " • Removable" : ""),
                    "hasUsage": usage !== null,
                    "used": usage ? usage.used : "",
                    "usageSize": usage ? usage.size : root.formatStorageBytes(parseFloat(device.size) || 0),
                    "percent": usage ? usage.percent : 0
                });
            });
        } catch (e) {
            devs = [];
        }
        root.storageBlockDevices = devs;
    }

    function isWholeDiskDevice(name) {
        return name.match(/^(sd[a-z]+|vd[a-z]+|xvd[a-z]+|hd[a-z]+|nvme\d+n\d+|mmcblk\d+|md\d+)$/) !== null;
    }

    function parseDiskStats(raw) {
        let now = Date.now();
        let readBytes = 0;
        let writeBytes = 0;
        raw.split("\n").forEach(function (line) {
            let parts = line.trim().split(/\s+/);
            if (parts.length < 10)
                return;

            let name = parts[2];
            if (!root.isWholeDiskDevice(name))
                return;

            readBytes += (parseInt(parts[5]) || 0) * 512;
            writeBytes += (parseInt(parts[9]) || 0) * 512;
        });
        let dt = root._diskPrev.time > 0 ? (now - root._diskPrev.time) / 1000 : 1;
        let readRate = root._diskPrev.time > 0 ? Math.max(0, (readBytes - root._diskPrev.read) / dt) : 0;
        let writeRate = root._diskPrev.time > 0 ? Math.max(0, (writeBytes - root._diskPrev.write) / dt) : 0;
        root._diskPrev = {
            "read": readBytes,
            "write": writeBytes,
            "time": now
        };
        root.storageReadRaw = readRate;
        root.storageWriteRaw = writeRate;
        root.storageReadSpeed = root.formatRate(readRate);
        root.storageWriteSpeed = root.formatRate(writeRate);
        let hist = root.storageHistory.slice();
        hist.push({
            "read": readRate,
            "write": writeRate
        });
        if (hist.length > 60)
            hist.shift();

        root.storageHistory = hist;
    }

    function parseSensors(raw) {
        const temps = [];
        const fans = [];
        let chip = "";
        const gpu = selectedGpu;
        let pciChip = "";
        if (gpu) {
            const [, bus, slot, func] = gpu.id.split(/[:.]/);
            const devfn = (parseInt(slot, 16) * 8 + Number(func)).toString(16).padStart(2, "0");
            pciChip = "amdgpu-pci-" + bus + devfn;
        }
        let label = "";
        for (const line of raw.split("\n")) {
            if (!line.trim())
                continue;
            if (/^\S/.test(line)) {
                if (line.endsWith(":"))
                    label = line.slice(0, -1);
                else {
                    chip = line;
                    label = "";
                }
                continue;
            }
            if (chip.startsWith("amdgpu-pci-") && chip !== pciChip)
                continue;
            const match = line.match(/^\s+(temp|fan)\d+_input:\s+([+-]?[\d.]+)\s*$/);
            if (!match || !label)
                continue;
            const list = match[1] === "temp" ? temps : fans;
            list.push({ label: chip + "/" + label, value: Number(match[2]) });
        }
        temperatures = temps;
        root.fans = fans;
    }

    function acceptSample(output) {
        const sample = Sensors.snapshot(output);
        parseCpuStat(sample.stat.join("\n"));
        parseMemInfo(sample.mem.join("\n"));
        if (sample.net.length)
            parseNetDev(sample.net.join("\n"));
        if (sample.disk.length)
            parseDiskStats(sample.disk.join("\n"));

        cpuPackageTemperature = Sensors.cpuTemperature(sample);
        cpuPackageTemperatureLabel = sample.tctl.length ? "Tctl" : "Package temperature";
        _manualTemperatures = sample.temperatures;
        cpuPower = Sensors.packagePower(_powerPrevious, sample);
        _powerPrevious = { time: sample.time, energy: sample.energy };

        const gpu = sample.gpus.length === 1 ? sample.gpus[0] : null;
        if (!gpu || !selectedGpu || selectedGpu.id !== gpu.id) {
            _gpuHistory = [];
            gpuProcesses = [];
        }
        if (gpu) {
            gpu.name = (gpu.name || _gpuNames[gpu.id] || "GPU") + " · " + gpu.id;
            if (gpu.usage !== null)
                _gpuHistory = Sensors.withSample(_gpuHistory, gpu.usage / 100, sampleLimit);
            gpu.history = _gpuHistory;
        }
        selectedGpu = gpu;
    }

    function parseGpuProcesses(output) {
        const processes = [];
        for (const line of output.split("\n")) {
            const [memory, pid, ...name] = line.split("|");
            if (Number(pid) > 0)
                processes.push({ pid: Number(pid), name: name.join("|"), memoryMiB: Number(memory) });
        }
        gpuProcesses = processes;
    }

    function parseCpuInfo(raw) {
        let model = "";
        let currentCore = "";
        let clocks = {};
        let clockTotal = 0;
        let clockCount = 0;
        raw.split("\n").forEach(function (line) {
            let processorMatch = line.match(/^processor\s*:\s*(\d+)/);
            if (processorMatch) {
                currentCore = "cpu" + processorMatch[1];
                return;
            }
            let modelMatch = line.match(/^model name\s*:\s*(.+)$/);
            if (modelMatch && !model) {
                model = modelMatch[1].trim();
                return;
            }
            let clockMatch = line.match(/^cpu MHz\s*:\s*([\d.]+)/);
            if (clockMatch) {
                let clock = parseFloat(clockMatch[1]) || 0;
                if (clock > 0) {
                    let coreName = currentCore || ("cpu" + clockCount);
                    clocks[coreName] = clock;
                    clockTotal += clock;
                    clockCount++;
                }
            }
        });
        if (model)
            root.cpuModel = model;

        if (clockCount > 0) {
            root.cpuClockMHz = clockTotal / clockCount;
            root.cpuCoreClocks = clocks;
        }
    }

    function parseProcs(raw) {
        let procs = [];
        raw.trim().split("\n").forEach(function (line) {
            let parts = line.trim().split(/\s+/);
            if (parts.length >= 2)
                procs.push({
                    "cpu": parseFloat(parts[0]) || 0,
                    "name": parts.slice(1).join(" ")
                });
        });
        root.topProcesses = procs;
    }

    function parseRamProcs(raw) {
        let procs = [];
        raw.trim().split("\n").forEach(function (line) {
            let parts = line.trim().split(/\s+/);
            if (parts.length >= 3) {
                let rssKib = parseFloat(parts[0]) || 0;
                procs.push({
                    "memory": parseFloat(parts[1]) || 0,
                    "memoryValue": root.formatMemoryKib(rssKib),
                    "name": parts.slice(2).join(" ")
                });
            }
        });
        root.ramTopProcesses = procs;
    }

    preferredRepresentation: compactRepresentation
    toolTipMainText: ""
    toolTipSubText: ""
    function collect() {
        if (!_pendingSample) {
            _pendingSample = sampleCommand;
            exe.connectSource(_pendingSample);
        }
    }

    readonly property string _pciNamesCommand: "lspci -Dnn"
    readonly property string _sensorDetailsCommand: "LC_ALL=C sensors -u -A 2>/dev/null"
    readonly property string _mountsCommand: "df -h --output=source,size,used,avail,pcent,target 2>/dev/null"
    readonly property string _blocksCommand: "lsblk -J -b -o NAME,SIZE,TYPE,MODEL,TRAN,RM 2>/dev/null"

    function collectDetails() {
        if (!expanded)
            return;
        switch (selectedSection) {
        case 0:
            exe.connectSource("cat /proc/cpuinfo");
            exe.connectSource(_topProcessesCommand);
            break;
        case 1:
            exe.connectSource(_ramTopProcessesCommand);
            break;
        case 3:
            exe.connectSource(_mountsCommand);
            exe.connectSource(_blocksCommand);
            break;
        case 4:
            exe.connectSource(_sensorDetailsCommand);
            break;
        }
        exe.connectSource("uptime -p");
    }

    Component.onCompleted: {
        _ready = true;
        exe.connectSource(_pciNamesCommand);
        collect();
    }
    onSampleCommandChanged: {
        if (_ready)
            collect();
    }
    onExpandedChanged: collectDetails()
    onSelectedSectionChanged: collectDetails()
    onPollIntervalChanged: {
        cpuHistory = [];
        ramHistory = [];
        netHistory = [];
        storageHistory = [];
        _gpuHistory = [];
    }
    onGpuSelectorChanged: {
        selectedGpu = null;
        gpuProcesses = [];
        _gpuHistory = [];
    }

    P5Support.DataSource {
        id: exe

        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            exe.disconnectSource(source);
            const output = data["stdout"] || "";
            if (source === root._pendingSample) {
                root._pendingSample = "";
                if (source === root.sampleCommand)
                    root.acceptSample(output);
                else
                    root.collect();
            } else if (source === root._pciNamesCommand)
                root._gpuNames = Sensors.gpuNames(output);
            else if (source === root._gpuProcessesCommand)
                root.parseGpuProcesses(output);
            else if (source === root._sensorDetailsCommand)
                root.parseSensors(output);
            else if (source === root._mountsCommand)
                root.parseDf(output);
            else if (source === root._blocksCommand)
                root.parseBlockDevices(output);
            else if (source === "uptime -p")
                root.systemUptime = output.trim().replace(/^up\s+/, "");
            else if (source === "cat /proc/cpuinfo")
                root.parseCpuInfo(output);
            else if (source === root._topProcessesCommand)
                root.parseProcs(output);
            else if (source === root._ramTopProcessesCommand)
                root.parseRamProcs(output);
        }
    }

    Timer {
        interval: root.pollInterval
        running: true
        repeat: true
        onTriggered: {
            root.collect();
            root.collectDetails();
        }
    }

    Timer {
        interval: Math.max(6000, root.pollInterval)
        running: root.expanded && root.selectedSection === 5 && root.selectedGpu !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: exe.connectSource(root._gpuProcessesCommand)
    }

    // Representations
    compactRepresentation: CompactView {
        parentRef: root
    }

    fullRepresentation: FullView {
        parentRef: root
    }
}
