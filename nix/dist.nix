# The archives of a release, one for each platform, and their SHA256SUMS.
# The same commit always gives the same bytes, so anyone can build a release
# again and compare.
{
  lib,
  runCommand,
  callPackage,
  go_1_27,
  version,
}:
let
  # No Intel Macs: nixpkgs no longer supports them.
  platforms = [
    {
      goos = "linux";
      goarch = "amd64";
    }
    {
      goos = "linux";
      goarch = "arm64";
    }
    {
      goos = "darwin";
      goarch = "arm64";
    }
  ];
  archive =
    { goos, goarch }:
    let
      package = callPackage ./package.nix { inherit version goos goarch; };
    in
    ''
      # Never publish a binary under another platform's name.
      go version -m ${package}/bin/iron-proxy >info
      grep -q 'GOOS=${goos}$' info
      grep -q 'GOARCH=${goarch}$' info
      tar --create --sort=name --mtime=@1 --owner=0 --group=0 --numeric-owner --mode=755 \
        --directory=${package}/bin iron-proxy |
        gzip -n9 >"$out/iron-proxy-${version}-${goos}-${goarch}.tar.gz"
    '';
in
runCommand "iron-proxy-dist-${version}" { nativeBuildInputs = [ go_1_27 ]; } ''
  mkdir "$out"
  ${lib.concatMapStrings archive platforms}
  cd "$out"
  sha256sum -- *.tar.gz >SHA256SUMS
''
