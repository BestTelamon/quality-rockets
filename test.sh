#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

npx --package=factoriomod-debug fmtk package

mod_archive="$(node -p 'const {name, version} = require("./info.json"); `${name}_${version}.zip`')"
mods_dir="${FACTORIO_MODS_DIR:-$HOME/.factorio/mods}"
mkdir -p -- "$mods_dir"
mv -- "$mod_archive" "$mods_dir/"

steam -applaunch 427520
