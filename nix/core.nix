{ lib
, rustPlatform
, sqlite
, fetchFromGitHub
, gitMinimal
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-core";
  version = "0.13.3";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-core";
    rev = "v${finalAttrs.version}";
    hash = "sha256-u1kRbvPlXSvBPE8iNoRYCpWOcRTnsmlr85L04MJ/ifs=";
  };

  buildInputs = [ sqlite ];

  nativeCheckInputs = [ gitMinimal ];

  cargoHash = "sha256-bgn7xnvbWs9Qpa2Ue08SBG53o077Qy1rxuTCvRC1Gnk=";

  meta = {
    description = "A core of services for Serpantinum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-core";
    platforms = lib.platforms.linux;
  };
})
