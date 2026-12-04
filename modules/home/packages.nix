# Per-user GUI applications. CLI/TUI tools live in modules/system/packages.nix.
#
# Persistence note: these are declared in the flake, so they rebuild into /nix
# (a persistent dataset) on every switch. Any runtime data they create lives
# under $HOME (the safe/home dataset) and survives the ephemeral-root wipe with
# no extra environment.persistence entries.
{ pkgs, lib, osConfig, ... }:
let
  # The workstation runs everything through a ProtonVPN tunnel (modules/system/
  # vpn.nix), which creates a `novpn` group that is policy-routed to the
  # physical link. UDP/voice apps break through the tunnel, so wrap them to
  # launch in that group and go DIRECT. The laptop does NOT import vpn.nix
  # (no novpn group) -> use the plain packages there.
  hasNovpn = osConfig.users.groups ? novpn;

  # Wrap a package so its binary always runs OUTSIDE the VPN: it launches in the
  # `novpn` group via the setuid /run/wrappers/bin/sg. Launch the app normally
  # -- the .desktop entries use bare exec names, so they resolve to these
  # wrappers on PATH. Caveat: deep-link URL args (Exec %u/%U) aren't forwarded
  # through sg; use the `direct <cmd>` helper for those one-offs.
  directWrap =
    pkg: exe:
    let
      runner = pkgs.writeShellScript "${exe}-novpn" ''
        exec /run/wrappers/bin/sg novpn -c "${pkg}/bin/${exe}"
      '';
    in
    pkgs.symlinkJoin {
      name = "${exe}-novpn";
      paths = [ pkg ];
      postBuild = ''
        rm $out/bin/${exe}
        ln -s ${runner} $out/bin/${exe}
      '';
    };

  # Wrap only where the VPN (and thus the novpn group) exists; plain otherwise.
  maybeDirect = pkg: exe: if hasNovpn then directWrap pkg exe else pkg;

  # Electron picks its secret store from XDG_CURRENT_DESKTOP and doesn't know
  # niri, so it would fall back to plaintext storage. Point it at the Secret
  # Service, which KeePassXC provides (modules/home/keepassxc.nix).
  withSecretService =
    pkg:
    pkgs.symlinkJoin {
      name = pkg.pname;
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/${pkg.meta.mainProgram} \
          --add-flags "--password-store=gnome-libsecret"
      '';
      inherit (pkg) meta;
    };
  claude-desktop = withSecretService pkgs.claude-desktop;
  antigravity-hub = withSecretService pkgs.antigravity-hub;
in
{
  # GUI apps are per-user; CLI/TUI tools are system-wide
  # (modules/system/packages.nix) so the guest account gets them too.
  # Some of these have no aarch64 build (spark); keep what the platform has.
  home.packages = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) (with pkgs; [
    chatgpt # ChatGPT desktop client (Linux build from llm-agents.nix).
    claude-desktop # Claude desktop client (llm-agents.nix); Cowork deps in modules/system/claude-desktop.nix.
    antigravity-hub # Google Antigravity desktop app; the `agy` CLI is in modules/system/packages.nix.
    vscode # Insiders isn't packaged in nixpkgs; using stable.
    obs-studio # screen capture via the gnome ScreenCast portal (see xdg.portal)
    (maybeDirect taterclient-ddnet "TaterClient-DDNet") # DDNet -- DIRECT under VPN (UDP breaks tunnelled)
    telegram-desktop
    sone # native Linux desktop client for TIDAL
    (maybeDirect vesktop "vesktop") # Discord -- DIRECT under VPN (voice breaks tunnelled)
    teams-for-linux # Microsoft Teams (official Linux client is discontinued)

    # Office suites: LibreOffice for ODF and the full toolset, ONLYOFFICE for
    # round-tripping OOXML with Microsoft Office users.
    libreoffice
    onlyoffice-desktopeditors

    # Desktop utilities
    cosmic-files
    cosmic-edit
    cosmic-player
    cosmic-reader
    loupe # GNOME image viewer; Noctua is not packaged in our nixpkgs pin.
    cosmic-monitor
  ]);
}
