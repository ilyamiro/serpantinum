{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.9.1";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-i4T/t6U3itLtN0mMdjxnFSuY3ZiB0DIG7cdRsN32FuI=";
  };

  buildInputs = [ sqlite ];

  cargoHash = "sha256-bbISRoAVKfqelaAkfTBdn5yRl0WwobnOCFnit7EYCuk=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
