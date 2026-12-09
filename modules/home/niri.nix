# niri additions to the Sketch bindings: KeePassXC at startup, Zen on Mod+B,
# and brightness keys that also step the LG UltraFine monitors.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  brightnessStepAll = pkgs.writeShellApplication {
    name = "brightness-step-all";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
      pkgs.util-linux
      pkgs.lg-brightness
    ];
    text = ''
      case "''${1:-}" in
        up) delta="5%+"; lg_action=inc ;;
        down) delta="5%-"; lg_action=dec ;;
        *) echo "Usage: brightness-step-all up|down" >&2; exit 2 ;;
      esac

      exec 9>"$XDG_RUNTIME_DIR/brightness-step.lock"
      flock 9

      brightnessctl -m -l -c backlight | cut -d, -f1 | while read -r dev; do
        brightnessctl -e4 -d "$dev" set "$delta" >/dev/null
      done

      for device in /sys/bus/usb/devices/*; do
        [[ -r "$device/idVendor" && -r "$device/idProduct" ]] || continue
        [[ $(< "$device/idVendor") == 043e ]] || continue
        case "$(< "$device/idProduct")" in
          9a40|9a63|9a70)
            lg-brightness "$lg_action" 5
            break
            ;;
        esac
      done
    '';
  };
in
{
  programs.niri.settings = {
    spawn-at-startup = lib.mkBefore [
      { command = [ "keepassxc" ]; } # SSH agent + secret store
    ];

    binds = with config.lib.niri.actions; {
      "Mod+B".action = spawn "zen-twilight";
      "XF86MonBrightnessUp".action = lib.mkForce (spawn "${brightnessStepAll}/bin/brightness-step-all" "up");
      "XF86MonBrightnessDown".action = lib.mkForce (spawn "${brightnessStepAll}/bin/brightness-step-all" "down");
    };
  };
}
