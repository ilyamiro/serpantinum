#!/usr/bin/env bash
set -euo pipefail

version="0.13.5"
archive="serpantinum-core-$version-x86_64-linux.tar.gz"

mkdir -p .core
gh release download "v$version" -R ilyamiro/serpantinum-core -p "$archive" -p SHA256SUMS -D .core
(cd .core && sha256sum --check --ignore-missing SHA256SUMS && tar -xzf "$archive" && install -m 755 "$(find . -type f -name serpantinum-core | head -n 1)" ./core)
