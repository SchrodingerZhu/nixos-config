# AMD hosts (Ryzen 9950X workstation / Ryzen AI Max+ 395 laptop): active pstate
# (EPP governor) + microcode updates.
{ ... }:
{
  boot.kernelParams = [ "amd_pstate=active" ];
  hardware.cpu.amd.updateMicrocode = true;
}
