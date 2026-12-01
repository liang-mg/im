@echo off
setlocal enabledelayedexpansion
title OpenIM Flutter DEV mode
chcp 437 >nul
echo ============================================
echo  OpenIM Flutter DEV mode (hot reload)
echo ============================================
echo.
echo  After it starts, press:
echo    r  = hot reload (see changes instantly)
echo    R  = hot restart (full app restart)
echo    q  = quit
echo.
echo  Make sure LDPlayer is running and adb connected.
echo ============================================
echo.

set GRADLE_USER_HOME=D:\work\caches\gradle
set ANDROID_AVD_HOME=D:\work\caches\android-avd
set PUB_CACHE=D:\work\caches\pub-cache
set GOCACHE=D:\work\caches\go-build

cd /d D:\work\openim\im\flutter-demo

set "ADB=D:\work\sdk\platform-tools\adb.exe"
if not exist "%ADB%" set "ADB=adb"

REM Pick the first online LDPlayer emulator (auto, no hard-coded serial)
set "DEV="
set "DEVLIST=%TEMP%\openim_run_dev_devices.txt"
"%ADB%" devices 2>nul | findstr /r /c:"device$" > "%DEVLIST%"
for /f "usebackq tokens=1" %%s in ("%DEVLIST%") do (
  echo %%s | findstr /i /c:"emulator-" >nul
  if not errorlevel 1 if not defined DEV set "DEV=%%s"
)
del "%DEVLIST%" >nul 2>&1
if not defined DEV (
  echo [ERROR] No online LDPlayer emulator found. Start LDPlayer first.
  pause
  exit /b 1
)
echo Target device: %DEV%
echo.

D:\work\flutter\bin\flutter.bat run -d %DEV%
pause
