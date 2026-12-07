#!/usr/bin/env bash
set -euo pipefail

applet_id=org.vc.systemmonitor
package_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/package"
package_tool=(kpackagetool6 --type Plasma/Applet)

case "${1:---install}" in
    --install)
        target="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$applet_id"
        if [[ -f "$target/metadata.json" ]]; then
            "${package_tool[@]}" --upgrade "$package_dir"
        else
            "${package_tool[@]}" --install "$package_dir"
        fi
        ;;
    --remove)
        "${package_tool[@]}" --remove "$applet_id"
        ;;
    -h|--help)
        printf '%s\n' 'Usage: ./install.sh [--install|--remove]'
        ;;
    *)
        printf 'Unknown option: %s\n' "$1" >&2
        exit 2
        ;;
esac
