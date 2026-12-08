# Guest accounts (guest, visitor): ordinary unprivileged logins, each with its
# OWN home.
#
#   * They see exactly the system-level software (environment.systemPackages,
#     programs.*, the niri session) -- NOT schrodingerzy's home-manager
#     packages or dotfiles, which live in that user's profile.
#   * Isolated homes: /home/<name> (mode 0700), and /home/schrodingerzy is 0700,
#     so no user can read another's files. /home is a persistent dataset, so
#     these files survive reboots like everyone else's.
#   * No wheel (no sudo), no networkmanager, no novpn (traffic stays on the
#     VPN where the host runs one), no SSH keys (sshd is key-only -> no remote
#     login). Seat devices (GPU, audio) come from logind ACLs, not groups.
#   * Their own Secret Service (gnome-keyring), started and unlocked at login
#     without a prompt, so that programs can store credentials.
#
# Password: mutableUsers = false, so each hash comes from a persistent file
# (outside the repo). Until it exists the account is locked:
#   mkpasswd -m yescrypt | sudo tee /persist/secrets/<name>.hash >/dev/null
#   sudo chmod 600 /persist/secrets/<name>.hash
{ pkgs, lib, ... }:
let
  # The uids are the same on every host.
  accounts = {
    guest = {
      uid = 1001;
      description = "Guest";
    };
    visitor = {
      uid = 1002;
      description = "Visitor";
    };
  };

  # gnome-keyring, unlocked with a password that the first start generates, so
  # that nobody has to type one. The password file is next to the keyring, so
  # this gives no protection against the account itself; the purpose is a
  # working Secret Service.
  keyring = pkgs.writeShellApplication {
    name = "guest-keyring";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      umask 077
      password="''${XDG_DATA_HOME:-$HOME/.local/share}/keyrings/login.password"
      if [ ! -s "$password" ]; then
        mkdir -p "$(dirname "$password")"
        head -c 32 /dev/urandom | base64 --wrap=0 > "$password"
      fi
      exec ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon \
        --foreground --unlock --components=secrets < "$password"
    '';
  };
in
{
  users.users = lib.mapAttrs (
    name: account:
    account
    // {
      isNormalUser = true;
      homeMode = "700";
      shell = pkgs.fish;
      hashedPasswordFile = "/persist/secrets/${name}.hash";
    }
  ) accounts;

  # Instructions for coding agents run in these accounts. Copied only when
  # absent, so the user may edit or delete the file; remove it to get the
  # current version back.
  systemd.tmpfiles.rules = lib.mapAttrsToList (
    name: _: "C /home/${name}/AGENTS.md 0644 ${name} users - ${./guest-AGENTS.md}"
  ) accounts;

  # Secret Service for these accounts, which have no KeePassXC. The package is
  # used by store path only: in the system profile its D-Bus activation and
  # autostart files would let gnome-keyring take the service name from
  # KeePassXC in schrodingerzy's session.
  systemd.user.services.guest-keyring = {
    description = "Secret Service keyring for the guest accounts";
    wantedBy = [ "default.target" ];
    # "|" makes each line an alternative, so the unit starts for any of them.
    unitConfig.ConditionUser = map (name: "|${name}") (lib.attrNames accounts);
    serviceConfig = {
      Type = "dbus";
      BusName = "org.freedesktop.secrets";
      ExecStart = lib.getExe keyring;
      Restart = "on-failure";
    };
  };
}
