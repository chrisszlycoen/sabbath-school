#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
# A separate package protects the Play-installed app and its saved data.
ORG_GRADLE_PROJECT_readerPreview=true flutter build apk --no-pub --release \
  --target-platform android-x64 \
  --dart-define=API_BASE_URL=https://api.diamondhardware.co/rcasda \
  --dart-define=ENABLE_ADMOB_DEVICE_TEST=true
