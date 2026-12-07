#!/usr/bin/env bash
# OS を判定して必要なパッケージを一括インストールする。
# 旧 chezmoi run_once_before_install-packages。`just packages` で明示実行する。
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

DOTFILES="$REPO_ROOT"

case "$(os)" in
Darwin)
    # ========================================================
    # macOS
    # ========================================================
    echo "==> [macOS] Installing packages via Homebrew"
    if ! command -v brew >/dev/null 2>&1; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        [ -f /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
    fi
    brew bundle --file="$DOTFILES/Brewfile"
    ;;

Linux)
    case "$(distro_id)" in
    arch)
        # ====================================================
        # Arch Linux (native or WSL Arch)
        # ====================================================
        echo "==> [Arch] Installing packages via pacman"
        sudo pacman -Syu --noconfirm

        # ベースパッケージ
        mapfile -t PKGS < <(sed 's/#.*//' "$DOTFILES/archpkgs.txt" | awk 'NF{print $1}')
        sudo pacman -S --needed --noconfirm "${PKGS[@]}"

        if ! is_wsl; then
            # GUI パッケージ (WSL Arch では Windows 側ターミナルを使うので除外)
            mapfile -t GUI_PKGS < <(sed 's/#.*//' "$DOTFILES/archpkgs-gui.txt" | awk 'NF{print $1}')
            sudo pacman -S --needed --noconfirm "${GUI_PKGS[@]}"

            # AUR パッケージ (yay 経由)
            if ! command -v yay >/dev/null 2>&1; then
                echo "==> yay が未導入。AUR から bootstrap"
                tmpdir=$(mktemp -d)
                git clone https://aur.archlinux.org/yay.git "$tmpdir/yay"
                (cd "$tmpdir/yay" && makepkg -si --noconfirm)
                rm -rf "$tmpdir"
            fi
            mapfile -t AUR_PKGS < <(sed 's/#.*//' "$DOTFILES/archpkgs-aur.txt" | awk 'NF{print $1}')
            yay -S --needed --noconfirm "${AUR_PKGS[@]}"
        fi
        ;;

    ubuntu|debian)
        # ====================================================
        # Ubuntu / Debian (native or WSL)
        # ====================================================
        echo "==> [Ubuntu/Debian] Installing packages via apt"
        sudo apt update

        mapfile -t PKGS < <(sed 's/#.*//' "$DOTFILES/aptpkgs.txt" | awk 'NF{print $1}')
        sudo apt install -y "${PKGS[@]}"

        # NOTE: Ubuntu 系は WSL Ubuntu のみを想定しているため GUI パッケージは導入しない。

        # apt 標準にないツールを別経路で導入
        command -v atuin    >/dev/null 2>&1 || { echo "==> Installing atuin";    curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh; }
        command -v mise     >/dev/null 2>&1 || { echo "==> Installing mise";     curl https://mise.run | sh; }
        if ! command -v eza >/dev/null 2>&1; then
            echo "==> Installing eza (via cargo or skip)"
            if command -v cargo >/dev/null 2>&1; then cargo install eza
            else echo "  cargo not found; skipping eza (install rustup later if needed)"; fi
        fi
        command -v starship >/dev/null 2>&1 || { echo "==> Installing starship"; curl -sS https://starship.rs/install.sh | sh -s -- --yes; }
        command -v just     >/dev/null 2>&1 || { echo "==> Installing just";     curl --proto '=https' --tlsv1.2 -sSf https://just.systems/install.sh | bash -s -- --to "$HOME/.local/bin"; }
        command -v uv       >/dev/null 2>&1 || { echo "==> Installing uv";       curl -LsSf https://astral.sh/uv/install.sh | sh; }
        ;;

    *)
        echo "未対応のディストリビューション: $(distro_id)"; exit 1 ;;
    esac
    ;;

*)
    echo "未対応の OS: $(os)"; exit 1 ;;
esac

# ============================================================
# 全 OS 共通: oh-my-zsh (プロンプトは Starship を使用)
# ============================================================
ZSH_DIR="${ZSH:-$HOME/.oh-my-zsh}"
if [ ! -d "$ZSH_DIR" ]; then
    echo "==> Installing oh-my-zsh"
    RUNZSH=no CHSH=no \
        sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
        "" --unattended
fi

# ============================================================
# 全 OS 共通: node グローバル CLI
# node 本体は入れない (実機は nvm。mise 一本化は未実施)。
# ============================================================
if command -v npm >/dev/null 2>&1; then
    if ! command -v pnpm >/dev/null 2>&1 && command -v corepack >/dev/null 2>&1; then
        echo "==> Enabling pnpm via corepack"
        corepack enable pnpm
    fi
    mapfile -t NPM_PKGS < <(sed 's/#.*//' "$DOTFILES/npmpkgs.txt" | awk 'NF{print $1}')
    if [ ${#NPM_PKGS[@]} -gt 0 ]; then
        echo "==> Installing global npm packages"
        npm install -g "${NPM_PKGS[@]}"
    fi
fi

echo "==> Package installation complete"
