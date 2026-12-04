# Firmware that the Surface Pro 11 device tree asks for and linux-firmware does
# not have: the audio and compute DSP images, the GPU secure-mode file and the
# video codec file. Microsoft ships them in its Windows driver packages; the
# WOA-Project repository keeps those packages as Microsoft published them.
{
  lib,
  stdenvNoCC,
  fetchurl,
  cabextract,
}:
let
  version = "200.0.49.0";
  cab =
    name: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/WOA-Project/Qualcomm-Reference-Drivers/ad6e472836d40d6ba81855e57bbd3c7c0522735f/Surface/8380_DEN/${version}/${name}";
      inherit hash;
    };
  adsp = cab "surfacepro_ext_adsp8380.cab" "sha256-jj8MziLDNBMP5bs1um1vjgKUDxrFFV1xQqsb3Lsduyc=";
  cdsp = cab "qcnspmcdm_ext_cdsp8380.cab" "sha256-QGF2QX2tn6gCiBdWJdBNkf006v9xGToOJutrrsRQswg=";
  gpu = cab "qcdx8380.cab" "sha256-Vz2wrKDIV6yJZYsdY7JJHCwTadg/ezhdJ6s/9DwIzHE=";
in
stdenvNoCC.mkDerivation {
  pname = "surface-pro-11-firmware";
  inherit version;

  dontUnpack = true;
  nativeBuildInputs = [ cabextract ];

  # The device tree uses the file names of the other X1E80100 boards for the
  # two DSP device tree files (*_dtb.mbn); Microsoft names them *_dtbs.elf.
  installPhase = ''
    runHook preInstall

    cabextract -q -d adsp ${adsp}
    cabextract -q -d cdsp ${cdsp}
    cabextract -q -d gpu ${gpu}

    dir=$out/lib/firmware/qcom/x1e80100/microsoft
    install -Dm444 adsp/qcadsp8380.mbn $dir/Denali/qcadsp8380.mbn
    install -Dm444 adsp/adsp_dtbs.elf $dir/Denali/adsp_dtb.mbn
    install -Dm444 cdsp/qccdsp8380.mbn $dir/Denali/qccdsp8380.mbn
    install -Dm444 cdsp/cdsp_dtbs.elf $dir/Denali/cdsp_dtb.mbn
    install -Dm444 gpu/qcdxkmsuc8380.mbn $dir/qcdxkmsuc8380.mbn
    install -Dm444 gpu/qcvss8380.mbn $dir/Denali/qcvss8380.mbn

    runHook postInstall
  '';

  meta = {
    description = "DSP, GPU and video firmware for the Microsoft Surface Pro 11 (Snapdragon X)";
    homepage = "https://github.com/WOA-Project/Qualcomm-Reference-Drivers";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryFirmware ];
    platforms = [ "aarch64-linux" ];
  };
}
