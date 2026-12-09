# home-manager config for schrodingerzy, on top of the Sketch home (niri,
# DMS, vicinae, WezTerm, fish, direnv, eye-break).
{ inputs, ... }:
{
  imports = [
    inputs.zen-browser.homeModules.twilight

    ./niri.nix
    ./bilibili-streamer.nix
    ./packages.nix
    ./browser.nix
    ./keepassxc.nix
    ./ssh.nix
  ];

  home.stateVersion = "25.11";
}
