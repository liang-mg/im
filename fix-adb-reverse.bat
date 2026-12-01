@echo off
echo ============================================
echo  OpenIM ADB reverse forward for LDPlayer
echo  Run this after restarting PC or LDPlayer
echo ============================================
echo.

echo Checking adb device...
adb devices
echo.

adb reverse --remove-all
adb reverse tcp:10001 tcp:10001
adb reverse tcp:10002 tcp:10002
adb reverse tcp:10005 tcp:10005
adb reverse tcp:10008 tcp:10008
adb reverse tcp:10009 tcp:10009

echo.
echo Current rules:
adb reverse --list

echo.
echo Testing connection from emulator (see HTTP code below)...
adb shell 'curl -s -o /dev/null -w "10001=%{http_code}\n" --max-time 5 http://127.0.0.1:10001/'
adb shell 'curl -s -o /dev/null -w "10005(minio)=%{http_code}\n" --max-time 5 http://127.0.0.1:10005/minio/health/live'
adb shell 'curl -s -o /dev/null -w "10008=%{http_code}\n" --max-time 5 http://127.0.0.1:10008/'

echo.
echo Done. Open the App in LDPlayer and login.
pause
