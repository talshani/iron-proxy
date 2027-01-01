# Nix packaging and releases of this fork

How to use the flake is in [docs/nix-flake.md](../docs/nix-flake.md). This is how to
maintain it.

The repository is a Nix flake. Its dependencies are
[tack](https://github.com/manic-systems/tack) pins, declared in
`.tack/pins.toml` and locked in `.tack/pins.lock.json`.

| Command | What it does |
| --- | --- |
| `nix build .#default` | Builds iron-proxy from this source |
| `nix build .#release` | Fetches the binary of the last release, without building. It exists once there has been a release |
| `nix build .#dist` | Builds the release archives: Linux on x86-64 and ARM, macOS on ARM |
| `nix flake check -L` | Builds iron-proxy and runs its unit tests |
| `nix develop` | A shell with Go and its tools |
| `nix fmt` | Formats the Nix files |

Nix sees only files git knows, so `git add` a new file before building. If a
build of several packages runs out of memory, add `--max-jobs 1`.

## Release

On GitHub, run the "Fork release" workflow from `main`, or:

```sh
gh workflow run fork-release.yml -R talshani/iron-proxy -f version=0.69.0-1
```

A version is upstream's version, a dash and this fork's own number. The
workflow tests, builds, commits the hashes to `nix/release.json` on `main`,
tags that commit and publishes. Pull `main` afterwards.

Don't push upstream's tags (`git push --tags`) here: tack would take them for
releases of this fork.

To check where an archive came from:

```sh
gh attestation verify iron-proxy-0.69.0-1-linux-arm64.tar.gz -R talshani/iron-proxy
```

## Keep it up to date

- After merging upstream, if `go.sum` changed, update `vendorHash` in
  `package.nix`: set it to `lib.fakeHash`, build, and copy the hash Nix reports.
- `tack update nixpkgs` moves Go, which brings its security fixes. When
  `go.mod` needs a newer minor version of Go, also change `go_1_27` and
  `buildGo127Module`.
