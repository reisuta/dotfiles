# dotfiles タスクランナー (chezmoi の単純ラッパーは含めない方針)
#
# 使い方: `just <task>`、または引数なしで `just` で一覧表示
#
# 棲み分け:
#   - chezmoi は「dotfile の配置」に専念する (apply / diff / update / edit は chezmoi を直接)
#   - 命令的なセットアップ (パッケージ/シェル/keyd/ufw/wsl.conf/ブラウザ) はここに集約する
#     (旧: chezmoi の run_once_* / run_onchange_* スクリプト。source ツリーに散らばるのをやめた)

set shell := ["bash", "-cu"]
set dotenv-load := false

REPO := justfile_directory()

# デフォルト: 利用可能タスク一覧
default:
    @just --list --unsorted

# 初回セットアップ (chezmoi 取得 → 設定初期化 → パッケージ/dotfile/システム設定)
install:
    @command -v chezmoi >/dev/null 2>&1 || sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin"
    PATH="$HOME/.local/bin:$PATH" chezmoi init --source={{ justfile_directory() }}
    @just setup

# ------------------------------------------------------------
# セットアップ (旧 chezmoi run_* を移設。各タスクは冪等・明示実行)
#   apply で勝手に走る魔法をやめ、名前付きタスクとして明示的に叩く。
#   設定を編集したら該当タスク (just keyd / just browsers) を再実行する。
# ------------------------------------------------------------

# パッケージ導入 → dotfile 配置 → システム設定 を順に実行 (初回/再セットアップ用)
setup: packages dotfiles shell keyd firewall wsl-conf browsers

# OS を自動判定してパッケージを一括導入
packages:
    @bash {{ REPO }}/scripts/setup/packages.sh

# dotfile を配置 (chezmoi はファイルを置くだけ)
dotfiles:
    chezmoi apply

# デフォルトシェルを zsh に切替
shell:
    @bash {{ REPO }}/scripts/setup/shell.sh

# keyd 設定を /etc/keyd へ反映 (native Arch のみ / keyd 設定を編集したら叩く)
keyd:
    @bash {{ REPO }}/scripts/setup/keyd.sh

# ufw を有効化 (native Arch のみ)
firewall:
    @bash {{ REPO }}/scripts/setup/firewall.sh

# /etc/wsl.conf を配置 (WSL のみ)
wsl-conf:
    @bash {{ REPO }}/scripts/setup/wsl-conf.sh

# Firefox / Zen の設定を反映 (ブラウザ設定を編集したら叩く)
browsers:
    @bash {{ REPO }}/scripts/setup/browsers.sh

# setup には含めない: ブートローダを触るので明示的に実行する
# 起動画面 (rEFInd + Plymouth, Catppuccin) と予備 UKI を反映 (native Arch のみ)
boot:
    @bash {{ REPO }}/scripts/setup/boot.sh

# 環境ヘルスチェック (副作用なし)
doctor:
    @bash {{ justfile_directory() }}/scripts/doctor.sh

# シェルスクリプトの静的解析
lint:
    @command -v shellcheck >/dev/null || { echo "shellcheck がインストールされていません"; exit 1; }
    shellcheck scripts/doctor.sh scripts/setup/*.sh
    @echo "==> .tmpl は chezmoi が処理する形式なので shellcheck 対象外"

# Neovim プラグインを最新化 (lazy.nvim sync)
plugins-update:
    nvim --headless "+Lazy! sync" +qa
    @echo "==> Neovim plugins synced"

# flake.nix を macOS に適用 (macOS 専用。flake は git 管理下のファイルしか見ないので先に git add)
darwin-switch:
    @[ "$(uname -s)" = "Darwin" ] || { echo "macOS 専用です"; exit 1; }
    sudo darwin-rebuild switch --flake "{{ justfile_directory() }}#$(uname -m | sed 's/arm64/aarch64/')-darwin"

# nixpkgs / nix-darwin を最新化して適用 (macOS 専用。flake.lock の差分をコミットすること)
darwin-update:
    @[ "$(uname -s)" = "Darwin" ] || { echo "macOS 専用です"; exit 1; }
    nix flake update --flake {{ justfile_directory() }}
    @just darwin-switch

# 現在の chezmoi 管理状態をアーカイブ (バックアップ)
backup:
    chezmoi archive --output="backup-$(date +%Y%m%d-%H%M).tar.gz"
    @echo "==> backup-$(date +%Y%m%d-%H%M).tar.gz を作成しました"

# ------------------------------------------------------------
# WSL イメージ (システム層)
# ------------------------------------------------------------

# Dockerfile からイメージをビルド (identity は手元の id から注入)
image-build tag="wsl-ubuntu":
    docker build \
        --build-arg USERNAME="$(id -un)" \
        --build-arg UID="$(id -u)" \
        --build-arg GID="$(id -g)" \
        -t {{ tag }} .
    @echo "==> {{ tag }} をビルドしました。`just image-shell` で中を確認できます。"

# ビルドしたイメージの中に入って確認 (import 前の試着)
image-shell tag="wsl-ubuntu":
    docker run --rm -it {{ tag }} /usr/bin/zsh -l

# イメージを新しい WSL ディストロとして import (既存 Ubuntu には触らない)
# save ではなく export。save は OCI アーカイブで WSL が読めない。
image-to-wsl name="ubuntu-iac" tag="wsl-ubuntu":
    #!/usr/bin/env bash
    set -euo pipefail
    win_home=$(wslpath "$(powershell.exe -NoProfile -Command 'Write-Output $env:USERPROFILE' | tr -d '\r')")
    dest="${win_home}/WSL/{{ name }}"
    tar="${win_home}/WSL/{{ name }}.tar"
    mkdir -p "${win_home}/WSL"

    cid=$(docker create {{ tag }})
    trap 'docker rm -f "$cid" >/dev/null 2>&1 || true' EXIT
    docker export "$cid" -o "$tar"

    wsl.exe --import "{{ name }}" "$(wslpath -w "$dest")" "$(wslpath -w "$tar")"
    rm -f "$tar"

    echo "==> 完了: wsl -d {{ name }} / 削除: wsl --unregister {{ name }}"

# ビルド → import を一括実行
wsl-image name="ubuntu-iac": image-build (image-to-wsl name)

# chezmoi 管理対象 + 未管理ファイルの一覧
status:
    @echo "==> chezmoi 管理対象 (差分があるもの):"
    @chezmoi status || true
    @echo ""
    @echo "==> chezmoi で管理されている全ファイル:"
    @chezmoi managed | head -30
