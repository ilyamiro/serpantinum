{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.11.0";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-FxALwoQ2Yq34jUyYcFe77Ihv93NBF3ve/7hjjhkcUvw=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-s14YWJuRwY9hS9/ugEnMEvqH7ZU/60/+pw0uo7S+Uuw=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
