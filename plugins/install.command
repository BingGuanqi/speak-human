#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH:/opt/homebrew/bin:/usr/local/bin"
for folder in "$HOME"/.nvm/versions/node/*/bin; do
  if ! command -v dsh >/dev/null && [[ -x "$folder/dsh" ]]; then export PATH="$folder:$PATH"; fi
done
choice=${1:-}
if [[ -z "$choice" ]]; then
  printf '选择要安装的宿主（仅当前用户）\n1  Codex\n2  DSH Web\n3  DSH ACP\n4  Open Mirror（在访达显示安装包）\n5  Claude Code\n按回车取消\n'
  read -r choice
fi
case "$choice" in
  1|codex)
    codex plugin marketplace add "$PWD/codex"
    codex plugin add speak-human@speak-human-local
    codex plugin list -m speak-human-local --json ;;
  2|web|3|acp|tui|headless)
    case "$choice" in 2) choice=web;;3) choice=acp;;esac
    modules="${DSH_HOME:-$HOME/.dsh}/profiles/$choice/node_modules/.modules.yaml"
    # Prefer the locally installed native pnpm for new profiles and matching stores.
    if [[ ! -f "$modules" ]] || grep -q 'store/v11' "$modules"; then
      for tool in "$HOME"/.dsh/open-mirror-pnpm/12.*/bin; do
        if [[ -x "$tool/pnpm" ]]; then export PATH="$tool:$PATH"; fi
      done
    fi
    dsh plugin --profile "$choice" add "$PWD"/dsh-speak-human-*.tgz --ignore-scripts
    dsh "$choice" --dump-config | grep -F 'id: dsh-speak-human' ;;
  4|openmirror)
    open -R "$PWD/speak-human.ommplugin"
    echo '打开 Open Mirror 设置 → 个人 → 插件 → 我的插件 → 从文件安装，选择已定位的文件。'
    exit 0 ;;
  5|claude)
    claude plugin marketplace add "$PWD/claude"
    claude plugin install speak-human@speak-human-local ;;
  '') exit 0 ;;
  *) echo '未选择支持的宿主。'; exit 1 ;;
esac
echo '安装完成。请保留此目录，并在对应宿主中新开会话。'
