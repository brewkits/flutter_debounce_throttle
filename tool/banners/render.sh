#!/usr/bin/env bash
# Renders the README banners in docs/images from banner.html.
# Needs Chrome; set CHROME if it is not in the usual place on macOS.
set -euo pipefail

cd "$(dirname "$0")"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
profile="$(mktemp -d)"
trap 'rm -rf "$profile"' EXIT

for name in $(grep -oE '^ {4}[a-z_]+: \[' banner.html | tr -d ' :['); do
  "$chrome" --headless=new --disable-gpu --hide-scrollbars --user-data-dir="$profile" \
    --default-background-color=00000000 --force-device-scale-factor=2 --window-size=1280,400 \
    --screenshot="$PWD/../../docs/images/banner_$name.png" "file://$PWD/banner.html?$name" 2>/dev/null
  echo "banner_$name.png"
done
