# Bluetooth address for "groupoid". The Bluetooth chip (WCN7850) has no address
# of its own under Linux: the factory address is in a flash partition that
# Linux has no driver for. Until an address is set, the controller stays
# unconfigured and BlueZ does not see it.
#
# The address is in /persist/secrets/bluetooth-address (one line,
# AA:BB:CC:DD:EE:FF), outside this repository.
{ pkgs, lib, ... }:
let
  addressFile = "/persist/secrets/bluetooth-address";
  setAddress = pkgs.writeShellApplication {
    name = "bluetooth-set-address";
    runtimeInputs = [
      pkgs.bluez
      pkgs.coreutils
    ];
    text = ''
      address=$(tr -d '[:space:]' < ${addressFile})
      # The controller appears some seconds before its firmware is loaded,
      # and it does not accept an address until then.
      for _ in $(seq 30); do
        if btmgmt --index "$1" public-addr "$address" > /dev/null 2>&1; then
          exit 0
        fi
        sleep 0.5
      done
      echo "$1 did not accept the address" >&2
      exit 1
    '';
  };
in
{
  systemd.services."bluetooth-address@" = {
    description = "Set the Bluetooth address of %I";
    unitConfig.ConditionPathExists = addressFile;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe setAddress} %I";
    };
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="bluetooth", ENV{DEVTYPE}=="host", TAG+="systemd", ENV{SYSTEMD_WANTS}+="bluetooth-address@%k.service"
  '';
}
