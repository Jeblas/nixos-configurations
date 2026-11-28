{ stdenv, fetchFromGitHub, lib, ... }:

stdenv.mkDerivation {
  pname = "flexoki-gtk";
  version = "unstable-2026-03-07";

  src = fetchFromGitHub {
    owner = "kepano";
    repo = "flexoki";
    rev = "8d723bac4a9ac46adfdf99d42155286977aac72a";
    hash = "sha256-IxnvoZ9hGEvwq/PBbHTL5L2a2kxMSXSINIfd5Dg9ttA=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/themes/flexoki
    cp -r gtk/. $out/share/themes/flexoki

    # qt6ct's palette comes from the same pinned checkout; carrying it here
    # keeps modules/home-manager/programs/desktop-linux.nix from needing the raw source.
    mkdir -p $out/share/flexoki
    cp -r qt6ct $out/share/flexoki/

    runHook postInstall
  '';

  meta = with lib; {
    description = "Flexoki GTK theme";
    homepage = "https://github.com/kepano/flexoki";
    license = licenses.mit;
  };
}
