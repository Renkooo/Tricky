#!/usr/bin/env bash
# Builds Windows + macOS zips into export/. Run on René's Mac from the repo root.
set -euo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)

echo "== Tests"
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
[ -n "${SKIP_TESTS:-}" ] || "$GODOT" --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

rm -rf export && mkdir -p export/win/Tricky export/mac

echo "== Windows"
"$GODOT" --headless --path game --export-release "Windows Desktop" ../export/win/Tricky/Tricky.exe
mkdir -p export/win/Tricky/data
for d in maps presets campaign config; do mkdir -p "export/win/Tricky/data/$d"; cp game/$d/*.json "export/win/Tricky/data/$d/" 2>/dev/null || true; done
cp HOW_TO_PLAY.txt "Tricky Editor.bat" export/win/Tricky/
WIN_ZIP="export/Tricky_v${VERSION}_Windows.zip"
(cd export/win && zip -qr "../$(basename "$WIN_ZIP")" Tricky)

echo "== macOS"
"$GODOT" --headless --path game --export-release "macOS" ../export/mac/Tricky.zip
(cd export/mac && unzip -q Tricky.zip && rm Tricky.zip && cp ../../HOW_TO_PLAY.txt .)
MAC_ZIP="export/Tricky_v${VERSION}_Mac.zip"
(cd export/mac && ditto -c -k --keepParent Tricky.app "../$(basename "$MAC_ZIP")" && zip -q "../$(basename "$MAC_ZIP")" HOW_TO_PLAY.txt)

echo "== Done"
ls -lh "$WIN_ZIP" "$MAC_ZIP"
