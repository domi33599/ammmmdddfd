#!/bin/bash
# Tests the rules, exports dist/PetHumanShop.exe and packs it into dist/PetHumanShop_windows.zip.
# Needs Godot 4.7 (set GODOT if it is not on PATH) with its export templates, and python3.
set -euo pipefail
GODOT="${GODOT:-godot}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$root/dist"
"$GODOT" --headless --path "$root/game" --import
"$GODOT" --headless --path "$root/game" -s tests/run_tests.gd
rm -f "$root/dist/PetHumanShop.exe"
"$GODOT" --headless --path "$root/game" --export-release Windows
test -s "$root/dist/PetHumanShop.exe"
python3 - "$root/dist" <<'PY'
import sys, zipfile
d = sys.argv[1]
with zipfile.ZipFile(d + '/PetHumanShop_windows.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.write(d + '/PetHumanShop.exe', 'PetHumanShop.exe')
PY
ls -l "$root/dist"
