#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
# Same application ID/certificate/code: updates the reading app and preserves
# local data. The ordinary signed 1.6.1 APK can restore the ad-free build.
ORG_GRADLE_PROJECT_fullAppAdTest=true flutter build apk --no-pub --release \
  --split-per-abi --target-platform android-arm64 --target lib/main_full_ad_test.dart \
  --build-name=1.6.1-testads --build-number=2013 \
  --dart-define=ENABLE_ADMOB_DEVICE_TEST=true \
  --dart-define=API_BASE_URL=https://api.diamondhardware.co/rcasda
