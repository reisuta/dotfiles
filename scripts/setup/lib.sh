#!/usr/bin/env bash
# 共通の環境判定ヘルパ。各 setup スクリプトの冒頭で source する。
# 旧 chezmoi テンプレート ({{ .chezmoi.os }} / .osRelease.id / .kernel.osrelease) の実行時版。

# このリポジトリのルート (scripts/setup/ から2つ上)。呼び出し元の cwd に依存しない。
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

os() { uname -s; }   # Darwin / Linux

is_wsl() { grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; }

# /etc/os-release の ID を返す。無ければ 1。サブシェルで読み caller の変数を汚さない。
distro_id() {
    [ -r /etc/os-release ] || return 1
    ( . /etc/os-release && printf '%s\n' "${ID:-}" )
}

# native Arch (= Arch かつ WSL でない)。keyd / ufw / firefox policies の適用条件。
is_arch_native() {
    [ "$(os)" = "Linux" ] && [ "$(distro_id)" = "arch" ] && ! is_wsl
}
