#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
ORG_GRADLE_PROJECT_adTestPreview=true flutter build apk --no-pub --release \
  --split-per-abi --target-platform android-arm64 --target lib/main_ad_test.dart \
  --dart-define=ENABLE_ADMOB_PREVIEW=true
