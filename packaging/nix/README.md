# Nix & NixOS packaging

This directory and the repository root [`flake.nix`](../../flake.nix) provide
reproducible Nix builds for Open Secret Manager's Rust CLI, self-hosted blind
relay, and native messaging host, plus a hardened NixOS module for running
`osm-relay`.

## Packages & `nix run`

Run directly from a signed tag or commit (recommended for supply-chain
verification):

```sh
# Read-only vault CLI and `osm://` secret-env runner (with bash/zsh/fish completions)
nix run github:open-secret-manager/open-secret-manager/desktop-v0.9.0#osm-cli -- --version

# Stateless blind TCP + WebSocket relay (compiled with `--features relay-ws`)
nix run github:open-secret-manager/open-secret-manager/desktop-v0.9.0#osm-relay -- /var/lib/osm-relay '[::]:47830' relay.example.org:47830

# Browser native-messaging host bridge
nix build github:open-secret-manager/open-secret-manager/desktop-v0.9.0#osm-native-host
```

Contributor development shell (Rust, Node 24, and Linux desktop GTK/WebKitGTK
build libraries on Linux):

```sh
nix develop
```

> **Desktop GUI note:** The Tauri desktop application (`apps/desktop`) uses a
> separate Cargo lockfile (`apps/desktop/src-tauri/Cargo.lock`) plus npm
> (`apps/desktop/package-lock.json`) and WebKitGTK 4.1 bundling. For Linux
> desktop installs, use the published `.deb`/`.AppImage` packages, the offline
> Flatpak manifest ([`packaging/flatpak/`](../flatpak/README.md)), or the AUR
> templates ([`packaging/aur/`](../aur/README.md)). Community PRs adding a
> verified Nix Tauri desktop derivation are welcome.

## NixOS `services.osm-relay` module

Add the flake to your NixOS configuration inputs and import
`nixosModules.osm-relay`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    open-secret-manager.url = "github:open-secret-manager/open-secret-manager/desktop-v0.9.0";
  };

  outputs = { nixpkgs, open-secret-manager, ... }: {
    nixosConfigurations.relay-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        open-secret-manager.nixosModules.osm-relay
        ({ ... }: {
          services.osm-relay = {
            enable = true;
            listenAddress = "[::]:47830";
            publicAddress = "relay.example.org:47830";
            # Optional: enable browser extension WebSocket bridge behind Caddy/Nginx.
            wsListenAddress = "127.0.0.1:8080";
            wsTrustProxyHeader = "x-forwarded-for";
            openFirewall = true;
          };

          # Example Caddy reverse proxy for `wss://relay.example.org/osm-relay`:
          services.caddy = {
            enable = true;
            virtualHosts."relay.example.org".extraConfig = ''
              handle /osm-relay {
                reverse_proxy 127.0.0.1:8080 {
                  flush_interval -1
                }
              }
            '';
          };
          networking.firewall.allowedTCPPorts = [ 80 443 ];
        })
      ];
    };
  };
}
```

On first start, read the generated `OSM-RELAY1-...` code from the systemd
journal (treat it as a secret):

```sh
journalctl -u osm-relay -n 20 --no-pager
```

To print the existing code later without restarting the service, or to rotate
the relay token, see [`docs/reaching-devices.md`](../../docs/reaching-devices.md)
and [`packaging/relay/README.md`](../relay/README.md).

### Hardening included in the NixOS module

The systemd unit mirrors [`docs/reaching-devices.md`](../../docs/reaching-devices.md):
`DynamicUser = true`, `StateDirectory = "osm-relay"` (`0700`),
`ProtectSystem = "strict"`, `ProtectHome = true`, `NoNewPrivileges = true`,
`PrivateTmp = true`, `ProtectKernelTunables = true`,
`ProtectKernelModules = true`, `ProtectControlGroups = true`,
`CapabilityBoundingSet = ""`, and restricted address families
(`AF_INET`, `AF_INET6`, `AF_UNIX`).

## Verification and lockfile updates

- **Verify the source tag before pinning** (matching [`docs/release.md`](../../docs/release.md)):
  ```sh
  git fetch --tags origin
  git tag -v desktop-v0.9.0
  ```
- **Update `flake.lock`:**
  ```sh
  nix flake update
  nix flake check
  ```
- **Cargo lockfile sync:** `packaging/nix/packages.nix` reads `Cargo.lock`
  directly via `cargoLock.lockFile`, so routine Rust dependency updates in
  `Cargo.lock` require no manual FOD hash edits.
