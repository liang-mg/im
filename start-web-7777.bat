@echo off
chcp 65001 >nul
cd /d D:\work\openim\im\electron-demo
echo Starting electron-demo Web dev server on port 7777 ...
echo Open http://127.0.0.1:7777/ in your browser
echo.
set VSCODE_DEBUG=1
pnpm dev
pause
