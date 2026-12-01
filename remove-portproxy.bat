@echo off
echo ============================================
echo  Remove conflicting portproxy rules
echo  Run as Administrator
echo ============================================
echo.

netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=10001
netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=10002
netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=10008
netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=10009

echo.
echo Current portproxy rules (should be empty):
netsh interface portproxy show all

echo.
echo Done. Now test in browser: http://127.0.0.1:10008
pause
