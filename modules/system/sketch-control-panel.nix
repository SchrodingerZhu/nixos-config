# Sketch Control Panel: the system control panel, plus permission-gated
# Wayland computer use, AT-SPI2, virtual camera, and neural voice over MCP.
{ inputs, ... }:
{
  imports = [ inputs.sketch-control-panel.nixosModules.default ];

  services.sketch-control-panel = {
    enable = true;
    virtualCamera.enable = true;
    mcp.users = [ "schrodingerzy" ];
  };
}
