#!/usr/bin/env bash
# /etc/wsl.conf を配置する (WSL のみ)。旧 chezmoi run_once_after_wsl-conf。
# $HOME 外なので chezmoi ではなく sudo スクリプトで置く。
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

if ! is_wsl; then
    echo "WSL ではないため /etc/wsl.conf の設定をスキップします"
    exit 0
fi

WSL_CONF="/etc/wsl.conf"
DESIRED=$(cat <<EOF
[boot]
systemd=true

[user]
default=$(id -un)
EOF
)

if [ -f "$WSL_CONF" ] && [ "$(cat "$WSL_CONF")" = "$DESIRED" ]; then
    echo "==> /etc/wsl.conf は既に最新です"
    exit 0
fi

echo "==> /etc/wsl.conf を更新"
printf '%s\n' "$DESIRED" | sudo tee "$WSL_CONF" >/dev/null
sudo chmod 0644 "$WSL_CONF"

echo "    反映には Windows 側で 'wsl --shutdown' が必要です"
