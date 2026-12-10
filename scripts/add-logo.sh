#!/bin/zsh
# Usage : scripts/add-logo.sh BrandLogos brand-renault "Renault 2021 Text.svg" [copie-locale.svg]
# Télécharge un SVG de Wikimedia Commons dans le catalogue d'assets et note sa provenance.
# copie-locale.svg (facultatif) : le même fichier déjà téléchargé depuis Commons, pour ne pas le redemander
# (upload.wikimedia.org limite vite le débit des clients sans contact).
set -euo pipefail
cd "$(dirname "$0")/.."
folder=$1; asset=$2; file=$3; localcopy=${4:-}
ua="SuiviAuto-logo-fetch/1.0"
title="File:${file// /_}"
enc=$(python3 -I -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=":(),"))' "$title")
dir="SuiviAuto/Resources/Assets.xcassets/$folder/$asset.imageset"
mkdir -p "$dir"
if [[ -n $localcopy ]]; then
  cp "$localcopy" "$dir/$asset.svg"
else
  curl -fsSL --retry 3 --retry-delay 30 -A "$ua" -o "$dir/$asset.svg" "https://commons.wikimedia.org/wiki/Special:FilePath/${enc#File:}"
fi
if ! head -c 400 "$dir/$asset.svg" | grep -qi "<svg"; then echo "pas un SVG : $file" >&2; rm -rf "$dir"; exit 1; fi
cat > "$dir/Contents.json" <<JSON
{
  "images" : [ { "filename" : "$asset.svg", "idiom" : "universal" } ],
  "info" : { "author" : "xcode", "version" : 1 },
  "properties" : { "preserves-vector-representation" : true }
}
JSON
license=$(curl -fsSL --retry 3 --retry-delay 30 -A "$ua" "https://commons.wikimedia.org/w/api.php?action=query&format=json&prop=imageinfo&iiprop=extmetadata&titles=$enc" \
  | python3 -I -c 'import json,sys; p=next(iter(json.load(sys.stdin)["query"]["pages"].values())); print(p.get("imageinfo",[{}])[0].get("extmetadata",{}).get("LicenseShortName",{}).get("value","?"))')
echo "| $asset | [$file](https://commons.wikimedia.org/wiki/$enc) | $license |" >> docs/brand-logos-sources.md
echo "ok $asset ($license)"
