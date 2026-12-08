#!/bin/bash
# PranaVaidya cross-platform build (server). Log: /root/pv_flutter_build.log
set -x
export PATH=/opt/flutter/bin:$PATH ANDROID_HOME=/opt/android-sdk ANDROID_SDK_ROOT=/opt/android-sdk
export PUB_CACHE=/root/.pub-cache CI=true
cd /home/pranvaidya/pranvaidya-git/flutter_app
flutter --version
flutter create --platforms=android,ios,web,windows,macos,linux --project-name pranvaidya_app --org com.pranvaidya . 
rm -f test/widget_test.dart
flutter pub get || exit 1
dart run flutter_launcher_icons || true
flutter analyze --no-fatal-infos --no-fatal-warnings
echo ANALYZE_RC=$?
flutter build web --release --base-href /app-web/ 
echo WEB_RC=$?
flutter build apk --release
echo APK_RC=$?
ls -la build/app/outputs/flutter-apk/ build/web | head -30
echo BUILD_DONE
