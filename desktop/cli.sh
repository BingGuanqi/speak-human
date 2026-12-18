#!/bin/bash
set -eu
cli=$(command -v codex || true)
if [[ -z "$cli" ]]; then echo /usr/local/bin/codex; exit 0; fi
# Prefer the native executable so cancellation reaches the model process directly.
bin="$(dirname "$cli")/../lib/node_modules/@openai/codex/node_modules/@openai/codex-darwin-$(uname -m)/vendor/$(uname -m | sed 's/arm64/aarch64/')-apple-darwin/bin/codex"
if [[ -x "$bin" ]]; then
  echo "$(cd "$(dirname "$bin")" && pwd -P)/codex"
else
  echo "$cli"
fi
