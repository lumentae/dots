# Apple's SF Pro, extracted from the official download. Apple's license only
# allows using it for mockups/apps on Apple platforms, so this stays a local
# package for personal use rather than something to share.
#
# Apple updates the DMG in place at the same URL; if the hash stops matching,
# re-run: nix store prefetch-file https://devimages-cdn.apple.com/design/resources/download/SF-Pro.dmg
{
  lib,
  stdenvNoCC,
  fetchurl,
  p7zip,
  cpio,
}:

stdenvNoCC.mkDerivation {
  pname = "sf-pro";
  version = "2026-11-26";

  src = fetchurl {
    url = "https://devimages-cdn.apple.com/design/resources/download/SF-Pro.dmg";
    hash = "sha256-sn/mYi8fqWpwfHPcpmZtQ5w1sxLVsdR+DimA5hjrSyg=";
  };

  nativeBuildInputs = [ p7zip cpio ];

  # 7z unpacks the DMG straight to the installer's Payload, a cpio archive
  # holding Library/Fonts
  unpackPhase = ''
    runHook preUnpack
    7z x -y "$src" >/dev/null
    cpio -idm --quiet < 'Payload~'
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    find . -name '*.otf' -exec install -Dm444 -t $out/share/fonts/opentype {} +
    find . -name '*.ttf' -exec install -Dm444 -t $out/share/fonts/truetype {} +
    runHook postInstall
  '';

  meta = {
    description = "Apple's San Francisco Pro typeface";
    homepage = "https://developer.apple.com/fonts/";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
