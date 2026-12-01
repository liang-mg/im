@echo off
chcp 437 >nul
cd /d "%~dp0"

echo Cleaning electron build output...
if exist dist-electron rmdir /s /q dist-electron

set VSCODE_DEBUG=1
echo Starting Vite dev server on http://127.0.0.1:7777 ...
call pnpm exec vite --host

echo.
echo Server stopped. Press any key to close.
pause >nul
