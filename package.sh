#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
python3 - <<'PY'
import json
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile

package = Path("package")
plugin = json.loads((package / "metadata.json").read_text())["KPlugin"]
archive = Path(f"vc-system-monitor-v{plugin['Version']}.plasmoid")
with NamedTemporaryFile(dir=".", suffix=".tmp", delete=False) as temporary:
    staging = Path(temporary.name)
try:
    with ZipFile(staging, "w", ZIP_DEFLATED) as bundle:
        for file in sorted(package.rglob("*")):
            if file.is_file():
                bundle.write(file, file.relative_to(package))
        bundle.write("LICENSE")
        bundle.write("README.md")
    staging.chmod(0o644)
    staging.replace(archive)
finally:
    staging.unlink(missing_ok=True)
print(archive.resolve())
PY
