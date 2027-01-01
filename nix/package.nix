# iron-proxy, built from source. `goos` and `goarch` cross-compile it: it
# uses no cgo, so Go needs no other toolchain for that.
{
  lib,
  buildGo127Module,
  go_1_27,
  version,
  goos ? go_1_27.GOOS,
  goarch ? go_1_27.GOARCH,
  runTests ? false,
}:
(buildGo127Module {
  pname = "iron-proxy";
  inherit version;

  # Everything but what has no part in the build, so that changing it, such
  # as release.json during a release, leaves the binary the same.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.difference (lib.fileset.gitTracked ../.) (
      lib.fileset.unions [
        ./.
        ../flake.nix
        ../.tack
        ../.github
        ../docs
      ]
    );
  };

  # When go.sum changes, set this to lib.fakeHash, build, and copy the hash
  # Nix reports.
  vendorHash = "sha256-rh0zQpUJrclpRJjsQrvRwBdATPxBiYiF3eYs4LDnc0U=";
  # A name without the version, so the modules are not downloaded again for
  # every commit.
  overrideModAttrs = _: _: { name = "iron-proxy-go-modules"; };

  subPackages = [ "cmd/iron-proxy" ];
  env.CGO_ENABLED = 0;
  ldflags = [
    "-s"
    "-w"
    "-X github.com/ironsh/iron-proxy/internal/version.Version=${version}"
  ];

  doCheck = runTests;
  checkPhase = ''
    runHook preCheck
    go test ./cmd/... ./internal/...
    runHook postCheck
  '';

  # Go puts what it cross-compiles in a directory named for the platform.
  postInstall = ''
    if [ -d "$out/bin/${goos}_${goarch}" ]; then
      mv "$out/bin/${goos}_${goarch}"/* "$out/bin/"
      rmdir "$out/bin/${goos}_${goarch}"
    fi
  '';
  # The linker already dropped the symbols, and signed the macOS binaries.
  dontStrip = true;

  meta = {
    description = "Egress proxy for untrusted workloads";
    homepage = "https://github.com/talshani/iron-proxy";
    license = lib.licenses.asl20;
    mainProgram = "iron-proxy";
  };
}).overrideAttrs
  (prev: {
    # buildGoModule builds for the platform of its stdenv, and overrides any
    # other in `env`, so it is set here.
    env = prev.env // {
      GOOS = goos;
      GOARCH = goarch;
    };
  })
