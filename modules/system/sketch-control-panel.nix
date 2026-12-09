# Sketch Control Panel (enabled by Sketch): the virtual camera and computer
# use over MCP for this user.
{ ... }:
{
  services.sketch-control-panel = {
    virtualCamera.enable = true;
    mcp.users = [ "schrodingerzy" ];
  };
}
