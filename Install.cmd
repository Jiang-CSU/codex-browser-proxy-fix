@echo off
powershell.exe -NoLogo -NoProfile -File "%~dp0Proxy.ps1" -Action Install %*
set "rc=%errorlevel%"
pause
exit /b %rc%
