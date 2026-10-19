{
  description = "Mars xlog decoder with a functional Haskell core";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      package = import ./default.nix { inherit pkgs; };
    in
    {
      packages.${system} = {
        default = package;
        xlog = package;
        xlog-hs = package.unwrapped;
      };
      checks.${system} = {
        xlog = package;
        formatting = pkgs.runCommand "check-xlog-nix-formatting" { } ''
          ${pkgs.nixfmt}/bin/nixfmt --check ${./flake.nix} ${./default.nix} ${./nix/package.nix}
          ${pkgs.shellcheck}/bin/shellcheck ${./scripts/check.sh}
          touch $out
        '';
      };
      devShells.${system}.default = pkgs.haskellPackages.shellFor {
        packages = _: [ package.unwrapped ];
        nativeBuildInputs = [
          pkgs.cabal-install
          pkgs.pkg-config
        ];
      };
      formatter.${system} = pkgs.nixfmt;
    };
}
