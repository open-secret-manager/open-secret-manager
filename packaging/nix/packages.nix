# SPDX-FileCopyrightText: 2026 Open Secret Manager contributors
# SPDX-License-Identifier: GPL-3.0-only
{ pkgs }:
let
  inherit (pkgs) lib rustPlatform;

  # Include only the workspace manifests and crates needed to build the shared
  # Rust binaries so Nix store copies stay small and reproducible.
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../Cargo.toml
      ../../Cargo.lock
      ../../LICENSE
      ../../crates
      ../../apps/native-host
    ];
  };

  commonMeta = {
    homepage = "https://github.com/open-secret-manager/open-secret-manager";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.unix;
  };
in
{
  osm-cli = rustPlatform.buildRustPackage {
    pname = "osm-cli";
    version = "0.2.0";
    inherit src;

    cargoLock.lockFile = ../../Cargo.lock;

    cargoBuildFlags = [
      "-p"
      "osm-cli"
      "--bin"
      "osm-cli"
    ];
    cargoTestFlags = [
      "-p"
      "osm-cli"
    ];

    nativeBuildInputs = [
      pkgs.installShellFiles
      pkgs.pkg-config
    ];
    buildInputs = [ pkgs.sqlite ];

    postInstall = lib.optionalString (pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform) ''
      installShellCompletion --cmd osm-cli \
        --bash <($out/bin/osm-cli completions bash) \
        --zsh <($out/bin/osm-cli completions zsh) \
        --fish <($out/bin/osm-cli completions fish)
    '';

    meta = commonMeta // {
      description = "Read-only CLI and osm:// secret-env runner for Open Secret Manager vaults";
      mainProgram = "osm-cli";
    };
  };

  osm-relay = rustPlatform.buildRustPackage {
    pname = "osm-relay";
    version = "0.9.0";
    inherit src;

    cargoLock.lockFile = ../../Cargo.lock;

    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.sqlite ];

    cargoBuildFlags = [
      "-p"
      "osm-vault-peer"
      "--features"
      "relay-ws"
      "--bin"
      "osm-relay"
    ];

    # Full `osm-vault-peer` tests open local sockets/TLS fixtures; verify the
    # compiled relay binary executes and prints its CLI usage string instead.
    doCheck = false;
    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      usage="$("$out/bin/osm-relay" 2>&1 || true)"
      case "$usage" in
        *"usage: osm-relay"*"--ws-listen"*) ;;
        *)
          echo "unexpected osm-relay usage output: $usage" >&2
          exit 1
          ;;
      esac
      runHook postInstallCheck
    '';

    meta = commonMeta // {
      description = "Stateless blind TCP/WebSocket relay for Open Secret Manager peer-to-peer sync";
      mainProgram = "osm-relay";
    };
  };

  osm-native-host = rustPlatform.buildRustPackage {
    pname = "osm-native-host";
    version = "0.9.0";
    inherit src;

    cargoLock.lockFile = ../../Cargo.lock;

    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.sqlite ];

    cargoBuildFlags = [
      "-p"
      "osm-native-host"
      "--bin"
      "osm-native-host"
    ];
    cargoTestFlags = [
      "-p"
      "osm-native-host"
    ];

    meta = commonMeta // {
      description = "Browser native-messaging host bridge for Open Secret Manager";
      mainProgram = "osm-native-host";
    };
  };
}
