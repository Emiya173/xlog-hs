#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

nix --extra-experimental-features 'nix-command flakes' \
  flake check "path:$PWD" --no-update-lock-file
