#!/bin/sh
# Web/playground/build.sh [--check] — writes the playground page's two built files from its sources:
#
#   index.html     from src/markup.ts, playground.json and the engine's catalog (Web/dist/scenes.json)
#   playground.js  src/main.ts and what it imports, bundled into one ES module by esbuild — a dev-only
#                  tool pinned in Web/tools/package.json and installed into Web/tools/node_modules on first
#                  use (as binaryen is for Web/build.sh --opt); nothing of it ships with the page
#
# Both are committed, so a clone serves the page without building anything. Run this after changing
# playground.json, src/ or Web/dist; `--check` writes nothing and fails if either committed file is not
# exactly what this writes (the page's tests check the same: node --test Web/playground/test/).
# Needs Node 22.18 or later (src/markup.ts runs under Node's own type stripping) and npm.
# The engine itself is Web/dist, built by Web/build.sh; this never builds or copies it.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$HERE/../tools"
if [ ! -x "$TOOLS/node_modules/.bin/esbuild" ]; then
    ( cd "$TOOLS" && npm install --no-audit --no-fund )
fi
exec node "$HERE/build.mjs" "$@"
