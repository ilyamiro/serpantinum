{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.8.2";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-KnrUTsJjYBJ86ILqP84d1uU8vGuVnO0E4qERXTnm2ec=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-v8mmZ9ZVOk7A1umkVzl+KJQqsLDco4EuQ0MgeFzn22U=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
