#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH:/opt/homebrew/bin:/usr/local/bin"
for folder in "$HOME"/.nvm/versions/node/*/bin; do
  if ! command -v dsh >/dev/null && [[ -x "$folder/dsh" ]]; then export PATH="$folder:$PATH"; fi
done
choice=${1:-}
if [[ -z "$choice" ]]; then
  printf '选择要安装的宿主（仅当前用户）\n1  Codex\n2  DSH Web\n3  DSH ACP\n4  Claude Code\n按回车取消\n'
  read -r choice
fi
case "$choice" in
  1|codex)
    codex plugin marketplace add "$PWD/codex"
    codex plugin add speak-human@speak-human-local
    codex plugin list -m speak-human-local --json ;;
  2|web|3|acp|tui|headless)
    case "$choice" in 2) choice=web;;3) choice=acp;;esac
    if [[ -n "${PNPM_HOME:-}" && -x "$PNPM_HOME/pnpm" ]]; then
      export PATH="$PNPM_HOME:$PATH"
    fi
    dsh plugin --profile "$choice" add "$PWD"/dsh-speak-human-*.tgz --ignore-scripts
    dsh "$choice" --dump-config | grep -F 'id: dsh-speak-human' ;;
  4|5|claude)
    claude plugin marketplace add "$PWD/claude"
    claude plugin install speak-human@speak-human-local ;;
  '') exit 0 ;;
  *) echo '未选择支持的宿主。'; exit 1 ;;
esac
echo '安装完成。请保留此目录，并在对应宿主中新开会话。'
