#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/native
for arch in arm64 x86_64; do
  swiftc -O -D SELECTION_PLUGIN -target "$arch-apple-macosx14.0" desktop/{Selection,Routes,Direct,Engine}.swift plugins/codex/main.swift -o "build/native/$arch"
done
lipo -create build/native/{arm64,x86_64} -output build/native/SpeakHumanSelection
codesign --force --sign - --identifier app.speakhuman.codex.selection build/native/SpeakHumanSelection
codesign --verify --strict build/native/SpeakHumanSelection
