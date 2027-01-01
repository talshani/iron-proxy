# iron-proxy as a release of this fork published it: the archive for this
# machine, fetched from GitHub and checked against the sha256 in
# release.json. The release workflow writes that file in the commit it tags,
# so a tag names its own release and main the newest one.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  release = lib.importJSON ./release.json;
  platforms = {
    x86_64-linux = "linux-amd64";
    aarch64-linux = "linux-arm64";
    aarch64-darwin = "darwin-arm64";
  };
  platform = platforms.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation {
  pname = "iron-proxy";
  inherit (release) version;
  src = fetchurl {
    url = "https://github.com/talshani/iron-proxy/releases/download/v${release.version}/iron-proxy-${release.version}-${platform}.tar.gz";
    sha256 = release.sha256.${platform};
  };
  # The archive holds one file, iron-proxy, and no directory.
  sourceRoot = ".";
  # The binary is used as it was released.
  dontBuild = true;
  dontFixup = true;
  installPhase = ''
    install -Dm755 iron-proxy $out/bin/iron-proxy
  '';
  meta = {
    description = "Egress proxy for untrusted workloads";
    homepage = "https://github.com/talshani/iron-proxy";
    license = lib.licenses.asl20;
    mainProgram = "iron-proxy";
    platforms = lib.attrNames platforms;
  };
}
