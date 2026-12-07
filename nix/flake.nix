{
  # ハイブリッド構成 (案B):
  #   - chezmoi: dotfile 配置 + system 層スクリプト (keyd / ufw / シェル切替 / ブラウザ) を継続
  #   - Nix (Home Manager): CLI パッケージだけを distro 非依存で一元管理
  #
  # 適用:  nix run home-manager/master -- switch --flake ~/Repos/dotfiles/nix#reisuta
  # 以降:  home-manager switch --flake ~/Repos/dotfiles/nix#reisuta
  #
  # サブ NixOS を立てたら、この home.nix を NixOS の
  # home-manager.users.reisuta = import ./home.nix; でそのまま再利用できる。
  description = "reisuta home (hybrid: chezmoi=system/GUI, Nix=CLI)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux"; # Arch native / WSL Arch 用。mac を足すときは aarch64-darwin を別途
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      homeConfigurations."reisuta" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
      };
    };
}
