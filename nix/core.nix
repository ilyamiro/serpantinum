{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
, gitMinimal
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.13.1";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-b5c7w+ViGvNov5PZVBrQJjcwReQpDyZgf8NLiqRFMVs=";
  };

  buildInputs = [ sqlite ];

  nativeCheckInputs = [ gitMinimal ];

  cargoHash = "sha256-LVUVpNikCPEoLxoQuWcUWNUC+ADBl8qN5J6GjhoEVlw=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
