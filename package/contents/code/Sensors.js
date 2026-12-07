.pragma library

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
    const result = { stat: [], mem: [], net: [], disk: [], tctl: [], energy: {}, time: null, gpus: [] };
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
        case "tctl": {
            const temp = number(value, 1000);
            if (temp !== null)
                result.tctl.push(temp);
            break;
        }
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
