# VC System Monitor

VC System Monitor is a KDE Plasma 6 widget for monitoring CPU, GPU, VRAM, and RAM. Each panel section has an icon and two lines of text. Click a section to open its details. The widget has its own ID, `org.vc.systemmonitor`, so it can be installed alongside the original widget. [Original project](https://github.com/LaBatata101/kde-system-monitor)

## Screenshots

![Compact Plasma panel showing CPU, GPU, VRAM, and RAM readings](docs/images/vc-compact-panel.png)

*Compact panel view with all four component sections enabled.*

![GPU detail view with temperatures, a usage graph, and video memory by process](docs/images/vc-gpu-details.png)

*GPU details with hotspot and memory temperatures, power, fan speed, and usage history.*

![CPU detail view with package temperature, power, usage history, and top processes](docs/images/vc-cpu-details.png)

*CPU details with package temperature and power, usage history, and system uptime.*

![Widget settings showing individual metric controls, text size, colors, and units](docs/images/vc-settings.png)

*Widget settings for panel metrics, text size, colors, units, and history graphs.*

## Install from a downloaded source folder

VC System Monitor uses the same folder structure as the original project. You can install it from a local source folder, a Git clone, or an extracted source ZIP. If the VC System Monitor repository is hosted on GitHub, choose **Code → Download ZIP**. [Download source code from GitHub](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)

Open a terminal in the extracted folder that contains `install.sh` and `package/`. Run the following command as your regular user.

```sh
bash ./install.sh
```

1. Open the Plasma panel’s widget picker.
2. Search for **VC System Monitor**.
3. Add the widget to a horizontal or vertical panel.

The script uses `kpackagetool6` to install or upgrade the widget in your user account. To update it, run the same command from the new source folder. If an existing panel widget still shows the old layout, sign out and back in to reload it with your panel settings.

Version 1.1.3 introduces the `org.vc.systemmonitor` widget ID. When moving from an earlier version, add a new panel instance and apply your preferred settings before removing the previous instance.

### Copy the widget files manually

For a fresh installation, you can also copy the contents of `package/` directly, as described by the original project. Run these commands from the source folder.

```sh
widget_dir="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/org.vc.systemmonitor"
mkdir -p -- "$widget_dir"
cp -a -- package/. "$widget_dir/"
```

Check that `metadata.json` and `contents/` are directly inside the widget folder. For later updates, run `bash ./install.sh`.

### Install or build a .plasmoid package

If you have the ready-made package, run this command from the folder containing the file.

```sh
kpackagetool6 --type Plasma/Applet --install ./vc-system-monitor-v1.1.3.plasmoid
```

Use `--upgrade` in place of `--install` if `org.vc.systemmonitor` is already installed. To build the package yourself, install Python 3 and run `bash ./package.sh` from the source folder. The script prints the path to the finished package.

### Requirements

- Linux with KDE Plasma 6, `kpackagetool6`, Plasma5Support with the `executable` data source, Bash, and read access to the relevant kernel sensors.
- `lm-sensors` for the temperature and fan readings in the **Sensors** tab. `pciutils` (`lspci`) is optional and provides human-readable graphics card names.
- GPU readings come from the Linux AMDGPU driver or from `nvidia-smi` for NVIDIA cards. Available readings depend on the driver and hardware.

## Panel metrics

| Component | Available readings |
| --- | --- |
| CPU | Usage (%), Tctl or another package temperature, and package power (W) |
| GPU | Usage (%), hotspot/junction or the selected temperature, and power (W) |
| VRAM | Video memory used (% and GB/GiB) and memory temperature |
| RAM | System memory used (% and GB/GiB) |

Under **Panel metrics**, you can turn each reading off individually. A section is hidden when all its readings are turned off. If you hide every section, you can still open the detail view from the widget icon.

## Detail view

| Tab | Contents |
| --- | --- |
| **CPU** | Processor model, clock speed, total, user and system usage, temperature, package power, usage history, top CPU processes, and system uptime. Hover over the history graph for per-core details. |
| **RAM** | Total, used, available and cached memory, memory history, top processes by memory use, and swap usage. |
| **Network** | Current upload and download rates and traffic history. |
| **Storage** | Read and write speeds, activity history, and a device list with capacity and used space where available. |
| **Sensors** | Temperature and fan readings from available sensors, including motherboard and NVMe sensors. AMDGPU readings are filtered to the selected graphics card. |
| **GPU** | Usage and history, clock speed, used and total video memory, core temperature, hotspot, memory temperature, power, fan speed, and processes using video memory when the driver reports them. |

Click **VRAM** to go straight to the GPU tab. Tab names stay on one line, and the tab bar scrolls horizontally when space is limited. The bottom of the detail view has shortcuts to KDE System Monitor and the widget settings.

## Settings

Open the settings from the widget’s context menu or the gear icon in the detail view.

- **Display** sizes the panel text automatically with **Fit to panel**. Turn this off to set a preferred size (8–24 px). The text may shrink when space is limited. You can also set a custom panel text color, choose GB/GiB and °C/°F, switch off history graphs, and change both graph colors.
- **Temperature warnings (°C)** color the CPU, GPU, and VRAM temperature readings in the panel and their detail tabs. You can turn warnings on or off, choose the warning and critical colors, and set thresholds for each component. The default warning/critical thresholds are 80/90 °C for CPU, 90/105 °C for GPU, and 85/100 °C for VRAM. Thresholds are entered in Celsius even when readings are displayed in Fahrenheit.
- **Sampling** lets you set the update interval from 500 to 10,000 ms. The default is 2,000 ms. Detailed process and device lists are collected while the relevant tab is open.
- **Sensors** lets you select **Automatic** or a detected graphics card and choose the temperature source for CPU, GPU, and VRAM independently.

### How sensors are selected

Automatic GPU selection favors cards identified as discrete GPUs, then ranks them by reported video memory and uses the system’s primary graphics card to break ties. On the test system, it selects the RX 9070 XT (`0000:03:00.0`). Manual GPU selections use a unique PCI hardware ID where possible and the PCI address otherwise. Temperature sensors are identified by their device and channel name, which avoids relying on changing `hwmonN` numbers.

Automatic temperature selection uses AMD Tctl or another recognized CPU package sensor, the GPU’s hotspot sensor, and the video memory temperature sensor. If the card has no hotspot reading, you can select the core temperature manually when it is available. A sensor on another graphics card becomes available when you select that card.

`N/A` indicates a missing or unavailable reading, or an ambiguous automatic selection. An unavailable manual selection is retained in the settings. CPU usage and package power require two samples. To list the GPUs and temperature sensors detected by the widget, run the following command from the source folder.

```sh
bash ./package/contents/code/read-sensors.sh --list-sensors
```

## Uninstall

Remove VC System Monitor from the panel and run either command below.

```sh
bash ./install.sh --remove
```

```sh
kpackagetool6 --type Plasma/Applet --remove org.vc.systemmonitor
```

## Source, testing, and license

The widget reads Linux sensor data from within Plasma and runs without a separate background service. The widget UI is in `package/contents/ui/`, settings in `package/contents/config/`, and sensor collection in `package/contents/code/`. The tests on CachyOS with a Ryzen 7 9700X and Radeon RX 9070 XT, resource usage measurements, and technical notes are documented separately. [Test results and handoff (in Norwegian)](docs/verification.md)

VC System Monitor retains the GNU GPL version 3 license and credits LaBatata101 for the original widget. The icons come from Astra Monitor. [License](LICENSE) · [Original project](https://github.com/LaBatata101/kde-system-monitor) · [Astra Monitor](https://github.com/AstraExt/astra-monitor)
