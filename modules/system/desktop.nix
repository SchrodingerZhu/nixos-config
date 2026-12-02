# Desktop shared by every host: niri + DankMaterialShell, DankGreeter, fcitx5,
# portals, PipeWire, Bluetooth, podman.
{ inputs, pkgs, lib, ... }:
{
  imports = [
    inputs.niri.nixosModules.niri
    inputs.dms.nixosModules.dank-material-shell
  ];

  nixpkgs.overlays = [
    inputs.niri.overlays.niri
    inputs.vicinae.overlays.default
    # claude-code / claude-desktop / codex / chatgpt from numtide/llm-agents.nix (cached).
    # Taken from its packages output, not overlays.shared-nixpkgs, so the
    # binaries match what numtide's CI pushed to cache.numtide.com.
    (final: prev: {
      inherit (inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system})
        claude-code
        claude-desktop
        codex
        chatgpt
        ;
    })
  ];

  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  # CJK input method (fcitx5 + Chinese), Wayland frontend for niri.
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        qt6Packages.fcitx5-chinese-addons
        fcitx5-gtk
        qt6Packages.fcitx5-configtool
        fcitx5-rime # Rime engine (configure schemas in ~/.local/share/fcitx5/rime)
      ];
    };
  };

  # --- niri at the system level so DankGreeter can see it (latest from flake) ---
  programs.niri.enable = true;
  programs.niri.package = pkgs.niri-unstable;

  # DankGreeter (in-tree nixpkgs module) running under niri.
  services.displayManager.dux-greeter = {
    enable = true;
    compositor.name = "niri";

    # The greeter's DEFAULT generated niri config emits a `debug {
    # keep-max-bpc-unchanged }` node that niri-unstable (our package) rejects,
    # which crash-loops greetd and drops you into a broken bare compositor with
    # no login UI. Supplying our own config makes the greeter asset take its
    # custom-config branch (which omits that node); it still appends the
    # quickshell-greeter spawn line itself. This is upstream's default config
    # verbatim, minus the offending debug block.
    compositor.customConfig = ''
      hotkey-overlay {
          skip-at-startup
      }

      environment {
          DMS_RUN_GREETER "1"
      }

      gestures {
         hot-corners {
           off
         }
      }

      layout {
        background-color "#000000"
      }
    '';
  };

  # Use DMS's built-in polkit agent; disable niri-flake's to avoid a conflict.
  systemd.user.services.niri-flake-polkit.enable = false;

  # niri-flake unconditionally sets `services.gnome.gnome-keyring.enable = true`
  # whenever `programs.niri.enable` is on. We use KeePassXC as the secret store
  # and SSH agent, so force the whole thing off. Disabling this one option drops:
  # the gnome-keyring package, its org.freedesktop.secrets / org.gnome.keyring
  # D-Bus services, the Secret xdg-portal, the cap_ipc_lock setcap wrapper, and
  # the PAM `login` hook that spawns `gnome-keyring-daemon --login` at session start.
  services.gnome.gnome-keyring.enable = lib.mkForce false;

  # --- Graphics + Wayland portals ---
  hardware.graphics.enable = true;
  xdg.portal = {
    enable = true;
    # gtk: file chooser, settings, app-chooser.
    # gnome: ScreenCast + Screenshot (PipeWire) — required for screen capture
    # under niri (e.g. OBS). niri-flake also pulls in xdg-desktop-portal-gnome;
    # it is listed explicitly here so the routing below is self-contained.
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-gnome
    ];
    config.common = {
      default = [ "gtk" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "gnome" ];
    };
  };

  # --- Audio: PipeWire ---
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
    pulse.enable = true;
  };

  # --- Bluetooth ---
  hardware.bluetooth.enable = true;

  # --- Containers: rootless podman as the distrobox backend ---
  # Images/containers go to ~/.local/share/containers (safe/home) -> persist.
  virtualisation.podman.enable = true;
}
