#!/usr/bin/env bash
# デフォルトシェルを zsh に切り替える。旧 chezmoi run_once_after_change-shell。
# 「dot_zshrc が配置されているのにシェルが bash のまま」を防ぐのが役目。
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

if [ "$(os)" = "Darwin" ]; then
    # macOS はログインシェルを OS 標準の /bin/zsh に固定する。
    # nix-darwin も /run/current-system/sw/bin/zsh を入れるが、それをログインシェルにすると
    # Nix が壊れたときにログインできなくなるため使わない。
    ZSH_PATH="/bin/zsh"
else
    ZSH_PATH="$(command -v zsh || true)"
fi

if [ -z "$ZSH_PATH" ]; then
    echo "zsh が見つからないためシェル切替はスキップします"
    exit 0
fi

# /etc/shells に zsh のパスが無ければ追加 (Linux で必要なケースあり)
if ! grep -qF "$ZSH_PATH" /etc/shells 2>/dev/null; then
    echo "==> $ZSH_PATH を /etc/shells に追加"
    echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
fi

# 現在のデフォルトシェルを取得 (macOS: dscl / Linux: getent)
if [ "$(os)" = "Darwin" ]; then
    CURRENT_SHELL="$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')"
else
    CURRENT_SHELL="$(getent passwd "$USER" | cut -d: -f7)"
fi

if [ "$CURRENT_SHELL" != "$ZSH_PATH" ]; then
    echo "==> デフォルトシェルを $ZSH_PATH に変更"
    chsh -s "$ZSH_PATH"
    echo "    次回ログイン時から有効になります"
else
    echo "==> デフォルトシェルは既に $ZSH_PATH です"
fi
