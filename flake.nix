{
  description = "radiance-nix: the Radiance C++/HIP LLM inference server (codeberg.org/StillDeadcode/radiance) for the R9700 (gfx1201), built against TheRock ROCm SDK";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    therock-sdk = {
      url = "github:ewtodd/therock-sdk-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    radiance-src = {
      url = "git+https://codeberg.org/StillDeadcode/radiance?rev=63965a4e2c146b131a54d2e28e8e4b3ab8fabc86&shallow=1";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      therock-sdk,
      radiance-src,
    }:
    let
      system = "x86_64-linux";
      # Callers (the NixOS host) pass their own pkgs through `lib.mkRadiance` so there is one nixpkgs;
      # the standalone instance below allows the unfree AMD SDK.
      mkRadiance =
        {
          pkgs,
          gpuTargets ? [ "gfx1201" ],
          # Patches applied to the upstream source (-p1).
          patches ? [ ],
        }:
        let
          rocmSdk = therock-sdk.lib.${system}.mkRocmSdk {
            inherit pkgs;
            family = "gfx120X-all";
          };
          rocmSdkCc = therock-sdk.lib.${system}.mkRocmSdkCc { inherit pkgs rocmSdk; };
        in
        pkgs.callPackage ./nix/package.nix {
          inherit rocmSdk rocmSdkCc gpuTargets patches;
          src = radiance-src;
          srcRev = "63965a4e2c146b131a54d2e28e8e4b3ab8fabc86";
          version = "2.6.0";
        };

      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      radiance = mkRadiance { inherit pkgs; };
    in
    {
      lib.${system} = { inherit mkRadiance; };

      packages.${system} = {
        default = radiance;
        inherit radiance;
      };

      devShells.${system}.default = pkgs.mkShell {
        inputsFrom = [ radiance ];
        shellHook = ''
          export ROCM_PATH=${radiance.passthru.rocmSdk}
          export LD_LIBRARY_PATH=${radiance.passthru.rocmSdk}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
          export PATH=${radiance}/bin:${radiance.passthru.rocmSdk}/bin:$PATH
        '';
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
