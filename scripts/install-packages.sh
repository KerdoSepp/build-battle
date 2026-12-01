#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

wally install
mkdir -p Packages
# The type fixer treats every root file as a package link.
rm -f Packages/.gitkeep
trap 'touch Packages/.gitkeep' EXIT
rojo sourcemap default.project.json --include-non-scripts --output packages.sourcemap.json
wally-package-types --sourcemap packages.sourcemap.json Packages
