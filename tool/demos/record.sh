#!/usr/bin/env bash
# Records the GIFs in docs/images from the example apps, without a device.
# Needs ffmpeg. Usage: tool/demos/record.sh [demo...]
set -euo pipefail

cd "$(dirname "$0")/../.."
root="$PWD"
RECORD_DIR="$(mktemp -d)"
trap 'rm -rf "$RECORD_DIR"' EXIT
export root RECORD_DIR
# Any monospaced font file, for the code samples in the apps.
export RECORD_MONO_FONT="${RECORD_MONO_FONT:-/System/Library/Fonts/SFNSMono.ttf}"

record() {
  set -euo pipefail
  name="$1"
  (cd "$root/tool/demos" && flutter test --no-pub test/demos_test.dart --name "^$name\$" >"$RECORD_DIR/$name.log" 2>&1) ||
    { cat "$RECORD_DIR/$name.log"; exit 1; }
  width=390
  [ "$name" = demo_before_after ] && width=900
  ffmpeg -v error -y -framerate 15 -i "$RECORD_DIR/$name/%04d.png" \
    -vf "scale=$width:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
    "$root/docs/images/$name.gif"
  ls -lh "$root/docs/images/$name.gif" | awk '{ print $5, $9 }'
}
export -f record

[ $# -gt 0 ] || set -- $(grep -o "scenario('demo_[a-z_]*" tool/demos/test/demos_test.dart | cut -d"'" -f2)
printf '%s\n' "$@" | xargs -P 4 -I{} bash -c 'record {}'

# pub.dev shows these next to the package; they must be inside of it.
while read -r package demos; do
  mkdir -p "packages/$package/screenshots"
  for demo in $demos; do
    cp "docs/images/demo_$demo.gif" "packages/$package/screenshots/"
  done
done <<LIST
flutter_debounce_throttle before_after async_submit search_debounce throttle_antispam concurrency_replace
flutter_debounce_throttle_hooks hooks_debounce
flutter_debounce_throttle_riverpod riverpod_debounce riverpod_autodispose
LIST
