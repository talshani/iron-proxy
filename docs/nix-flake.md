# Using iron-proxy with Nix

This fork is a Nix flake. This guide is for using it. To change the packaging
or make a release, see [nix/README.md](../nix/README.md).

## What the flake provides

| Output | What it is |
| --- | --- |
| `packages.<system>.release` | The binary of this fork's last release, fetched and checked against its hash. Nothing is compiled |
| `packages.<system>.default` | iron-proxy, built from source |
| `overlays.default` | Adds the released binary to nixpkgs as `pkgs.iron-proxy` |
| `devShells.<system>.default` | Go and the tools to work on iron-proxy |

The systems are `x86_64-linux`, `aarch64-linux` and `aarch64-darwin`.

`release` and the overlay work only once this fork has made a release. Until
then, use `default`. Builds from source report a version such as `dev-86d9a2f`.

## Try it

```sh
nix run github:talshani/iron-proxy#release -- --version
```

To see it allow one host and block the rest, make a CA:

```sh
mkdir -p certs
nix run github:talshani/iron-proxy#release -- generate-ca -outdir certs
```

Save this as `proxy.yaml`:

```yaml
dns:
  enabled: false
proxy:
  http_listen: "127.0.0.1:8080"
  https_listen: "127.0.0.1:8443"
  tunnel_listen: "127.0.0.1:3128"
metrics:
  listen: "127.0.0.1:9090" # the default is every interface
tls:
  ca_cert: "certs/ca.crt"
  ca_key: "certs/ca.key"
transforms:
  - name: allowlist # without this, every host is allowed
    config:
      rules:
        - host: "example.com"
          ports: [443]
```

Start the proxy:

```sh
nix run github:talshani/iron-proxy#release -- -config proxy.yaml
```

In another terminal, the first request succeeds and the second is refused:

```sh
curl --proxy http://127.0.0.1:3128 --cacert certs/ca.crt https://example.com
curl --proxy http://127.0.0.1:3128 --cacert certs/ca.crt https://example.org
```

The [README](../README.md) covers the rest of the configuration, including
secrets.

## Install it

```sh
nix profile install github:talshani/iron-proxy#release
```

## Add it to a project

### With tack

```sh
tack add iron-proxy github:talshani/iron-proxy --tag 'v{version}' --follows nixpkgs
```

`--tag` follows this fork's releases. `--follows nixpkgs` makes iron-proxy use
your project's `nixpkgs` pin; leave it out if you have none. For `default`,
that nixpkgs must have Go 1.27.

Then, in `flake.nix`:

```nix
{
  outputs =
    { self, ... }@args:
    let
      pins = import ./.tack { overrides = args.tackOverrides or { }; };
      system = "x86_64-linux";
      pkgs = pins.nixpkgs.legacyPackages.${system};
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [ pins.iron-proxy.packages.${system}.release ];
      };
    };
}
```

`tack update iron-proxy` moves it to the newest release.

### With flake inputs

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.iron-proxy.url = "github:talshani/iron-proxy/v0.69.0-1"; # a release's tag

  outputs =
    { nixpkgs, iron-proxy, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [ iron-proxy.packages.${system}.release ];
      };
    };
}
```

`inputs.iron-proxy.inputs.nixpkgs.follows` does nothing here, because the
flake's own nixpkgs is a tack pin and not an input. Use the overlay to get
iron-proxy packaged with your nixpkgs.

## Run it as a NixOS service

The flake has no NixOS module. This one is enough for most uses. It needs
`iron-proxy.overlays.default` in `nixpkgs.overlays`.

```nix
{ lib, pkgs, ... }:
{
  systemd.services.iron-proxy = {
    description = "iron-proxy";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.iron-proxy} -config ${./proxy.yaml}";
      LoadCredential = [
        "ca.crt:/var/lib/iron-proxy-ca/ca.crt"
        "ca.key:/var/lib/iron-proxy-ca/ca.key"
      ];
      EnvironmentFile = "/var/lib/iron-proxy-ca/secrets.env";
      DynamicUser = true;
      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ]; # for ports below 1024
      Restart = "on-failure";
    };
  };
}
```

In its `proxy.yaml`, give the CA's paths as systemd provides them:

```yaml
tls:
  ca_cert: "/run/credentials/iron-proxy.service/ca.crt"
  ca_key: "/run/credentials/iron-proxy.service/ca.key"
```

Create `/var/lib/iron-proxy-ca` yourself, readable only by root, with the CA
from `generate-ca` and the secrets as `NAME=value` lines.

**Keep secrets out of the Nix store.** Everyone on the machine can read it, and
`proxy.yaml` above is copied into it. Refer to secrets there by name, as in
`source: { type: env, var: OPENAI_API_KEY }`, and never put the CA key or a
real secret in a Nix file.

The service doesn't force any traffic through the proxy. Block the workload's
direct way out too, as the README's "Routing traffic to the proxy" describes.

## Problems

- **`release` is missing, or `pkgs.iron-proxy` fails with a missing attribute:**
  the version you pinned is from before the fork's first release. Use `default`,
  or update the pin.
- **Building `default` runs out of memory:** add `--cores 2`.
- **Clients reject the certificate:** they must trust `ca.crt`. Many tools have
  their own setting for it, such as `--cacert`, `SSL_CERT_FILE` or
  `NODE_EXTRA_CA_CERTS`.
