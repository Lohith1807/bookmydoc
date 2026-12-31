#!/usr/bin/env bash
set -euo pipefail

export CI=true

if [ ! -d "/tmp/flutter/bin" ]; then
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /tmp/flutter
fi

git config --global --add safe.directory /tmp/flutter || true
export PATH="/tmp/flutter/bin:$PATH"

flutter --version
flutter config --no-analytics --enable-web
flutter create . --platforms=web
flutter pub get

if [ -n "${API_BASE_URL:-}" ]; then
  flutter build web --release --dart-define="API_BASE_URL=${API_BASE_URL}"
else
  flutter build web --release
fi
