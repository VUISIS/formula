{
  description = "Formula dotnet";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    utils.url = "github:numtide/flake-utils";
    flake-compat = {
      url = "github:edolstra/flake-compat";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, utils, ... }:
    utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        formula = pkgs.callPackage ./formula.nix { };
      in {
        packages.default = formula;
        defaultPackage = formula; # for older Nix versions
      }
    );
}
