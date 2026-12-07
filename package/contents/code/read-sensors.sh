#!/usr/bin/env bash
# One read-only snapshot. Empty fields mean that a reading is unavailable.
export LC_ALL=C
shopt -s nullglob
read_gpu_processes() {
    # Read proc records by name so an inaccessible or disappearing fd never aborts the scan.
    find /proc/[0-9]*/fdinfo -maxdepth 1 -type f -readable -print 2>/dev/null |
        awk -v gpu="$1" '
            {
                path = $0
                pci = client = ""
                allocated = total = 0
                while ((getline line < path) > 0) {
                    split(line, fields, /[[:space:]]+/)
                    if (fields[1] == "drm-pdev:") pci = fields[2]
                    if (fields[1] == "drm-client-id:") client = fields[2]
                    if (fields[1] == "drm-memory-vram:") allocated = fields[2]
                    if (fields[1] == "drm-total-vram:") total = fields[2]
                }
                close(path)
                if (pci != gpu || client == "" || (total <= 0 && allocated <= 0)) next
                split(path, parts, "/")
                pid = parts[3]
                key = pid ":" client
                if (key in seen) next
                seen[key] = 1
                memory[pid] += total > 0 ? total : allocated
            }
            END {
                for (pid in memory) {
                    path = "/proc/" pid "/comm"
                    if ((getline name < path) > 0)
                        printf "%.1f|%s|%s\n", memory[pid]/1024, pid, name
                    close(path)
                }
            }
        ' | sort -t'|' -k1,1nr | head -5
}

if [[ $1 == --gpu-processes ]]; then
    [[ $2 =~ ^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$ ]] || exit 2
    read_gpu_processes "$2"
    exit
fi

gpu_selector=${1:-1002:7550:1458:2424}

read_value() {
    REPLY=
    [[ -r $1 ]] && { IFS= read -r REPLY < "$1"; } 2>/dev/null
}

emit_proc() {
    local tag=$1 line
    [[ -r $2 ]] || return
    while IFS= read -r line; do
        printf '%s|%s\n' "$tag" "$line"
        [[ $tag == stat && $line == intr* ]] && break
    done < "$2"
}

emit_proc stat /proc/stat
emit_proc mem /proc/meminfo
emit_proc net /proc/net/dev
emit_proc disk /proc/diskstats

read_value /proc/uptime
printf 'time|%s\n' "${REPLY%% *}"

for zone in /sys/class/powercap/*-rapl:*; do
    read_value "$zone/name"
    [[ $REPLY =~ ^package-[0-9]+$ ]] || continue
    package=$REPLY
    read_value "$zone/energy_uj"
    energy=$REPLY
    read_value "$zone/max_energy_range_uj"
    printf 'energy|%s|%s|%s|%s\n' "$package" "${zone##*/}" "$energy" "$REPLY"
done

for hwmon in /sys/class/hwmon/hwmon*; do
    read_value "$hwmon/name"
    [[ $REPLY == k10temp ]] || continue
    for label in "$hwmon"/temp*_label; do
        read_value "$label"
        [[ $REPLY == Tctl ]] || continue
        read_value "${label%_label}_input"
        printf 'tctl|%s\n' "$REPLY"
    done
done

# The selector is a PCI address or vendor:device:subsystem-vendor:subsystem-device.
matches_gpu() {
    local device=$1 field fingerprint=
    [[ ${device##*/} == "$gpu_selector" ]] && return 0
    for field in vendor device subsystem_vendor subsystem_device; do
        read_value "$device/$field"
        fingerprint+=${REPLY#0x}:
    done
    [[ ${fingerprint%:} == "$gpu_selector" ]]
}

# Enumerating the driver's PCI links avoids unstable DRM card numbers.
for device in /sys/bus/pci/drivers/amdgpu/????:??:??.?; do
    read_value "$device/class"
    [[ $REPLY == 0x03* ]] && matches_gpu "$device" || continue
    read_value "$device/gpu_busy_percent"; busy=$REPLY
    read_value "$device/mem_info_vram_used"; used=$REPLY
    read_value "$device/mem_info_vram_total"; total=$REPLY
    edge= junction= memory= power= fan= clock=
    for hwmon in "$device"/hwmon/hwmon*; do
        read_value "$hwmon/name"
        [[ $REPLY == amdgpu ]] || continue
        for label in "$hwmon"/temp*_label; do
            read_value "$label"
            case $REPLY in
                edge) read_value "${label%_label}_input"; edge=$REPLY ;;
                junction) read_value "${label%_label}_input"; junction=$REPLY ;;
                mem) read_value "${label%_label}_input"; memory=$REPLY ;;
            esac
        done
        read_value "$hwmon/power1_average"
        [[ -n $REPLY ]] || read_value "$hwmon/power1_input"
        power=$REPLY
        read_value "$hwmon/fan1_input"; fan=$REPLY
        read_value "$hwmon/freq1_input"; clock=$REPLY
    done
    printf 'amd|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
        "${device##*/}" "$busy" "$used" "$total" "$edge" "$junction" "$memory" "$power" "$fan" "$clock"
done

for device in /sys/bus/pci/drivers/nvidia/????:??:??.?; do
    matches_gpu "$device" && command -v nvidia-smi >/dev/null || continue
    while IFS= read -r line; do
        printf 'nvidia|%s\n' "$line"
    done < <(nvidia-smi -i "${device##*/}" --query-gpu=pci.bus_id,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,fan.speed,clocks.current.graphics \
        --format=csv,noheader,nounits 2>/dev/null)
done
