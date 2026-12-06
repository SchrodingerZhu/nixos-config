# Keep "groupoid" awake whenever external power is connected.
# Holds a logind block inhibitor on sleep and idle while systemd-ac-power
# reports external power, and releases it when running on battery.
# Also keeps the display subsystem and controller out of runtime suspend so
# DPMS-off does not collapse their power domain.
{ pkgs, lib, ... }:
let
  syncAcInhibit = pkgs.writeShellApplication {
    name = "ac-sleep-inhibit-sync";
    runtimeInputs = [ pkgs.systemd ];
    text = ''
      if systemd-ac-power; then
        systemctl start --no-block ac-sleep-inhibit.service
      else
        systemctl stop --no-block ac-sleep-inhibit.service
      fi
    '';
  };
in
{
  systemd.services.ac-sleep-inhibit = {
    description = "Block system sleep while on external power";
    after = [ "systemd-logind.service" ];
    requires = [ "systemd-logind.service" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionACPower = true;
    serviceConfig = {
      ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=sleep:idle --who=ac-sleep-inhibit --why=\"External power connected\" --mode=block ${pkgs.coreutils}/bin/sleep infinity";
      Restart = "on-failure";
    };
  };

  systemd.services.ac-sleep-inhibit-sync = {
    description = "Sync AC sleep inhibitor with external power state";
    after = [ "systemd-logind.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe syncAcInhibit;
    };
  };

  systemd.tmpfiles.rules = [
    "w- /sys/devices/platform/soc@0/ae00000.display-subsystem/power/control - - - - on"
    "w- /sys/devices/platform/soc@0/ae00000.display-subsystem/ae01000.display-controller/power/control - - - - on"
  ];

  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="power_supply", ENV{POWER_SUPPLY_TYPE}!="Battery", TAG+="systemd", ENV{SYSTEMD_WANTS}+="ac-sleep-inhibit-sync.service"
    ACTION=="add|change", SUBSYSTEM=="platform", KERNEL=="ae00000.display-subsystem|ae01000.display-controller", TEST=="power/control", ATTR{power/control}="on"
  '';
}
