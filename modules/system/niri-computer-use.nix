# Permission-gated Wayland computer use, AT-SPI2 accessibility bus, virtual
# camera, and neural voice over MCP for niri.
{ inputs, ... }:
{
  imports = [ inputs.niri-computer-use.nixosModules.default ];

  services.niri-computer-use = {
    enable = true;
    virtualCamera.enable = true;
    mcp.users = [ "schrodingerzy" ];
  };
}
