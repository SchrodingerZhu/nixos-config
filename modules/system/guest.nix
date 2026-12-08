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
}
