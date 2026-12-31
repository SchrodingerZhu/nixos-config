# Terraria server (TShock), WORKSTATION ONLY.
#
# Friends join through the Cloudflare Tunnel of cloudflared-tunnel.nix: their
# Cloudflare One client sends `address` into the tunnel, and cloudflared
# connects to it from this host. Hosts on the LAN join presheaf:7777 directly.
# Nothing is open to the internet.
#
# The route, the split tunnel and the list of allowed people live in the
# Cloudflare Zero Trust dashboard.
#
# Console: `echo 'help' > /run/terraria.stdin` (group `terraria`); the output
# is in `journalctl -u terraria`.
# First start: join, then type `/setup <code>`. The code is in the journal and
# in /var/lib/terraria/tshock/setup-code.txt.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # nixpkgs takes over again when its version is newer.
  local = pkgs.callPackage ../../packages/tshock/package.nix { };
  package = if lib.versionAtLeast pkgs.tshock.version local.version then pkgs.tshock else local;

  # Directories in the Nix store that hold plugin DLLs.
  plugins = [ ];

  # Not a LAN address: the home network of a friend can use the same range.
  address = "10.77.1.1";
  port = 7777;
  lan = "192.168.0.0/16";

  dataDir = "/var/lib/terraria";
  fifo = config.systemd.sockets.terraria.socketConfig.ListenFIFO;

  # These values replace the ones in the file at each start. Other values that
  # TShock or an administrator writes to the file stay.
  json = pkgs.formats.json { };
  settings = json.generate "tshock-config.json" {
    Settings = {
      MaxSlots = 8;
      RequireLogin = true;
      SpawnProtection = true;
      RegionProtectChests = true;
      # In minutes.
      BackupInterval = 15;
      BackupKeepFor = 24 * 60;
      # Everyone who joins through the tunnel has the same IP address, so a ban
      # must use the account or the UUID.
      DisableDefaultIPBan = true;
      EnableGeoIP = false;
      EnableUPnP = false;
      RestApiEnabled = false;
    };
  };
  # The server keeps the characters: players start new here and cannot bring
  # items from other worlds. TShock resets this file to its defaults, with the
  # characters off, if one setting is missing, so all of them are here.
  characterSettings = json.generate "tshock-sscconfig.json" {
    Settings = {
      Enabled = true;
      ServerSideCharacterSave = 5; # minutes
      LogonDiscardThreshold = 250; # milliseconds
      StartingHealth = 100;
      StartingMana = 20;
      # Copper shortsword, pickaxe and axe.
      StartingInventory =
        map
          (netID: {
            inherit netID;
            prefix = 0;
            stack = 1;
          })
          [
            (-15)
            (-13)
            (-16)
          ];
      WarnPlayersAboutBypassPermission = true;
      KeepPlayerAppearance = false;
    };
  };

  args = [
    "-port"
    (toString port)
    "-configpath"
    "${dataDir}/tshock"
    "-world"
    "${dataDir}/worlds/Terraria.wld"
    # Only for a new world: medium size, Classic difficulty.
    "-autocreate"
    "2"
    "-difficulty"
    "0"
  ]
  ++ lib.optionals (plugins != [ ]) [
    "-additionalplugins"
    (lib.concatStringsSep "," plugins)
  ];

  stop = pkgs.writeShellScript "terraria-stop" ''
    [ -n "''${1:-}" ] || exit 0
    # Saves the world and the characters, then exits.
    echo off > ${fifo}
    ${pkgs.coreutils}/bin/tail --pid="$1" -f /dev/null
  '';
in
{
  users.users.terraria = {
    isSystemUser = true;
    uid = config.ids.uids.terraria;
    group = "terraria";
    home = dataDir;
  };
  users.groups.terraria.gid = config.ids.gids.terraria;
  users.users.schrodingerzy.extraGroups = [ "terraria" ];

  # Worlds, accounts, characters and backups.
  environment.persistence."/persist".directories = [
    {
      directory = dataDir;
      user = "terraria";
      group = "terraria";
      mode = "0750";
    }
  ];

  # Not networking.interfaces.lo: NixOS starts that unit only at boot, so a
  # switch would leave the address out.
  systemd.services.terraria-address = {
    description = "Address of the Terraria server for the Cloudflare Tunnel";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.iproute2}/bin/ip address replace ${address}/32 dev lo";
      ExecStop = "${pkgs.iproute2}/bin/ip address delete ${address}/32 dev lo";
    };
  };

  # cloudflared connects from this host, over `lo`, which the firewall trusts.
  # This keeps every other service of the host off the address.
  networking.nftables.tables.terraria = {
    family = "inet";
    content = ''
      chain input {
        type filter hook input priority filter - 1; policy accept;
        ip daddr ${address} tcp dport ${toString port} accept
        ip daddr ${address} ct state new drop
      }
    '';
  };
  networking.firewall.extraInputRules = ''
    ip saddr ${lan} tcp dport ${toString port} accept
  '';

  systemd.sockets.terraria = {
    bindsTo = [ "terraria.service" ];
    socketConfig = {
      ListenFIFO = "/run/terraria.stdin";
      SocketMode = "0660";
      SocketUser = "terraria";
      SocketGroup = "terraria";
      RemoveOnStop = true;
      FlushPending = true;
    };
  };

  systemd.services.terraria = {
    description = "Terraria server (TShock)";
    wantedBy = [ "multi-user.target" ];
    requires = [ "terraria.socket" ];
    after = [
      "network.target"
      "terraria.socket"
    ];
    unitConfig.RequiresMountsFor = [ dataDir ];

    path = [ pkgs.jq ];
    preStart = ''
      merge() {
        [ -s "$2" ] || echo '{}' > "$2"
        jq -s '.[0] * .[1]' "$2" "$1" > "$2.new"
        mv "$2.new" "$2"
      }
      mkdir -p worlds tshock
      merge ${settings} tshock/config.json
      merge ${characterSettings} tshock/sscconfig.json

      # TShock looks for the SQLite library in the working directory.
      ln -sf ${package}/lib/tshock/bin/libe_sqlite3.so .
    '';

    serviceConfig = {
      User = "terraria";
      Group = "terraria";
      WorkingDirectory = dataDir;
      ExecStart = "${lib.getExe package} ${lib.escapeShellArgs args}";
      ExecStop = "${stop} $MAINPID";
      Restart = "on-failure";
      RestartSec = 10;
      TimeoutStopSec = 90;

      StandardInput = "socket";
      StandardOutput = "journal";
      StandardError = "journal";

      # The server only answers players; it opens no connections itself.
      IPAddressAllow = [
        "localhost"
        address
        lan
      ];
      IPAddressDeny = "any";

      UMask = "0027";
      StateDirectory = "terraria";
      StateDirectoryMode = "0750";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictSUIDSGID = true;
      CapabilityBoundingSet = [ "" ];
    };
  };
}
