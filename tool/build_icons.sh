#!/usr/bin/env bash
# Draws every app icon from web/icon.svg. It needs a Mac, for sips.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT

# Full squares, for systems that cut the corners themselves. An Android mask can
# also cut a fifth off each side, so that turbine is smaller.
sed 's/rx="112"/rx="0"/' web/icon.svg > "$work/square.svg"
sed 's/translate(256 214) scale(1)/translate(256 226) scale(0.74)/' \
  "$work/square.svg" > "$work/masked.svg"

# draw SVG SIZE PNG
draw() { sips -s format png -Z "$2" "$1" --out "$3" > /dev/null; }

draw web/icon.svg 48 web/favicon.png
for size in 192 512; do
  draw web/icon.svg "$size" "web/icons/Icon-$size.png"
  draw "$work/masked.svg" "$size" "web/icons/Icon-maskable-$size.png"
done

for density in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  draw web/icon.svg "${density#*:}" \
    "android/app/src/main/res/mipmap-${density%:*}/ic_launcher.png"
done

# Apple does not accept transparency, and a JPEG has none.
sips -s format jpeg -s formatOptions 100 -Z 1024 "$work/square.svg" \
  --out "$work/square.jpg" > /dev/null
for icon in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png; do
  size=$(sips -g pixelWidth "$icon" | awk '/pixelWidth/ {print $2}')
  draw "$work/square.jpg" "$size" "$icon"
done
