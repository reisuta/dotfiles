#!/usr/bin/env bash
# 起動まわりの見た目を反映する。native Arch (UEFI + UKI 構成) のみ。
#   - rEFInd   : グラフィカルな起動メニュー (Catppuccin Mocha)
#   - Plymouth : 起動中のスプラッシュ画面 (Catppuccin Mocha)
#   - fallback : 予備の UKI (arch-linux-fallback.efi) を生成する
# 素材は system/boot/ 以下。編集したら `just boot` で再反映する (冪等)。
#
# 安全策:
#   - 実行のたびに /boot と関連する /etc の設定を ~/.local/state/boot-backup/ に退避
#   - 既存の systemd-boot は消さない。rEFInd のメニューにも項目として残る
#   - rEFInd が起動しなくても、UEFI の起動選択メニュー (F8/F11 等) で
#     "Linux Boot Manager" (systemd-boot) を選べば従来どおり起動できる
#
# 元に戻す:
#   - rEFInd をやめる : sudo efibootmgr -b <rEFInd の番号> -B
#                        (systemd-boot が起動順の先頭に戻る。番号は `efibootmgr` で確認)
#   - Plymouth をやめる: /etc/mkinitcpio.conf の HOOKS から plymouth、
#                        /etc/kernel/cmdline から splash を消して sudo mkinitcpio -P
#   - 丸ごと戻す      : 退避した tar.gz を sudo tar -C / -xzf で展開して sudo mkinitcpio -P
set -euo pipefail
# shellcheck source=scripts/setup/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

BOOT_SRC="$REPO_ROOT/system/boot"
ESP=/boot
PRESET=/etc/mkinitcpio.d/linux.preset
MKINITCPIO_CONF=/etc/mkinitcpio.conf
CMDLINE=/etc/kernel/cmdline
PLYMOUTH_THEME=catppuccin-mocha
BACKUP_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/boot-backup"

# ------------------------------------------------------------
# 前提チェック (どれか欠けていたら何も変更せずに終わる)
# ------------------------------------------------------------
if ! is_arch_native; then
    echo "native Arch ではないため起動設定をスキップします"
    exit 0
fi
if [ ! -d /sys/firmware/efi ]; then
    echo "UEFI 起動ではないためスキップします" >&2
    exit 1
fi
if ! mountpoint -q "$ESP"; then
    echo "$ESP がマウントされていません (ESP を $ESP にマウントする構成が前提)" >&2
    exit 1
fi
if ! grep -q '^default_uki=' "$PRESET" || [ ! -f "$CMDLINE" ]; then
    echo "UKI 構成 ($PRESET の default_uki と $CMDLINE) が前提です" >&2
    exit 1
fi
missing=()
for cmd in refind-install plymouth-set-default-theme efibootmgr mkinitcpio; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if [ "${#missing[@]}" -gt 0 ]; then
    echo "見つからないコマンド: ${missing[*]}" >&2
    echo "先に just packages (または sudo pacman -S --needed refind plymouth efibootmgr) を実行してください" >&2
    exit 1
fi

sudo -v

# ------------------------------------------------------------
# 1. 退避 (/boot と initramfs / カーネル引数の設定、UEFI の起動項目)
# ------------------------------------------------------------
ts=$(date +%Y%m%d-%H%M%S)
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
backup="$BACKUP_DIR/boot-$ts.tar.gz"
echo "==> /boot と起動設定を退避: $backup"
sudo tar -C / -czf "$backup" \
    boot etc/mkinitcpio.conf etc/mkinitcpio.d etc/kernel
sudo chown "$(id -u):$(id -g)" "$backup"
chmod 600 "$backup"   # random-seed 等を含むので本人のみ読める
efibootmgr -v > "$BACKUP_DIR/efibootmgr-$ts.txt" 2>&1 || true

# 退避は 1 回数百 MB (UKI 込み) になるので溜めすぎない。
# 一番古いもの (= 最初に適用する前の状態) は常に残し、それ以外は新しい 2 つだけ残す。
mapfile -t backups < <(ls -1 "$BACKUP_DIR"/boot-*.tar.gz 2>/dev/null | sort)
if [ "${#backups[@]}" -gt 3 ]; then
    for old in "${backups[@]:1:${#backups[@]}-3}"; do
        stamp=${old##*/boot-}; stamp=${stamp%.tar.gz}
        rm -f -- "$old" "$BACKUP_DIR/efibootmgr-$stamp.txt"
    done
fi

# ------------------------------------------------------------
# 2. 予備 (fallback) UKI を有効化
# ------------------------------------------------------------
echo "==> fallback UKI を有効化"
if ! grep -q "^PRESETS=.*'fallback'" "$PRESET"; then
    sudo sed -i "s/^PRESETS=('default')$/PRESETS=('default' 'fallback')/" "$PRESET"
fi
if ! grep -q '^fallback_options=' "$PRESET"; then
    echo 'fallback_options="-S autodetect"' | sudo tee -a "$PRESET" >/dev/null
fi
# systemd-stub の Arch ロゴ (--splash) は Plymouth と二重に出てちらつくので外す
if grep -q '^default_options=.*--splash' "$PRESET"; then
    sudo sed -i 's/^default_options=\(.*--splash.*\)$/#default_options=\1  # Plymouth に置き換え/' "$PRESET"
fi
grep -q "^PRESETS=.*'fallback'" "$PRESET" || { echo "PRESETS の書き換えに失敗しました: $PRESET" >&2; exit 1; }

# ------------------------------------------------------------
# 3. Plymouth (initramfs フック / カーネル引数 / テーマ)
# ------------------------------------------------------------
echo "==> Plymouth を設定"
if ! grep -Eq '^HOOKS=\(.*\bplymouth\b' "$MKINITCPIO_CONF"; then
    # udev (または systemd) フックの直後に入れる
    sudo sed -Ei '/^HOOKS=\(/ s/\b(udev|systemd)\b/\1 plymouth/' "$MKINITCPIO_CONF"
fi
grep -Eq '^HOOKS=\(.*\bplymouth\b' "$MKINITCPIO_CONF" \
    || { echo "HOOKS に plymouth を追加できませんでした: $MKINITCPIO_CONF" >&2; exit 1; }

for opt in quiet splash; do
    grep -qw -- "$opt" "$CMDLINE" || sudo sed -i "1s/\$/ $opt/" "$CMDLINE"
done

sudo rm -rf "/usr/share/plymouth/themes/$PLYMOUTH_THEME"
sudo cp -r "$BOOT_SRC/plymouth/$PLYMOUTH_THEME" /usr/share/plymouth/themes/
sudo plymouth-set-default-theme "$PLYMOUTH_THEME"

# ------------------------------------------------------------
# 4. UKI を作り直す (default + fallback)
# ------------------------------------------------------------
echo "==> UKI を再生成 (mkinitcpio -P)"
sudo mkinitcpio -P
for uki in "$ESP/EFI/Linux/arch-linux.efi" "$ESP/EFI/Linux/arch-linux-fallback.efi"; do
    sudo test -s "$uki" || { echo "UKI が生成されていません: $uki" >&2; exit 1; }
done

# ------------------------------------------------------------
# 5. rEFInd (初回のみインストール、設定とテーマは毎回反映)
# ------------------------------------------------------------
echo "==> rEFInd を設定"
if ! sudo test -f "$ESP/EFI/refind/refind_x64.efi"; then
    # ESP へコピーし、UEFI の起動順の先頭に "rEFInd Boot Manager" を登録する
    sudo refind-install
elif ! cmp -s /usr/share/refind/refind_x64.efi "$ESP/EFI/refind/refind_x64.efi"; then
    # pacman で refind を更新しても ESP 側は自動では更新されないので、ここで追従する
    echo "    rEFInd 本体を更新 ($(pacman -Q refind))"
    sudo install -m755 /usr/share/refind/refind_x64.efi "$ESP/EFI/refind/refind_x64.efi"
fi
sudo rm -rf "$ESP/EFI/refind/themes/catppuccin"
sudo mkdir -p "$ESP/EFI/refind/themes"
sudo cp -r "$BOOT_SRC/refind/themes/catppuccin" "$ESP/EFI/refind/themes/"
sudo install -m644 "$BOOT_SRC/refind/refind.conf" "$ESP/EFI/refind/refind.conf"

echo "==> 反映完了。UEFI の起動順:"
efibootmgr | grep -E '^(BootOrder|Boot[0-9A-F]{4})'
echo "退避先: $backup"
echo "次回の再起動で rEFInd → Plymouth の順に表示されます。"
