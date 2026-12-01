#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
AUSGABE="${1:-$(mktemp -d "${TMPDIR:-/tmp}/zoomsoft-macos-tests.XXXXXX")}"
mkdir -p "$AUSGABE"
UNIVERSAL=(-arch x86_64 -arch arm64 -mmacosx-version-min=15.0 -O2 -Wall -Wextra -Werror)
COCOA=(-fobjc-arc -fblocks -framework Cocoa -framework ApplicationServices -framework CoreGraphics)
/usr/bin/xcrun clang "${UNIVERSAL[@]}" -std=c11 "$ROOT/Sitzungswaechter.c" -o "$AUSGABE/Sitzungswaechter"
/usr/bin/xcrun clang "${UNIVERSAL[@]}" "${COCOA[@]}" "$ROOT/Assistant.m" -o "$AUSGABE/Fernwartung"
/usr/bin/xcrun clang "${UNIVERSAL[@]}" "${COCOA[@]}" "$ROOT/test_oberflaeche.m" -o "$AUSGABE/Oberflaechenpruefung"
/usr/bin/xcrun clang "${UNIVERSAL[@]}" "${COCOA[@]}" "$ROOT/test_statusprobe.m" -o "$AUSGABE/Statuspruefung"
/usr/bin/xcrun clang "${UNIVERSAL[@]}" -fobjc-arc -framework Cocoa "$ROOT/DMGHintergrund.m" -o "$AUSGABE/DMGHintergrund"
python3 "$ROOT/test_assistant.py"
python3 "$ROOT/test_agent_freigaben_macos.py"
"$AUSGABE/Statuspruefung" "$AUSGABE/Fernwartung"
"$AUSGABE/Oberflaechenpruefung" "$AUSGABE/Fenstervorschau.png" "$ROOT/../zoomsoft-macos/assets/ZOOMsoft.png"
"$AUSGABE/DMGHintergrund" "$ROOT/../zoomsoft-macos/assets/ZOOMsoft.png" "$AUSGABE/DMG-Vorschau.png"
printf 'macOS-Pruefungen erfolgreich. Vorschauen: %s\n' "$AUSGABE"
