.pragma library

function shellQuote(value) {
    return "'" + value.replace(/'/g, "'\\''") + "'";
}

function number(text, divisor = 1) {
    const input = String(text ?? "").trim();
    const value = Number(input) / divisor;
    return input !== "" && Number.isFinite(value) ? value : null;
}

function gpuDevice(fields, amd) {
    const nvidia = amd ? [] : fields[0].split(",").map(field => field.trim());
    return amd ? {
        id: fields[0],
        usage: number(fields[1]),
        memoryUsedMiB: number(fields[2], 1048576),
        memoryTotalMiB: number(fields[3], 1048576),
        temperature: number(fields[4], 1000),
        hotspot: number(fields[5], 1000),
        memoryTemperature: number(fields[6], 1000),
        power: number(fields[7], 1000000),
        fan: number(fields[8]),
        fanUnit: "rpm",
        clockMHz: number(fields[9], 1000000)
    } : {
        id: (nvidia[0] || "").toLowerCase().replace(/^0000(?=[0-9a-f]{4}:)/, ""),
        name: nvidia[1],
        usage: number(nvidia[2]),
        memoryUsedMiB: number(nvidia[3]),
        memoryTotalMiB: number(nvidia[4]),
        temperature: number(nvidia[5]),
        hotspot: null,
        memoryTemperature: null,
        power: number(nvidia[6]),
        fan: number(nvidia[7]),
        fanUnit: "%",
        clockMHz: number(nvidia[8])
    };
}

function snapshot(output) {
    const result = { stat: [], mem: [], net: [], disk: [], tctl: [], packages: [], energy: {},
        time: null, gpus: [], temperatures: [] };
    for (const line of output.split("\n")) {
        const separator = line.indexOf("|");
        if (separator < 0)
            continue;
        const tag = line.slice(0, separator);
        const value = line.slice(separator + 1);
        switch (tag) {
        case "stat":
        case "mem":
        case "net":
        case "disk":
            result[tag].push(value);
            break;
        case "cpu-temp": {
            const [priority, reading] = value.split("|");
            const temp = number(reading, 1000);
            if (temp !== null)
                (priority === "0" ? result.tctl : result.packages).push(temp);
            break;
        }
        case "sensor":
            result.temperatures.push(temperatureSensor(value));
            break;
        case "time":
            result.time = number(value);
            break;
        case "energy": {
            const [name, zone, energy, range] = value.split("|");
            result.energy[name] = Object.prototype.hasOwnProperty.call(result.energy, name)
                ? null : { zone, energy: number(energy), range: number(range) };
            break;
        }
        case "amd":
        case "nvidia": {
            const device = gpuDevice(value.split("|"), tag === "amd");
            if (/^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$/.test(device.id))
                result.gpus.push(device);
            break;
        }
        }
    }
    return result;
}

function temperatureSensor(record) {
    const [id, label, gpuId, reading] = record.split("|");
    return { id, label, gpuId, value: number(reading, 1000) };
}

function gpuNames(raw) {
    const names = {};
    for (const line of raw.split("\n")) {
        const match = line.match(/^([0-9a-f:.]+)\s+.*?\[03[0-9a-f]{2}\]:\s+(.*)$/);
        if (match)
            names[match[1]] = match[2].replace(/ \[\w{4}:\w{4}\].*$/, "");
    }
    return names;
}

function catalog(output) {
    const result = { gpus: [], temperatures: [], automaticGpu: "" };
    const pciNames = [];
    for (const line of output.split("\n")) {
        const [tag, id, fingerprint, driver] = line.split("|");
        if (tag === "gpu" && id)
            result.gpus.push({ id, fingerprint, driver });
        else if (tag === "sensor")
            result.temperatures.push(temperatureSensor(line.slice(7)));
        else if (tag === "auto-gpu")
            result.automaticGpu = id;
        else if (tag === "pci")
            pciNames.push(line.slice(4));
    }

    const names = gpuNames(pciNames.join("\n"));
    for (const gpu of result.gpus) {
        gpu.label = (names[gpu.id] || gpu.driver) + " · " + gpu.id;
        if (gpu.driver === "nvidia") {
            result.temperatures.push({ id: "nvidia-edge/" + gpu.id,
                label: "NVIDIA · GPU temperature · " + gpu.id, gpuId: gpu.id });
        }
    }
    result.temperatures = result.temperatures.filter(sensor =>
        result.temperatures.filter(other => other.id === sensor.id).length === 1)
        .sort((left, right) => left.label.localeCompare(right.label));
    return result;
}

function findGpu(catalog, value) {
    const selector = value.trim().toLowerCase() || catalog.automaticGpu;
    const matches = catalog.gpus.filter(gpu => gpu.id === selector || gpu.fingerprint === selector);
    return matches.length === 1 ? matches[0] : null;
}

function gpuOptions(catalog) {
    return catalog.gpus.map(gpu => ({
        label: gpu.label,
        value: /^(?:[0-9a-f]{4}:){3}[0-9a-f]{4}$/.test(gpu.fingerprint)
            && findGpu(catalog, gpu.fingerprint) ? gpu.fingerprint : gpu.id
    }));
}

function temperatureOptions(catalog, gpuId) {
    return catalog.temperatures.filter(sensor => !sensor.gpuId || sensor.gpuId === gpuId)
        .map(sensor => ({ label: sensor.label, value: sensor.id }));
}

function cpuTemperature(sample) {
    const readings = sample.tctl.length ? sample.tctl : sample.packages;
    return readings.length ? Math.max(...readings) : null;
}

function manualTemperature(temperatures, id, gpu = null) {
    if (gpu && id === "nvidia-edge/" + gpu.id && gpu.fanUnit === "%")
        return gpu.temperature;
    const matches = temperatures.filter(sensor => sensor.id === id);
    return matches.length === 1 && (!matches[0].gpuId || matches[0].gpuId === gpu?.id)
        ? matches[0].value : null;
}

function warningLevel(value, warning, critical) {
    if (typeof value !== "number" || !Number.isFinite(value))
        return 0;
    return value >= critical ? 2 : value >= warning ? 1 : 0;
}

function packagePower(previous, current) {
    if (!previous || previous.time === null || current.time === null)
        return null;
    const elapsed = current.time - previous.time;
    const packages = Object.keys(current.energy);
    if (elapsed <= 0 || !packages.length || packages.length !== Object.keys(previous.energy).length)
        return null;

    let microjoules = 0;
    for (const name of packages) {
        const before = previous.energy[name];
        const after = current.energy[name];
        if (!before || !after || before.zone !== after.zone || before.range !== after.range ||
                before.energy === null || after.energy === null)
            return null;

        let difference = after.energy - before.energy;
        if (difference < 0) {
            if (!(after.range > 0))
                return null;
            difference += after.range;
        }
        if (difference < 0)
            return null;
        microjoules += difference;
    }
    return microjoules / elapsed / 1000000;
}

function fraction(used, total) {
    return used !== null && total > 0 ? used / total : null;
}

function withSample(history, value, limit) {
    return history.concat([value]).slice(-limit);
}
