{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.9.0";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-NGudJLdBtmhV+H7DcoagMkEw2z1Dd+PZrO5CEj3wn7Q=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-IQBnWm5TpSk3ou7JpJVmlc/IRrDZuQiz+VLvhAd+NKc=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
