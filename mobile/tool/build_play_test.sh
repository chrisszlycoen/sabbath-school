#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# The previous closed-testing bundle used code 6015.
# Increase this value for every later Play Console upload.
play_build_number=${PLAY_TEST_BUILD_NUMBER:-6016}
play_build_name=${PLAY_TEST_BUILD_NAME:-1.6.3}
case "$play_build_number" in
  ''|*[!0-9]*) printf '%s\n' 'PLAY_TEST_BUILD_NUMBER must be a positive integer.' >&2; exit 1 ;;
esac
if [ "$play_build_number" -lt 6016 ]; then
  printf '%s\n' 'The Play test bundle must use version code 6016 or higher.' >&2
  exit 1
fi

flutter build appbundle --release --no-pub \
  --build-name="$play_build_name" --build-number="$play_build_number" \
  --dart-define=API_BASE_URL=https://api.diamondhardware.co/rcasda \
  --dart-define=ENABLE_ADMOB_DEVICE_TEST=true
