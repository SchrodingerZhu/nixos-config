# Accounts and home-manager, shared by every host.
{ inputs, pkgs, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  # --- Users (passwords set interactively into /persist/secrets — see install notes) ---
  programs.fish.enable = true; # system-level: registered login shell
  programs.ssh.startAgent = false; # KeePassXC is the SSH agent

  users.mutableUsers = false; # passwords come from persistent hash files (survive the wipe)
  users.users.root.hashedPasswordFile = "/persist/secrets/root.hash";
  users.users.schrodingerzy = {
    isNormalUser = true;
    uid = 1000; # the same on every host; a fresh install would give 1000 to guest
    description = "schrodingerzy";
    extraGroups = [ "wheel" "networkmanager" "video" "audio" ];
    shell = pkgs.fish;
    hashedPasswordFile = "/persist/secrets/schrodingerzy.hash";
    # Rootless podman (distrobox) needs sub-uid/gid mappings; required here
    # because mutableUsers = false means they aren't allocated otherwise.
    autoSubUidGidRange = true;
  };

  # --- home-manager ---
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit inputs; };
    users.schrodingerzy = import ../home/default.nix;
  };

  environment.systemPackages = with pkgs; [
    git
    vim
    wget
    curl
  ];
}
