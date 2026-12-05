#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# All published split APK codes (3014, 4014 and 6014) are below this bundle.
# Increase this value for every later Play Console upload.
play_build_number=${PLAY_TEST_BUILD_NUMBER:-6015}
case "$play_build_number" in
  ''|*[!0-9]*) printf '%s\n' 'PLAY_TEST_BUILD_NUMBER must be a positive integer.' >&2; exit 1 ;;
esac
if [ "$play_build_number" -lt 6015 ]; then
  printf '%s\n' 'The Play test bundle must use version code 6015 or higher.' >&2
  exit 1
fi

flutter build appbundle --release --no-pub \
  --build-name=1.6.2 --build-number="$play_build_number" \
  --dart-define=API_BASE_URL=https://api.diamondhardware.co/rcasda \
  --dart-define=ENABLE_ADMOB_DEVICE_TEST=true
