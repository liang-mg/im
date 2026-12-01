@echo off
chcp 65001 >nul
echo ============================================
echo  Build APK and install to LDPlayer
echo ============================================
echo.

set GRADLE_USER_HOME=D:\work\caches\gradle
set ANDROID_AVD_HOME=D:\work\caches\android-avd
set PUB_CACHE=D:\work\caches\pub-cache
set GOCACHE=D:\work\caches\go-build

cd /d D:\work\openim\im\flutter-demo

echo [1/3] Checking LDPlayer...
adb devices
echo.

echo [2/3] Building APK (a few minutes)...
D:\work\flutter\bin\flutter.bat build apk --debug
if errorlevel 1 (
  echo BUILD FAILED
  pause
  exit /b 1
)

echo.
echo [3/3] Installing to LDPlayer...
adb install -r "build\app\outputs\flutter-apk\app-debug.apk"

echo.
echo ============================================
echo  DONE. Open the App in LDPlayer to test.
echo  NOTE: after emulator restart, run fix-adb-reverse.bat
echo ============================================
pause
