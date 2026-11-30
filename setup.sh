#!/usr/bin/env bash
# One-time setup: generates the standard Flutter Android files, patches them
# for reminders, fetches packages and runs the tests.
#
#   ./setup.sh            # setup + tests
#   ./setup.sh --apk      # setup + tests + release APK
set -euo pipefail
cd "$(dirname "$0")"

# Existing files (lib/, test/, MainActivity.kt, pubspec.yaml, ...) are kept:
# flutter create only adds files that are missing.
if [ ! -f android/gradlew ] || [ ! -f android/app/src/main/AndroidManifest.xml ]; then
  flutter create --org com.family --project-name medicine_reminder --platforms android .
fi

dart tool/setup_android.dart
flutter pub get
flutter analyze --no-fatal-infos
flutter test

if [ "${1:-}" = "--apk" ]; then
  flutter build apk --release
  echo
  echo "APK: build/app/outputs/flutter-apk/app-release.apk"
fi
