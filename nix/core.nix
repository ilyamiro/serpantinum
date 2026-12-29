{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
, gitMinimal
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.13.5";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-RlEaZIDuDRQG2r9gu/0gUlwy8rgWpFDWF51Y0Q9hNh0=";
  };

  buildInputs = [ sqlite ];

  nativeCheckInputs = [ gitMinimal ];

  cargoHash = "sha256-rtiXEwPrLMbQvKH13u/gZ3cr5HfGe5Y9veAFzwnefs0=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
