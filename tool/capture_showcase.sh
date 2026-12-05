#!/usr/bin/env bash
# Regenerates the README screenshots and GIF in doc/screenshots/ from the
# example app (example/integration_test/showcase_test.dart) running on an
# iOS simulator. Needs network and ffmpeg.
# Usage: tool/capture_showcase.sh [simulator-udid]   (default: the booted one)
set -euo pipefail
cd "$(dirname "$0")/.."

bundle=com.geoatlas.flutterGeoatlasExample
device="${1:-$(xcrun simctl list devices booted | grep -m1 -oE '[0-9A-F-]{36}')}"
out=doc/screenshots
video="$(mktemp -d)/showcase.mov"
mkdir -p "$out"

# Clean status bar and a location in central Madrid.
xcrun simctl status_bar "$device" override --time 9:41 \
  --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl location "$device" set 40.4168,-3.7038

# flutter reinstalls the app, which resets its permissions: grant location
# as soon as the new install appears (the test waits a few seconds for it).
xcrun simctl uninstall "$device" "$bundle"
(
  until xcrun simctl get_app_container "$device" "$bundle" >/dev/null 2>&1; do
    sleep 0.2
  done
  xcrun simctl privacy "$device" grant location "$bundle"
) &

recorder=""
(cd example && flutter test integration_test/showcase_test.dart -d "$device") |
  while IFS= read -r line; do
    printf '%s\n' "$line"
    case "$line" in
      *SHOWCASE_START*)
        xcrun simctl io "$device" recordVideo --codec=h264 --force "$video" &
        recorder=$! ;;
      *SHOWCASE_SHOT*)
        xcrun simctl io "$device" screenshot "$out/${line##* }.png" ;;
      *SHOWCASE_END*)
        if [[ -n "$recorder" ]]; then kill -INT "$recorder"; wait "$recorder"; fi ;;
    esac
  done

# 8 fps, 260 px wide, one 96-colour palette for the whole clip: about 3 MB
# (pub.dev accepts up to 4 MB per screenshot).
ffmpeg -y -loglevel error -i "$video" -filter_complex \
  "fps=8,scale=260:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  "$out/showcase.gif"
# Full-resolution screenshots are several MB; pub.dev accepts up to 4 MB each.
for png in "$out"/*.png; do sips -Z 1200 "$png" >/dev/null; done
ls -lh "$out"
