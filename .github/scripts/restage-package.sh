#!/usr/bin/env bash
# Puts the word data folder of a built package back where .pkgmeta moves it from, before the packager runs again
# over the same release folder (-c -o: no fresh copy).
#   restage-package.sh [release folder, default .release]
# The packager adds a move-folders target to the zip only in the pass that moves it. A second pass finds the folder
# already moved, moves nothing, and zips the main folder alone. With the folder back at its source, that pass moves
# it again and zips both.
# Bash 3.2 compatible (macOS system bash).
set -euo pipefail

release=${1:-.release}
package=WoWForeverJapanese
source="$release/$package/addon"

for folder in WoWForeverJapanese_Words; do
  if [ ! -d "$release/$folder" ]; then
    echo "restage-package: $release/$folder is missing: build the package first" >&2
    exit 1
  fi
  if [ -e "$source/$folder" ]; then
    echo "restage-package: $source/$folder is already there" >&2
    exit 1
  fi
  mkdir -p "$source"
  mv "$release/$folder" "$source/$folder"
  echo "restage-package: $folder is back at $source/$folder"
done
