# Battery-powered hosts: power policy, battery state, lid, backlight.
{ pkgs, ... }:
{
  # --- Battery / performance policy ----------------------------------------
  # power-profiles-daemon (PPD) integrates with the xdg portal so GNOME/DMS
  # toggles Just Work; conflicts with tuned/TLP so those must NOT be enabled
  # at the same time.
  services.power-profiles-daemon.enable = true;

  # UPower: battery stats over D-Bus. PPD only does perf profiles; DMS's
  # battery widget needs the UPower daemon to see the battery at all.
  services.upower.enable = true;

  # --- Lid ------------------------------------------------------------------
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore"; # docked -> don't sleep
  };

  environment.systemPackages = with pkgs; [
    powertop # `sudo powertop` for one-shot tunables + reporting
    brightnessctl # backlight control from niri keybinds
  ];
}
