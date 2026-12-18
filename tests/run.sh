#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./build.command
swiftc desktop/Selection.swift tests/BubbleTests.swift -o build/bubble-test
build/bubble-test
swiftc desktop/Routes.swift desktop/Direct.swift desktop/Engine.swift tests/EngineTests.swift -o build/engine-test
build/engine-test
swiftc desktop/Routes.swift desktop/Direct.swift desktop/Engine.swift tests/RouteTests.swift -o build/route-test
node tests/fixture.cjs
node tests/bridge.mjs
node tests/ui.cjs
node tests/selection.cjs
node tests/chrome.cjs
if [[ "${1:-}" == --live ]]; then
  "build/Speak Human.app/Contents/MacOS/SpeakHuman" --live-test
fi
