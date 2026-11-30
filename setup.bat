@echo off
REM One-time setup on Windows. Usage:  setup.bat   or   setup.bat --apk
cd /d "%~dp0"

if not exist android\gradlew (
  call flutter create --org com.family --project-name medicine_reminder --platforms android . || exit /b 1
)

call dart tool\setup_android.dart || exit /b 1
call flutter pub get || exit /b 1
call flutter analyze --no-fatal-infos || exit /b 1
call flutter test || exit /b 1

if "%1"=="--apk" (
  call flutter build apk --release || exit /b 1
  echo.
  echo APK: build\app\outputs\flutter-apk\app-release.apk
)
