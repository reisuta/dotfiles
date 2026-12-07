# dotfiles

クロスプラットフォーム (macOS / Arch Linux / Ubuntu / WSL) で動く設定ファイル群。
[chezmoi](https://www.chezmoi.io/) を使って 1 コマンドで環境構築できる。

---

## 目次

- [クイックスタート](#クイックスタート)
- [対応 OS](#対応-os)
- [コマンドリファレンス](#コマンドリファレンス)
  - [初回セットアップ系](#初回セットアップ系)
  - [日常運用系 (chezmoi)](#日常運用系-chezmoi)
  - [メンテナンス系 (just)](#メンテナンス系-just)
  - [緊急/トラブル対応系](#緊急トラブル対応系)
- [状況別チートシート](#状況別チートシート)
- [ツール棲み分け](#ツール棲み分け)
- [ディレクトリ構成](#ディレクトリ構成)
- [chezmoi の命名規則](#chezmoi-の命名規則-この-repo-で使うもの)

---

## クイックスタート

OS によって最適な入り方が違うので以下から選ぶ。chezmoi は **設定ファイルの配置だけ** を担当し、パッケージ導入・シェル切替などのシステム設定は `just setup` で明示的に実行する。

### macOS / Ubuntu / WSL — chezmoi ワンライナー

```bash
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply reisuta
```

curl 1コマンドで chezmoi 取得 → リポ clone → 設定ファイル配置まで完結。続けてパッケージ導入等を行う:

```bash
cd "$(chezmoi source-path)" && just setup   # just が無ければ先に入れる (Ubuntu: apt / macOS: nix)
```

### Arch Linux — `just install`

`pacman` から `just` / `git` / `chezmoi` が直接取れるので、こちらの方が手数少なめ:

```bash
sudo pacman -S --needed just git chezmoi
git clone https://github.com/reisuta/dotfiles ~/dotfiles && cd ~/dotfiles
just install
```

`just install` はローカル clone を chezmoi のソースとして init し、`just setup` (パッケージ導入 → 設定配置 → システム設定) まで実行する。`chezmoi` を pacman で入れ忘れても recipe 内で自動取得するので最低 `pacman -S just git` だけでも OK。

詳細は [`chezmoi init --apply`](#chezmoi-init---apply) の項を参照。

---

## 対応 OS

| OS | パッケージマネージャ | メインターミナル |
|---|---|---|
| macOS (Apple Silicon / Intel) | Nix (nix-darwin) | WezTerm |
| Arch Linux (native) | pacman | kitty |
| Arch Linux (WSL) | pacman | (Windows 側 WezTerm) |
| Ubuntu / Debian (native) | apt + curl | kitty |
| Ubuntu / Debian (WSL) | apt + curl | (Windows 側 WezTerm) |

---

## コマンドリファレンス

> 凡例
> - 🟢 **副作用なし**: 何も変更しない (情報表示のみ)
> - 🟡 **限定的な副作用**: 一部のファイルや設定を更新する
> - 🔴 **大きな副作用**: パッケージインストール / シェル変更 / sudo 必要

---

### 初回セットアップ系

新規マシン / 新規環境で「最初の1回だけ」叩くコマンド群。

#### `chezmoi init --apply`

> 🟡 限定的な副作用 (設定ファイルの配置のみ)

**いつ使う?**
- 新規マシンに dotfiles を導入するとき。パッケージ導入などは続けて [`just setup`](#just-setup) で行う

**何が起きる?**

1. chezmoi バイナリを `~/bin/` (or `~/.local/bin/`) にダウンロード
2. `github.com/reisuta/dotfiles` を `~/.local/share/chezmoi` に clone
3. `~/.config/chezmoi/chezmoi.toml` を生成 (`.chezmoi.toml.tmpl` から)
   - `mode = "symlink"` → 設定ファイルは symlink 配置
4. 設定ファイルを **symlink** で配置 (例: `~/.zshrc` → `~/.local/share/chezmoi/dot_zshrc`)

パッケージ導入・シェル切替などは chezmoi では行わない (以前の `run_once_*` スクリプトは `just setup` に移した)。

**例 (macOS / Ubuntu / WSL)**

```bash
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply reisuta
cd "$(chezmoi source-path)" && just setup
```

**例 (Arch Linux)**

```bash
sudo pacman -S --needed just git chezmoi
git clone https://github.com/reisuta/dotfiles ~/dotfiles && cd ~/dotfiles
just install
```

**所要時間**: パッケージダウンロードがあるため初回は 5〜15 分。

---

### 日常運用系 (chezmoi)

設定変更があった日に叩くコマンド群。symlink モード前提なので **多くの場合 `chezmoi apply` は不要**。

#### `chezmoi diff`

> 🟢 副作用なし

**いつ使う?**
- リポジトリ側の設定を変更した直後、ホーム側に何が反映されるか確認したいとき
- リモートを `git pull` した後、何が変わるか把握したいとき

**何が起きる?**
- ホームディレクトリと chezmoi が想定する状態の差分を表示
- `git diff` 風の出力

**例**

```bash
chezmoi diff
# → 差分が表示される (ターミナルで色分け)
```

---

#### `chezmoi apply`

> 🟡 限定的な副作用

**いつ使う?**
- symlink モードなので **基本的に不要** (リポジトリ編集が即時反映される)
- `.chezmoiignore.tmpl` を変更した時 (除外ルール変更を反映するため)
- 新しい dot_ ファイルを追加した時 (新規 symlink を作るため)

**何が起きる?**
- 想定状態と実際の状態が違うファイルだけ symlink を再作成
- スクリプトは実行しない (システム設定は `just setup` 系のタスクで明示的に行う)
- 既に正しい状態のファイルは触らない

**例**

```bash
chezmoi apply -v   # -v で実行内容を詳しく表示
```

---

#### `chezmoi update`

> 🟡 限定的な副作用

**いつ使う?**
- 別マシンで push した変更をこのマシンに取り込みたいとき
- `git pull` + `chezmoi apply` を1コマンドにしたバージョン

**何が起きる?**
1. リポジトリで `git pull --rebase` を実行
2. 続けて `chezmoi apply` を実行

**例**

```bash
chezmoi update -v
```

---

#### `chezmoi edit <ターゲットパス>`

> 🟡 限定的な副作用 (ファイル編集)

**いつ使う?**
- 「`~/.zshrc` を編集する」を意識せずに「`~/.zshrc` を直接編集する感覚で」開きたいとき
- chezmoi に管理させているファイルを編集したいとき

**何が起きる?**
- ターゲットパスから対応するソースパスを逆引き
- nvim でソースファイルを開く (`.chezmoi.toml.tmpl` で `command = "nvim"` を指定)
- 保存して終了するとファイル変更が反映される (symlink モードなので即時)

**例**

```bash
chezmoi edit ~/.zshrc
# → ~/dotfiles/dot_zshrc を nvim で開く
```

---

#### `chezmoi managed`

> 🟢 副作用なし

**いつ使う?**
- chezmoi が今管理しているファイル一覧を見たいとき
- 「これ chezmoi 管理だっけ?」を確認したいとき

**何が起きる?**
- chezmoi が管理しているターゲットパスの一覧表示

**例**

```bash
chezmoi managed
# → .config/nvim/init.lua, .zshrc, .tmux.conf, ...
```

---

#### `chezmoi add <ファイルパス>`

> 🟡 限定的な副作用 (ソースリポジトリにファイル追加)

**いつ使う?**
- ホームディレクトリの既存ファイルを chezmoi 管理下に入れたいとき

**何が起きる?**
- 指定ファイルを `~/dotfiles/` 内に適切な命名規則で配置
- 例: `~/.gitconfig` を追加 → `~/dotfiles/dot_gitconfig` が作られる
- ホーム側のファイルは手付かず (まだ symlink 化はされない)

**例**

```bash
chezmoi add ~/.gitconfig
git -C ~/dotfiles status   # ~/dotfiles/dot_gitconfig が untracked で出る
```

その後 `chezmoi apply` で symlink 化する。

---

### メンテナンス系 (just)

#### `just`  (引数なし)

> 🟢 副作用なし

**いつ使う?**
- 利用可能タスクを忘れたとき
- 何ができるか思い出したいとき

**何が起きる?**
- justfile に定義されているタスクの一覧と説明を表示

**例**

```bash
$ just
Available recipes:
    install        # 初回セットアップ (chezmoi 取得 → 設定初期化 → パッケージ/dotfile/システム設定)
    setup          # パッケージ導入 → dotfile 配置 → システム設定 を順に実行 (初回/再セットアップ用)
    packages       # OS を自動判定してパッケージを一括導入
    dotfiles       # dotfile を配置 (chezmoi はファイルを置くだけ)
    shell          # デフォルトシェルを zsh に切替
    keyd           # keyd 設定を /etc/keyd へ反映 (native Arch のみ)
    firewall       # ufw を有効化 (native Arch のみ)
    wsl-conf       # /etc/wsl.conf を配置 (WSL のみ)
    browsers       # Firefox / Zen の設定を反映
    boot           # 起動画面 (rEFInd + Plymouth, Catppuccin) と予備 UKI を反映 (native Arch のみ)
    doctor         # 環境ヘルスチェック (副作用なし)
    lint           # シェルスクリプトの静的解析
    plugins-update # Neovim プラグインを最新化 (lazy.nvim sync)
    darwin-switch  # flake.nix を macOS に適用 (macOS 専用)
    darwin-update  # nixpkgs / nix-darwin を最新化して適用 (macOS 専用)
    backup         # 現在の chezmoi 管理状態をアーカイブ (バックアップ)
    status         # chezmoi 管理対象 + 未管理ファイルの一覧
```

---

#### `just install`

> 🔴 大きな副作用 (パッケージインストール、シェル変更、sudo 要)

**いつ使う?**
- Arch Linux の新規マシンセットアップ (chezmoi ワンライナーより手数が少ない)
- 既に `~/dotfiles` を git clone してあって、ローカル clone を source として apply したいとき

**何が起きる?**
1. `chezmoi` が PATH に無ければ `~/.local/bin/chezmoi` に curl 取得
2. `chezmoi init --source=$(justfile_directory)` 実行 (= ローカルリポジトリを chezmoi の source として登録)
3. 続けて `just setup` を実行 (パッケージ導入 → 設定配置 → システム設定)

---

#### `just setup`

> 🔴 大きな副作用 (パッケージインストール、シェル変更、sudo 要)

**いつ使う?**
- 初回セットアップ (`just install` から自動で呼ばれる)
- パッケージリストを変えた後などに、まとめて再セットアップしたいとき

**何が起きる?** 以下のタスクを順に実行する。どれも冪等で、個別にも叩ける。

| タスク | 内容 | 対象 |
|---|---|---|
| `just packages` | macOS: Determinate Nix を導入し `darwin-rebuild switch --flake` で `flake.nix` を適用 / Arch: `pacman` + AUR / Ubuntu: `apt` + curl で atuin・mise 等。oh-my-zsh と npm グローバル CLI も | 全 OS |
| `just dotfiles` | `chezmoi apply` | 全 OS |
| `just shell` | `/etc/shells` に zsh を追加し `chsh` で切替 | 全 OS |
| `just keyd` | `/etc/keyd` へ設定を反映して keyd を有効化 | native Arch |
| `just firewall` | ufw を有効化 (inbound 拒否 / tailscale0 のみ許可) | native Arch |
| `just wsl-conf` | `/etc/wsl.conf` を配置 | WSL |
| `just browsers` | Firefox / Zen のプロファイルへ設定を反映 | 全 OS |

設定を編集したら該当タスクだけ叩き直せばよい (例: keyd 設定を変えたら `just keyd`)。

---

#### `just boot`

> 🔴 大きな副作用 (ブートローダ / initramfs の変更、sudo 要)

ブートローダを触るので `just setup` には含めない。native Arch (UEFI + UKI 構成) 専用。

**何が起きる?**
1. `/boot` と起動まわりの `/etc` 設定を `~/.local/state/boot-backup/` に退避
2. 予備の UKI (`arch-linux-fallback.efi`) を有効化
3. Plymouth (起動スプラッシュ) を設定し、`quiet splash` をカーネル引数に追加
4. `mkinitcpio -P` で UKI を再生成
5. rEFInd (グラフィカルな起動メニュー) を ESP に入れ、`system/boot/` の設定とテーマを配置

既存の systemd-boot は消さないので、UEFI の起動選択メニューからいつでも従来どおり起動できる。
元に戻す手順は `scripts/setup/boot.sh` 冒頭のコメントを参照。

**例**

```bash
cd ~/dotfiles
just install
```

---

#### `just doctor`

> 🟢 副作用なし

**いつ使う?**
- 環境構築直後、ちゃんと揃っているか確認したいとき
- 「コマンドが見つからない」エラーを見たとき
- 別マシンと環境差分が無いか調べたいとき

**何が起きる?**
- 副作用ゼロで以下を確認:
  - OS / WSL / ディストリ判定結果
  - zsh がインストール済 + デフォルトシェル化されているか
  - oh-my-zsh / starship の存在
  - コアツール (git/nvim/tmux/fzf/rg/zoxide/bat) の存在
  - オプションツール (eza/fd/atuin/mise/gh) の存在
  - OS別のターミナル (macOS: WezTerm, Arch: kitty)
  - Neovim プラグインのインストール数
  - chezmoi 状態 (pending changes の有無)
- すべて OK なら緑、欠けがあれば赤で表示

**例**

```bash
$ just doctor
==> 環境情報
  OS:     darwin

==> シェル
  ✓ zsh installed: /bin/zsh
  ✓ default shell is zsh
  ✓ oh-my-zsh installed
  ✓ starship installed

==> コアツール
  ✓ git
  ✓ nvim
  ...
```

---

#### `just plugins-update`

> 🟡 限定的な副作用 (Neovim プラグイン更新)

**いつ使う?**
- Neovim プラグイン (lazy.nvim 管理) を一括更新したいとき

**何が起きる?**
- `nvim --headless "+Lazy! sync" +qa` を実行
- 新規プラグインのインストール / 既存プラグインのアップデート

**例**

```bash
just plugins-update
```

---

#### `just darwin-switch` / `just darwin-update` (macOS 専用)

> 🟡 限定的な副作用 (システムパッケージ入れ替え、sudo 要)

**いつ使う?**
- `flake.nix` にパッケージを足した・消したとき → `darwin-switch`
- パッケージを最新版に上げたいとき → `darwin-update`

**何が起きる?**
- `darwin-switch`: `sudo darwin-rebuild switch --flake .#<arch>-darwin` を実行
- `darwin-update`: `nix flake update` で `flake.lock` を更新してから `darwin-switch`
- flake は **git 管理下のファイルしか見ない**。新規ファイルは先に `git add` すること

**例**

```bash
git -C ~/dotfiles add flake.nix
just darwin-switch
just darwin-update && git -C ~/dotfiles diff flake.lock
```

---

#### `just lint`

> 🟢 副作用なし

**いつ使う?**
- `scripts/doctor.sh` を編集した後

**何が起きる?**
- shellcheck で `scripts/doctor.sh` を静的解析
- `.tmpl` ファイルは chezmoi 処理が必要なので対象外

**前提**
- shellcheck がインストール済 (macOS: `nix shell nixpkgs#shellcheck`)

---

#### `just backup`

> 🟡 限定的な副作用 (アーカイブ作成)

**いつ使う?**
- 大きな変更前に現状をスナップショット取りたいとき

**何が起きる?**
- `chezmoi archive` でホーム側の管理対象をすべて tar.gz に固める
- ファイル名: `backup-YYYYMMDD-HHMM.tar.gz` (カレント生成)

---

#### `just status`

> 🟢 副作用なし

**いつ使う?**
- chezmoi 全体の状態をざっと見たいとき

**何が起きる?**
- `chezmoi status` (pending な変更) と `chezmoi managed` (管理対象一覧) を続けて表示

---

### 緊急/トラブル対応系

#### `chezmoi apply --force`

> 🔴 大きな副作用 (ホームディレクトリ書き換え)

**いつ使う?**
- 既存ファイルを上書きしてでも chezmoi の想定状態にしたいとき
- 「壊れた状態をリセットしたい」とき

**何が起きる?**
- 通常 `apply` でスキップされる差分も強制適用
- ホーム側のローカル変更は失われる (取り戻せない場合あり)

**注意**: 実行前に `chezmoi diff` で何が起きるか必ず確認すること。

---

#### `chezmoi forget <ファイルパス>`

> 🟡 限定的な副作用

**いつ使う?**
- ファイルを chezmoi 管理から外したいとき (ファイル自体は残す)

**何が起きる?**
- ソース側 (`~/dotfiles/`) からファイルが消える
- ターゲット側 (`~/.foo`) のファイルは残る (ただの普通のファイルになる)

**例**

```bash
chezmoi forget ~/.gitconfig
```

---

## 状況別チートシート

> 困ったときに「何を叩けばいいか」のクイックリファレンス。

| 状況 | コマンド |
|---|---|
| 新規マシンに導入したい (mac/Ubuntu/WSL) | `sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply reisuta` |
| 新規マシンに導入したい (Arch) | `sudo pacman -S just git chezmoi && git clone <repo> ~/dotfiles && cd ~/dotfiles && just install` |
| 設定変更を確認したい | `chezmoi diff` |
| ホーム側を最新化したい | `chezmoi apply -v` |
| リモートの変更を取り込みたい | `chezmoi update -v` |
| ファイルを編集したい | `chezmoi edit ~/.zshrc` (or 直接 `~/dotfiles/dot_zshrc` を編集) |
| 環境が正しいか確認したい | `just doctor` |
| 利用可能なタスクを思い出したい | `just` |
| Neovim プラグインを更新したい | `just plugins-update` |
| ホーム既存ファイルを管理下に追加 | `chezmoi add ~/.foo` |
| パッケージリスト変更後、再インストール | `just packages` |
| システム設定 (keyd / ufw 等) を反映し直したい | `just keyd` / `just firewall` など該当タスク |
| macOS のパッケージを追加・更新 | `flake.nix` 編集 → `just darwin-switch` / `just darwin-update` |
| 設定が壊れた、リセットしたい | `chezmoi diff` で確認 → `chezmoi apply --force` |

---

## ツール棲み分け

```
┌─ chezmoi ──────────────────────────────────────────────────┐
│ 設定ファイルの配置専任。スクリプトは実行しない。               │
│   sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply reisuta
│ 1コマンドで chezmoi 自身のダウンロード + リポジトリ clone +    │
│ 設定配置まで完了。                                           │
│ 日常コマンド: chezmoi diff / apply / update / edit          │
└─────────────────────────────────────────────────────────────┘
┌─ just ─────────────────────────────────────────────────────┐
│ 命令的なセットアップとメタタスクを担当:                        │
│   - just install      : 初回セットアップ (Arch で便利)         │
│   - just setup        : パッケージ導入 + システム設定 (冪等)   │
│     (packages / shell / keyd / firewall / wsl-conf / browsers) │
│   - just doctor       : 環境健全性チェック                   │
│   - just lint         : シェルスクリプト品質チェック          │
│   - just plugins-update: Neovim プラグイン同期               │
│   - just darwin-switch: flake.nix を macOS に適用            │
│   - just backup       : 現状をスナップショット               │
└─────────────────────────────────────────────────────────────┘
```

---

## ディレクトリ構成

```
~/dotfiles/
├── README.md                     ← このファイル
├── justfile                      ← 非ラッパー系タスク集
├── .chezmoi.toml.tmpl            ← chezmoi 自身の設定 (symlink モード等)
├── .chezmoiignore.tmpl           ← OS 別の除外ルール
├── .gitattributes                ← Linguist 言語検出の上書き
├── flake.nix                     ← macOS パッケージ定義 (nix-darwin)
├── archpkgs.txt                  ← Arch ベースパッケージ
├── archpkgs-gui.txt              ← Arch GUI (WSL では除外)
├── aptpkgs.txt                   ← Ubuntu/Debian ベースパッケージ
│
├── dot_zshrc                     → ~/.zshrc
├── dot_tmux.conf                 → ~/.tmux.conf
├── dot_config/
│   ├── nvim/                     → ~/.config/nvim/
│   ├── kitty/                    → ~/.config/kitty/    (Linux ネイティブのみ)
│   ├── wezterm/                  → ~/.config/wezterm/  (macOS のみ)
│   ├── starship.toml             → ~/.config/starship.toml (Starship プロンプト)
│   └── redshift.conf             → ~/.config/redshift.conf (Linux ネイティブのみ)
├── private_dot_local/bin/
│   ├── executable_win-clip-copy.sh     → ~/.local/bin/win-clip-copy.sh (WSL のみ)
│   ├── executable_claude-code-status   → ~/.local/bin/claude-code-status (Claude Code statusLine)
│   └── executable_tmux-claude-status   → ~/.local/bin/tmux-claude-status (tmux ステータスバー)
│
└── scripts/
    ├── doctor.sh                 ← `just doctor` の実体
    └── setup/                    ← `just setup` 系タスクの実体 (旧 run_once_* スクリプト)
        ├── lib.sh                ← OS / distro / WSL 判定の共通ヘルパ
        └── packages.sh, shell.sh, keyd.sh, firewall.sh, wsl-conf.sh, browsers.sh, boot.sh
system/
└── boot/                         ← `just boot` の素材 (rEFInd 設定 / Catppuccin テーマ)。ホームには配置しない
```

---

## chezmoi の命名規則 (この repo で使うもの)

| プレフィックス | 効果 |
|---|---|
| `dot_<name>` | `~/.<name>` に配置 |
| `private_<name>` | パーミッション 0600 |
| `executable_<name>` | 実行権限を付与 |

組み合わせ可: `private_executable_dot_foo` のように複数プレフィックスを連結できる。

---

## ライセンス

MIT License（[LICENSE](LICENSE)）。設定は自由にコピー・改変して使ってよい。
ただし `vendor/` 配下や `three.min.js` のような同梱のサードパーティ製ファイルは、それぞれ元のライセンスに従う。
