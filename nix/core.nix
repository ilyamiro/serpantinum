{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.12.0";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-aq2WOC/iIwj96Fo41HnvjSgxgsPMGRrmqlVghc4WbAw=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-oy0HdMfkx0Ef7KfLkcUHNtJgk81mUGMvhHO/mwHGGNY=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
