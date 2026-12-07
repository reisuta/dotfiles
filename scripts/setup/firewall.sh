#!/usr/bin/env bash
# ufw を有効化する。native Arch (非 WSL) のみ。旧 chezmoi run_once_after_security-hardening。
#   - inbound は既定で拒否、outbound は許可
#   - tailscale0 経由の inbound のみ許可
# ufw 本体のインストールは archpkgs-gui.txt 経由 (just packages)。
# WSL ではカーネルがファイアウォールを持たないため何もしない。
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

if ! is_arch_native; then
    echo "native Arch ではないためファイアウォール設定をスキップします"
    exit 0
fi

if ! command -v ufw >/dev/null 2>&1; then
    echo "ufw が見つからないためファイアウォール設定をスキップします"
    exit 0
fi

echo "==> ファイアウォール (ufw) を設定"

# 既定ポリシー
sudo ufw default deny incoming
sudo ufw default allow outgoing

# tailscale0 経由の inbound のみ許可。
# インターフェースが未作成でもルールは登録され、起動時に適用される。
sudo ufw allow in on tailscale0 comment 'vpn'

# 有効化 (既に有効でも冪等) ＋ 起動時自動有効化
sudo ufw --force enable
sudo systemctl enable ufw.service

echo "==> ufw 設定完了"
sudo ufw status verbose
