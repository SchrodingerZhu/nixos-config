# Networking: NetworkManager and the out-of-tree cluster hosts file.
#
#   * The live Wi-Fi profile is copied into /persist/etc/NetworkManager/
#     system-connections during install (persisted in impermanence.nix).
#   * Cluster LAN addresses live in /persist/secrets/hosts (mode 0600, NOT in
#     git and NOT in /nix/store). At activation time and whenever that file
#     changes, we merge NixOS's localhost/self entries with it into /etc/hosts
#     (0644 root:root) and reload the local dnsmasq instances.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  secretHosts = "/persist/secrets/hosts";
  baseHosts = config.environment.etc.hosts.source;

  updateHosts = pkgs.writeShellScript "update-etc-hosts" ''
    set -euo pipefail
    tmp=$(${pkgs.coreutils}/bin/mktemp /etc/.hosts.XXXXXX)
    trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
    ${pkgs.coreutils}/bin/cat ${baseHosts} > "$tmp"
    if [ -f ${secretHosts} ]; then
      printf '\n' >> "$tmp"
      ${pkgs.coreutils}/bin/cat ${secretHosts} >> "$tmp"
    fi
    ${pkgs.coreutils}/bin/chmod 0644 "$tmp"
    ${pkgs.coreutils}/bin/chown 0:0 "$tmp"
    if [ -L /etc/hosts ] || ! ${pkgs.diffutils}/bin/cmp -s "$tmp" /etc/hosts; then
      ${pkgs.coreutils}/bin/mv -f "$tmp" /etc/hosts
      if [ -d /run/systemd/system ]; then
        ${config.systemd.package}/bin/systemctl reload --no-block \
          dnsmasq.service dnsmasq-direct.service 2>/dev/null || true
      fi
    fi
  '';
in
{
  networking.networkmanager.enable = true;

  environment.etc.hosts.enable = false;

  system.activationScripts.hosts = lib.stringAfter [ "etc" ] ''
    ${updateHosts}
  '';

  systemd.services.secret-hosts = {
    description = "Merge /persist/secrets/hosts into /etc/hosts";
    unitConfig = {
      DefaultDependencies = false;
      RequiresMountsFor = [ "/persist" ];
    };
    after = [ "local-fs.target" ];
    before = [
      "sysinit.target"
      "network-pre.target"
      "nss-lookup.target"
    ];
    wantedBy = [ "sysinit.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = updateHosts;
    };
  };

  systemd.paths.secret-hosts = {
    description = "Watch /persist/secrets/hosts for changes";
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = secretHosts;
  };
}
