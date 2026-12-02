# Bilibili live-stream management desktop app. Use the native Tauri build: the
# upstream AppImage forces GDK_BACKEND=x11, bypassing niri's Wayland environment
# and producing a blank Xwayland window. Account data already lives under the
# persistent home dataset, so no impermanence entry is needed.
{ inputs, pkgs, lib, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  packages = inputs.bilibili-streamer.packages;
in
{
  # The flake has no aarch64 build.
  home.packages = lib.optional (packages ? ${system}) packages.${system}.default;
}
