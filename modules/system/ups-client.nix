# NUT netclient — manifold as a SECONDARY of the workstation's upsd
# (ups-server.nix). When the APC UPS on the workstation reports a sustained
# outage (or low battery), the primary raises FSD and upsmon here runs
# SHUTDOWNCMD (`shutdown now`) immediately. Deliberate: manifold powers off
# with the rest of the fleet even though it has its own battery.
#
# Caveats:
#   * `presheaf` resolves through /etc/hosts (from /persist/secrets/hosts);
#     reserve the workstation's DHCP lease on the router, or upsmon logs
#     "UPS unavailable" and never shuts down.
#   * A suspended laptop receives nothing; FSD only reaches it while awake.
#
# Secret: /persist/secrets/nut-remote.pass (NOT in git) — same password as
# the upsmon_remote user on the workstation.
{ ... }:
{
  power.ups = {
    enable = true;
    mode = "netclient";
    upsmon.monitor.apc = {
      system = "apc@presheaf";
      user = "upsmon_remote";
      passwordFile = "/persist/secrets/nut-remote.pass";
      type = "secondary";
    };
  };
}
