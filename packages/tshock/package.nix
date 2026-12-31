# TShock for Terraria 1.4.6.2, the version that Steam ships. This is the
# nixpkgs package, set to upstream pull request 3331 (Terraria 1.4.6 support),
# plus the fix of pull request 3337. No TShock release supports 1.4.6 yet;
# modules/system/terraria.nix takes the nixpkgs package again when it is newer.
#
# deps.json: build the `fetch-deps` attribute of this package, then run the
# result with the path of deps.json.
{
  lib,
  fetchFromGitHub,
  fetchpatch2,
  buildDotnetModule,
  dotnet-sdk_9,
  dotnet-runtime_9,
}:
buildDotnetModule {
  pname = "tshock";
  version = "6.2.1-unstable-2026-12-12";

  src = fetchFromGitHub {
    owner = "Pryaxis";
    repo = "TShock";
    rev = "82a78ac489601848dd6e81dc4e8f290f7ca75973";
    hash = "sha256-gzxsmGdfbPa3voN8M2rQYw0RioLgV77MOQJpon7Y/iU=";
    fetchSubmodules = true;
  };

  patches = [
    # Without this, a connection that is reset during a read can block the
    # server loop, and no new player can join.
    (fetchpatch2 {
      url = "https://github.com/Pryaxis/TShock/commit/c68bfb86be18e162253f1c21793a385bb9dc839e.patch?full_index=1";
      hash = "sha256-Z+2FTiQIi9ETz1Js0r4WTkjlOV4PrwTAXzKNLLvDRpo=";
    })
  ];

  # The file has CRLF line endings; the patch does not.
  prePatch = ''
    sed -i 's/\r$//' TShockAPI/Sockets/LinuxTcpSocket.cs
  '';

  dotnet-sdk = dotnet-sdk_9;
  dotnet-runtime = dotnet-runtime_9;
  executables = [ "TShock.Server" ];

  # The test project does not build in the sandbox, as in nixpkgs.
  projectFile = [
    "TShockAPI/TShockAPI.csproj"
    "TerrariaServerAPI/TerrariaServerAPI/TerrariaServerAPI.csproj"
    "TShockLauncher/TShockLauncher.csproj"
    "TShockInstaller/TShockInstaller.csproj"
    "TShockPluginManager/TShockPluginManager.csproj"
  ];

  nugetDeps = ./deps.json;

  # `runtimes` holds only GNS_Wrapper, the UDP transport for phones and
  # consoles: prebuilt binaries with OpenSSL 1.1. Without it the server uses
  # TCP only, which is all that PC players need.
  postInstall = ''
    rm -r "$out/lib/tshock/runtimes"
  '';

  meta = {
    homepage = "https://github.com/Pryaxis/TShock";
    description = "Terraria server with accounts, permissions, regions and plugins";
    license = lib.licenses.gpl3Only;
    mainProgram = "TShock.Server";
  };
}
