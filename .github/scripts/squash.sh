#!/bin/bash
# squash.sh <pack folder> <out.zip> <lossless|lossy> [packsquash binary]
# PackSquash can't parse our shaders (#include), so they are added to the zip unchanged afterwards.
set -euo pipefail
src=$(realpath "$1"); out=$(realpath -m "$2"); mode=$3; ps=${4:-packsquash}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
rsync -a --exclude 'assets/*/shaders/' "$src/" "$tmp/pack/"
{
  echo "pack_directory = \"$tmp/pack\""
  echo "output_file_path = \"$tmp/out.zip\""
  echo "threads = ${SQUASH_THREADS:-1}"
  echo 'allow_mods = ["OptiFine"]'
  echo 'zip_spec_conformance_level = "pedantic"'
  if [ "$mode" = lossless ]; then printf "['**/*.png']\ncolor_quantization_target = \"none\"\n"
  # lossy only for model textures: fonts, GUI and menu art need exact pixels (glyph width markers, UI colors)
  else printf "['{**/font/**/*.png,**/gui/**/*.png,assets/gclib/**/*.png,assets/gcmenu/**/*.png,assets/gctree/**/*.png}']\ncolor_quantization_target = \"none\"\n"; fi
  printf "['**/*.ogg']\ntranscode_ogg = false\n"
} > "$tmp/cfg.toml"
nice -n 19 ionice -c2 -n7 "$ps" "$tmp/cfg.toml" 2>&1 | grep -E '^[!#]' || true
[ -s "$tmp/out.zip" ] || { echo "PackSquash made no zip" >&2; exit 1; }
# add back unchanged whatever PackSquash left out: shaders, plus files it skips (license .txt in assets)
(cd "$src" && comm -23 <(find . -type f ! -path '*/.*' ! -name '*.md' -printf '%P\n' | sort) <(unzip -Z1 "$tmp/out.zip" | sort) > "$tmp/missing")
[ -s "$tmp/missing" ] && (cd "$src" && zip -q9 -@ "$tmp/out.zip" < "$tmp/missing")
mv "$tmp/out.zip" "$out"
