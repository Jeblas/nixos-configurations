{ stdenv, fetchFromGitHub, lib, cmake, pkg-config, nss, qpdf, qt6, qt6Packages, noto-fonts, xdg-desktop-portal, ... }:

stdenv.mkDerivation rec {
  pname = "signed";
  version = "0.3.2";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "signed";
    rev = "v${version}";
    hash = "sha256-gTaHcPbmHrXbg8qWuWrSgprEyy34imRrQUFPK4uBh0A=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
    qt6Packages.poppler
    qpdf
    nss
  ];

  # The desktop entry and CLI need these at runtime, not just at build time.
  propagatedBuildInputs = [
    noto-fonts
    xdg-desktop-portal
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];
  doCheck = false;

  installPhase = ''
    runHook preInstall
    install -Dm755 signed $out/bin/signed
    install -Dm644 ../pkgbuild/signed.svg $out/share/icons/hicolor/scalable/apps/signed.svg
    install -Dm644 ../pkgbuild/signed.desktop $out/share/applications/signed.desktop
    install -Dm644 ../LICENSE $out/share/licenses/signed/LICENSE
    install -Dm644 ../README.md $out/share/doc/signed/README.md
    runHook postInstall
  '';

  meta = with lib; {
    description = "Sign PDFs and fill them in with text and dates";
    homepage = "https://github.com/omacom/signed";
    license = licenses.mit;
    mainProgram = "signed";
  };
}
