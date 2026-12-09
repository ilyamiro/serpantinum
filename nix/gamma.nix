{ lib
, rustPlatform
, fetchFromGitHub
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "serpantinum-gamma";
  version = "0.7.1";

  src = fetchFromGitHub {
    owner = "ilyamiro";
    repo = "serpantinum-gamma";
    rev = "v${finalAttrs.version}";
    hash = "sha256-mEqPzOYwvnHjXpxYS7ko4x2bmNcpSS6RfEcHaYhkSLQ=";
  };

  cargoHash = "sha256-Pm/Y38SiYvKLRLNJkzmhPFvm+zlK0uRZMvxG+nSIIOs=";

  meta = {
    description = "Display temperature, brightness and gamma over D-Bus on Wayland";
    homepage = "https://github.com/ilyamiro/serpantinum-gamma";
    license = lib.licenses.agpl3Plus;
    mainProgram = "serpantinum-gamma";
    platforms = lib.platforms.linux;
  };
})
