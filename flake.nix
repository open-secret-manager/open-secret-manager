# SPDX-FileCopyrightText: 2026 Open Secret Manager contributors
# SPDX-License-Identifier: GPL-3.0-only
{
  description = "Open Secret Manager — owner-controlled, peer-to-peer password, passkey, and SSH key manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      mkPackages =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        import ./packaging/nix/packages.nix { inherit pkgs; };
    in
    {
      packages = forAllSystems (
        system:
        let
          osmPkgs = mkPackages system;
        in
        osmPkgs
        // {
          default = osmPkgs.osm-cli;
        }
      );

      apps = forAllSystems (
        system:
        let
          osmPkgs = self.packages.${system};
        in
        {
          default = {
            type = "app";
            program = "${osmPkgs.osm-cli}/bin/osm-cli";
            inherit (osmPkgs.osm-cli) meta;
          };
          osm-cli = {
            type = "app";
            program = "${osmPkgs.osm-cli}/bin/osm-cli";
            inherit (osmPkgs.osm-cli) meta;
          };
          osm-relay = {
            type = "app";
            program = "${osmPkgs.osm-relay}/bin/osm-relay";
            inherit (osmPkgs.osm-relay) meta;
          };
          osm-native-host = {
            type = "app";
            program = "${osmPkgs.osm-native-host}/bin/osm-native-host";
            inherit (osmPkgs.osm-native-host) meta;
          };
        }
      );

      overlays.default = final: _prev: import ./packaging/nix/packages.nix { pkgs = final; };

      nixosModules = {
        osm-relay = import ./packaging/nix/nixos-module-osm-relay.nix self;
        default = self.nixosModules.osm-relay;
      };

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            packages =
              with pkgs;
              [
                cargo
                clippy
                nodejs_24
                pkg-config
                rustc
                rustfmt
              ]
              ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
                gtk3
                libayatana-appindicator
                librsvg
                libsoup_3
                openssl
                webkitgtk_4_1
                xdotool
              ];
          };
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          osmPkgs = self.packages.${system};
          nixosRelayEval =
            pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
              nixos-module-osm-relay =
                let
                  eval = nixpkgs.lib.nixosSystem {
                    inherit system;
                    modules = [
                      self.nixosModules.osm-relay
                      {
                        fileSystems."/" = {
                          device = "/dev/null";
                          fsType = "ext4";
                        };
                        boot.loader.grub.enable = false;
                        system.stateVersion = "25.05";
                        services.osm-relay = {
                          enable = true;
                          publicAddress = "relay.example.org:47830";
                          wsListenAddress = "127.0.0.1:8080";
                          wsTrustProxyHeader = "x-forwarded-for";
                          openFirewall = true;
                        };
                      }
                    ];
                  };
                  unit = eval.config.systemd.services.osm-relay.serviceConfig;
                  ports = eval.config.networking.firewall.allowedTCPPorts;
                in
                assert unit.DynamicUser == true;
                assert unit.StateDirectory == "osm-relay";
                assert unit.StateDirectoryMode == "0700";
                assert unit.ProtectSystem == "strict";
                assert builtins.elem 47830 ports;
                pkgs.runCommand "check-nixos-module-osm-relay" { } ''
                  echo "osm-relay ExecStart: ${unit.ExecStart}" > "$out"
                '';
            };
        in
        {
          inherit (osmPkgs) osm-cli osm-relay osm-native-host;
        }
        // nixosRelayEval
      );
    };
}
