#!/usr/bin/env bash
# Build desktop release archives into export/. Godot and matching templates are required.
set -euo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
STEAM_LICENSE=game/addons/godotsteam/license.md

if [ "$#" -eq 0 ]; then
    set -- windows macos linux
fi

for target in "$@"; do
    case "$target" in
        windows|macos|linux) ;;
        *) echo "Unknown target: $target (expected windows, macos or linux)." >&2; exit 2 ;;
    esac
done

echo "== Import"
"$GODOT" --headless --path game --import --quit
if [ -z "${SKIP_TESTS:-}" ]; then
    echo "== Tests"
    "$GODOT" --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
fi

build_windows() {
    echo "== Windows"
    rm -rf export/win
    mkdir -p export/win/Tricky
    "$GODOT" --headless --path game --export-release "Windows Desktop" ../export/win/Tricky/Tricky.exe
    for d in maps presets campaign config; do
        mkdir -p "export/win/Tricky/data/$d"
        cp game/"$d"/*.json "export/win/Tricky/data/$d/"
    done
    cp HOW_TO_PLAY.txt "Tricky Editor.bat" export/win/Tricky/
    if [ -f "$STEAM_LICENSE" ]; then
        cp "$STEAM_LICENSE" export/win/Tricky/GodotSteam-LICENSE.md
    fi
    (cd export/win && zip -qr "Tricky_v${VERSION}_Windows.zip" Tricky)
    mv "export/win/Tricky_v${VERSION}_Windows.zip" export/
    ls -lh "export/Tricky_v${VERSION}_Windows.zip"
}

build_macos() {
    echo "== macOS"
    rm -rf export/mac
    mkdir -p export/mac
    "$GODOT" --headless --path game --export-release "macOS" ../export/mac/Tricky.zip
    # Add the guide beside the app without repacking the signed bundle.
    zip -q export/mac/Tricky.zip HOW_TO_PLAY.txt
    if [ -f "$STEAM_LICENSE" ]; then
        cp "$STEAM_LICENSE" export/mac/GodotSteam-LICENSE.md
        (cd export/mac && zip -q Tricky.zip GodotSteam-LICENSE.md)
    fi
    mv export/mac/Tricky.zip "export/Tricky_v${VERSION}_Mac.zip"
    ls -lh "export/Tricky_v${VERSION}_Mac.zip"
}

build_linux() {
    echo "== Linux"
    rm -rf export/linux
    mkdir -p export/linux/Tricky
    "$GODOT" --headless --path game --export-release "Linux" ../export/linux/Tricky/Tricky.x86_64
    chmod +x export/linux/Tricky/Tricky.x86_64
    cp HOW_TO_PLAY.txt export/linux/Tricky/
    if [ -f "$STEAM_LICENSE" ]; then
        cp "$STEAM_LICENSE" export/linux/Tricky/GodotSteam-LICENSE.md
    fi
    (cd export/linux && zip -qr "Tricky_v${VERSION}_Linux_x86_64.zip" Tricky)
    mv "export/linux/Tricky_v${VERSION}_Linux_x86_64.zip" export/
    ls -lh "export/Tricky_v${VERSION}_Linux_x86_64.zip"
}

for target in "$@"; do
    case "$target" in
        windows) build_windows ;;
        macos) build_macos ;;
        linux) build_linux ;;
    esac
done
