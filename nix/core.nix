{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.10.0";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-jpxjblVHuEzCURc8vywQmd+JlrfyM2w8yrKR/7s+mHA=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-7ZpfXlrTPlgWrgufRoNLQ9exhaKUo51wAkw1+WmHvSE=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
