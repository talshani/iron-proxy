{
  description = "iron-proxy: an egress proxy for untrusted workloads";

  # There is no `inputs` block, and no flake.lock. Dependencies are tack pins:
  # declared in .tack/pins.toml, locked in .tack/pins.lock.json and changed
  # with `tack add`, `tack rm` and `tack update`. See nix/README.md.
  outputs =
    { self, ... }@args:
    let
      # A project that depends on this one can replace a pin, such as nixpkgs,
      # with its own. tack passes the replacements in as `tackOverrides`.
      pins = import ./.tack { overrides = args.tackOverrides or { }; };
      inherit (pins) nixpkgs;
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      published = lib.importJSON ./nix/release.json;
      # What a build from source calls itself: the commit it is built from.
      version = "dev-${self.shortRev or self.dirtyShortRev or "unknown"}";
    in
    {
      packages = forAllSystems (
        pkgs:
        {
          # iron-proxy, built from this source.
          default = pkgs.callPackage ./nix/package.nix { inherit version; };
          # The archives of a release, for every platform. The release
          # workflow builds and publishes these.
          dist = pkgs.callPackage ./nix/dist.nix { inherit (published) version; };
        }
        # iron-proxy as the fork's last release published it: fetched, not
        # built. It is here once there has been a release.
        // lib.optionalAttrs (published.sha256 != { }) {
          release = pkgs.callPackage ./nix/release.nix { };
        }
      );

      # pkgs.iron-proxy, the published binary.
      overlays.default = final: _prev: {
        iron-proxy = final.callPackage ./nix/release.nix { };
      };

      # Builds iron-proxy and runs its unit tests.
      checks = forAllSystems (pkgs: {
        default = pkgs.callPackage ./nix/package.nix {
          inherit version;
          runTests = true;
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.go_1_27
            pkgs.gopls
            pkgs.golangci-lint
            pkgs.govulncheck
          ];
          # Use this Go, and never download another.
          GOTOOLCHAIN = "local";
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);
    };
}
