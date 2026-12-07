#!/usr/bin/env bash
# keyd 設定を /etc/keyd へ反映し、keyd を有効化する。native Arch (非 WSL) のみ。
# 旧 chezmoi run_onchange_after_install-keyd。
# dot_config/keyd/default.conf を編集したら `just keyd` で反映する。
#
# keyd 本体のインストールは archpkgs.txt 経由 (just packages)。
# /home が別マウントのため symlink ではなく実体コピーで /etc に置く (早期ブート対策)。
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

if ! is_arch_native; then
    echo "native Arch ではないため keyd 設定をスキップします"
    exit 0
fi

if ! command -v keyd >/dev/null 2>&1; then
    echo "keyd が見つからないためスキップします (sudo pacman -S keyd)"
    exit 0
fi

echo "==> keyd 設定を /etc/keyd へ反映"
sudo install -Dm644 "$REPO_ROOT/dot_config/keyd/default.conf" /etc/keyd/default.conf

# keyd は仮想キーボード生成に /dev/uinput が必要。
# モジュールを今ロード＋起動時自動ロードを永続化 (未ロードだと keyd が
# "open uinput: No such device" で起動失敗する)。
echo uinput | sudo tee /etc/modules-load.d/uinput.conf >/dev/null
sudo modprobe uinput

# 起動時自動有効化＋起動 (冪等)
sudo systemctl enable --now keyd
sudo systemctl restart keyd

# 実行中なら設定を再読み込み
sudo keyd reload || true

echo "==> keyd 反映完了"
keyd --version
