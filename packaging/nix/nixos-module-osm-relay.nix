# SPDX-FileCopyrightText: 2026 Open Secret Manager contributors
# SPDX-License-Identifier: GPL-3.0-only
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.osm-relay;

  # Parse trailing `:PORT` from addresses like `[::]:47830` or `0.0.0.0:47830`.
  portMatch = builtins.match ".*:([0-9]+)$" cfg.listenAddress;
  listenPort = if portMatch == null then null else lib.toInt (builtins.head portMatch);

  wsArgs = lib.optionals (cfg.wsListenAddress != null) (
    [
      "--ws-listen"
      cfg.wsListenAddress
    ]
    ++ lib.optionals (cfg.wsTrustProxyHeader != null) [
      "--ws-trust-proxy-header"
      cfg.wsTrustProxyHeader
    ]
    ++ lib.concatMap (origin: [
      "--ws-allow-origin"
      origin
    ]) cfg.wsAllowOrigins
  );

  execArgs =
    wsArgs
    ++ cfg.extraArgs
    ++ [
      "/var/lib/osm-relay"
      cfg.listenAddress
      cfg.publicAddress
    ];
in
{
  options.services.osm-relay = {
    enable = lib.mkEnableOption "Open Secret Manager stateless blind P2P relay (osm-relay)";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.osm-relay;
      defaultText = lib.literalExpression "inputs.open-secret-manager.packages.\${pkgs.stdenv.hostPlatform.system}.osm-relay";
      description = "The osm-relay package to run.";
    };

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "[::]:47830";
      example = "[::]:47830";
      description = "Native TCP bind address for desktop and mobile devices.";
    };

    publicAddress = lib.mkOption {
      type = lib.types.str;
      example = "relay.example.org:47830";
      description = "Public host:port embedded into the generated OSM-RELAY1- code.";
    };

    wsListenAddress = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "127.0.0.1:8080";
      description = ''
        Optional bind address for the browser extension WebSocket adapter
        (`/osm-relay`). Bind to loopback (`127.0.0.1:8080`) behind a TLS reverse
        proxy such as Caddy or Nginx rather than exposing plaintext WS directly.
      '';
    };

    wsTrustProxyHeader = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "x-forwarded-for"
          "fly-client-ip"
        ]
      );
      default = null;
      example = "x-forwarded-for";
      description = "Reverse-proxy client-IP header trusted for per-IP pre-auth rate limiting when `wsListenAddress` is set.";
    };

    wsAllowOrigins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" ];
      description = ''
        Additional browser extension origins allowed by `--ws-listen` beyond the
        built-in published Chrome Web Store ID and `moz-extension://<uuid>`.
        Leave empty in production.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the native TCP relay port parsed from `listenAddress` in the NixOS firewall.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional command-line flags passed to `osm-relay` before positional arguments.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.publicAddress != "";
        message = "services.osm-relay.publicAddress must be set to the reachable host:port.";
      }
      {
        assertion =
          (cfg.wsTrustProxyHeader == null && cfg.wsAllowOrigins == [ ])
          || cfg.wsListenAddress != null;
        message = "services.osm-relay.wsTrustProxyHeader and wsAllowOrigins require wsListenAddress to be set.";
      }
      {
        assertion = (!cfg.openFirewall) || (listenPort != null && listenPort >= 1 && listenPort <= 65535);
        message = "services.osm-relay.openFirewall requires listenAddress to end with a valid `:PORT`.";
      }
    ];

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ listenPort ];

    systemd.services.osm-relay = {
      description = "Open Secret Manager stateless blind P2P relay";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      # Mirrors the hardened systemd unit in docs/reaching-devices.md.
      serviceConfig = {
        ExecStart = "${lib.getExe cfg.package} ${lib.escapeShellArgs execArgs}";
        DynamicUser = true;
        StateDirectory = "osm-relay";
        StateDirectoryMode = "0700";
        Restart = "on-failure";
        RestartSec = "5s";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        CapabilityBoundingSet = "";
      };
    };
  };
}
