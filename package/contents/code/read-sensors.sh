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

read_value() {
    REPLY=
    [[ -r $1 ]] && { IFS= read -r REPLY < "$1"; } 2>/dev/null
}

list_gpus() {
    local driver device field fingerprint total boot discrete
    for driver in amdgpu nvidia; do
        for device in /sys/bus/pci/drivers/"$driver"/????:??:??.?; do
            read_value "$device/class"
            [[ $REPLY == 0x03* ]] || continue
            fingerprint=
            for field in vendor device subsystem_vendor subsystem_device; do
                read_value "$device/$field"
                fingerprint+=${REPLY#0x}:
            done
            read_value "$device/mem_info_vram_total"; total=${REPLY:-0}
            read_value "$device/boot_vga"; boot=${REPLY:-0}
            read_value "$device/mem_info_vram_vendor"
            discrete=0
            if [[ $driver == nvidia || ( -n $REPLY && $REPLY != unknown ) ]]; then
                discrete=1
            fi
            printf 'gpu|%s|%s|%s|%s|%s|%s\n' "${device##*/}" "${fingerprint%:}" "$driver" "$total" "$boot" "$discrete"
        done
    done
}

select_gpu() {
    local selector=$1 tag pci fingerprint driver total boot discrete
    local best_pci= best_discrete=-1 best_total=-1 best_boot=-1 tied=0
    while IFS='|' read -r tag pci fingerprint driver total boot discrete; do
        [[ -n $pci ]] || continue
        if [[ $selector != auto ]]; then
            [[ $selector == "$pci" || $selector == "$fingerprint" ]] || continue
            [[ -z $best_pci ]] || return
            best_pci=$pci
        elif (( discrete > best_discrete ||
                 (discrete == best_discrete && total > best_total) ||
                 (discrete == best_discrete && total == best_total && boot > best_boot) )); then
            best_pci=$pci best_discrete=$discrete best_total=$total best_boot=$boot tied=0
        elif (( discrete == best_discrete && total == best_total && boot == best_boot )); then
            tied=1
        fi
    done
    (( ! tied )) && printf '%s' "$best_pci"
}

temperature_sensors() {
    local hwmon chip path device pci input channel label id name value
    local -a inputs
    for hwmon in /sys/class/hwmon/hwmon*; do
        inputs=("$hwmon"/temp*_input)
        (( ${#inputs[@]} )) || continue
        read_value "$hwmon/name"; chip=$REPLY
        path=$(readlink -f -- "$hwmon") || continue
        device=${path%/*}
        device=${device%/hwmon}
        pci=
        # The last PCI address in the path identifies the device itself.
        if [[ $device =~ .*/([0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7])(/|$) ]]; then
            pci=${BASH_REMATCH[1]}
            device=pci/$pci
            read_value "/sys/bus/pci/devices/$pci/class"
            [[ $REPLY == 0x03* ]] || pci=
        elif [[ $device == /sys/devices/virtual/thermal/thermal_zone* ]]; then
            read_value "$device/type"
            device=thermal/$REPLY
        fi
        for input in "${inputs[@]}"; do
            [[ -r $input ]] || continue
            channel=${input##*/}
            channel=${channel%_input}
            read_value "${input%_input}_label"
            label=${REPLY//|/ }
            id="${device#/sys/devices/}/$chip/${label:-$channel}"
            if [[ $1 != --list-sensors &&
                  $id != "$cpu_sensor" && $id != "$gpu_sensor" && $id != "$vram_sensor" ]]; then
                continue
            fi
            name="$chip · ${label:-$channel} · ${device#/sys/devices/}"
            value=
            if [[ $1 != --list-sensors ]]; then
                read_value "$input"; value=$REPLY
            fi
            printf 'sensor|%s|%s|%s|%s\n' "$id" "$name" "$pci" "$value"
        done
    done
}

gpu_devices=$(list_gpus)
if [[ $1 == --list-sensors ]]; then
    printf '%s\nauto-gpu|%s\n' "$gpu_devices" "$(select_gpu auto <<< "$gpu_devices")"
    temperature_sensors --list-sensors
    if command -v lspci >/dev/null; then
        lspci -Dnn | while IFS= read -r line; do printf 'pci|%s\n' "$line"; done
    fi
    exit 0
fi

gpu_selector=${1:-auto}
cpu_sensor=${2-} gpu_sensor=${3-} vram_sensor=${4-}
active_gpu=$(select_gpu "$gpu_selector" <<< "$gpu_devices")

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
    chip=$REPLY
    [[ $chip == k10temp || $chip == zenpower || $chip == coretemp ]] || continue
    for label in "$hwmon"/temp*_label; do
        read_value "$label"
        case "$chip:$REPLY" in
            k10temp:Tctl|zenpower:Tctl) priority=0 ;;
            k10temp:Tdie|zenpower:Tdie|coretemp:'Package id '*) priority=1 ;;
            *) continue ;;
        esac
        read_value "${label%_label}_input"
        printf 'cpu-temp|%s|%s\n' "$priority" "$REPLY"
        # A running 1.0 widget may still call this script until Plasma reloads it.
        if (( $# < 2 && priority == 0 )); then
            printf 'tctl|%s\n' "$REPLY"
        fi
    done
done

if [[ -n $cpu_sensor || -n $gpu_sensor || -n $vram_sensor ]]; then
    temperature_sensors
fi

device=/sys/bus/pci/drivers/amdgpu/$active_gpu
if [[ -n $active_gpu && -d $device ]]; then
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
fi

device=/sys/bus/pci/drivers/nvidia/$active_gpu
if [[ -n $active_gpu && -d $device ]] && command -v nvidia-smi >/dev/null; then
    while IFS= read -r line; do
        printf 'nvidia|%s\n' "$line"
    done < <(nvidia-smi -i "${device##*/}" --query-gpu=pci.bus_id,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,fan.speed,clocks.current.graphics \
        --format=csv,noheader,nounits 2>/dev/null)
fi
