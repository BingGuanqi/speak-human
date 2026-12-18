#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/build/Speak Human.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources/ui" build/AppIcon.iconset
bash desktop/cli.sh > "$contents/Resources/cli"
for cli in claude agy; do
  command -v "$cli" > "$contents/Resources/$cli.path" || true
done
cp desktop/Info.plist "$contents/"
cp desktop/ui/* "$contents/Resources/ui/"
cp skills/speak-human/SKILL.md "$contents/Resources/"
swift desktop/Icon.swift
iconutil -c icns build/AppIcon.iconset -o "$contents/Resources/AppIcon.icns"
swiftc desktop/Bridge.swift -o "$contents/MacOS/Bridge"
swiftc desktop/Routes.swift desktop/Direct.swift desktop/Selection.swift desktop/main.swift desktop/Engine.swift -o "$contents/MacOS/SpeakHuman"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
printf '已构建 %s\n' "$app"
