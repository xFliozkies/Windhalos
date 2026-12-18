@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup-windows.ps1"
set "setup_status=%errorlevel%"
pause
exit /b %setup_status%
