{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
, gitMinimal
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.13.6";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-YvVa7U4Icob50QcUXFcaUSguLE/guJXXvk/byLxuXX0=";
  };

  buildInputs = [ sqlite ];

  nativeCheckInputs = [ gitMinimal ];

  cargoHash = "sha256-o7YxNFAjPA5p4f8zoKvOnXH0cZHb7uKeWYwz1m+fIH4=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
