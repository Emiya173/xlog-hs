{
  pkgs ? import <nixpkgs> { },
}:

let
  src = pkgs.lib.cleanSourceWith {
    src = ./.;
    filter =
      path: type:
      pkgs.lib.cleanSourceFilter path type
      && !(builtins.elem (builtins.baseNameOf path) [
        "dist-newstyle"
        "vendor"
        "results"
      ]);
  };
  compiled = pkgs.haskellPackages.callPackage ./nix/package.nix {
    inherit src;
    libzstd = pkgs.zstd;
    openssl = pkgs.openssl;
  };
in
pkgs.symlinkJoin {
  name = "xlog-${compiled.version}";
  paths = [ compiled ];
  postBuild = "ln -s xlog-hs $out/bin/xlog";
  passthru.unwrapped = compiled;
  meta = {
    inherit (compiled.meta) description license;
    homepage = "https://github.com/Emiya173/xlog-hs";
    mainProgram = "xlog";
    platforms = pkgs.lib.platforms.linux;
  };
}
