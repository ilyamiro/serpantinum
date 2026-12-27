{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
, gitMinimal
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.13.2";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-GAuHLQUsNS1yPM8VcG8bsjbzd2//o6FeVZo9UXLHMMk=";
  };

  buildInputs = [ sqlite ];

  nativeCheckInputs = [ gitMinimal ];

  cargoHash = "sha256-bIeUaAWl4YQU/HIWIfDMMVBtcXnu74lCHB0gy/dyNEs=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
