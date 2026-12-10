{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.11.1";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-kxQhmMSy+XhwDJYXDxhXZNWHo1G2INKZ1L0UDsp+Tzw=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-oEQb9jw2jA/7jf09GFBnA8J6FkCXPnCpMQAm71fjit8=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
