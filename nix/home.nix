{ pkgs, ... }:

{
  home.username = "reisuta";
  home.homeDirectory = "/home/reisuta";

  # 初回に固定したら基本上げない (HM の互換基準。バージョンではない)
  home.stateVersion = "24.11";

  # Home Manager 自身を home-manager コマンドとして入れる
  programs.home-manager.enable = true;

  # ────────────────────────────────────────────────────────────
  # CLI パッケージ (旧: archpkgs.txt / aptpkgs.txt / Brewfile の CLI 部分)
  # ここに書いた分は全 distro で同一バイナリが入る。
  # → aptpkgs.txt にあった「eza/atuin/mise は apt に無いので cargo/curl で個別導入」
  #   という分岐がまるごと不要になる。
  # ────────────────────────────────────────────────────────────
  home.packages = with pkgs; [
    # CLI ユーティリティ (zshrc / エイリアスで参照)
    fzf
    ripgrep
    fd
    bat
    eza # ← apt には無かった。Nix なら1行
    zoxide
    atuin # ← 同上
    tmux
    neovim

    # バージョン管理 (zshrc で `mise activate zsh`)
    mise # ← 同上。mise は言語ランタイム、Nix は mise 本体を配る。役割は非競合

    # タスクランナー / GitHub CLI / プロンプト
    just
    gh
    starship

    # Nerd Font (kitty / wezterm 用)。fontconfig で自動認識される
    nerd-fonts.monaspace
  ];

  fonts.fontconfig.enable = true;

  # ────────────────────────────────────────────────────────────
  # あえて Nix に入れないもの (system 層 or chezmoi 継続管理)
  #   zsh        : ログインシェルは /etc/passwd = system 層。pacman のまま
  #   base-devel : AUR/makepkg 用の system ツールチェイン。pacman のまま
  #   curl/python: system 標準。重複を避けて pacman のまま
  #
  # dotfile も「入れない」:
  #   zshrc / tmux.conf / starship.toml は chezmoi が symlink 配置している。
  #   ここで programs.zsh/tmux/starship を enable すると設定が二重管理で衝突する。
  #   → Nix はあくまで「バイナリ配布係」に徹し、設定は chezmoi に残す。
  # ────────────────────────────────────────────────────────────
}
