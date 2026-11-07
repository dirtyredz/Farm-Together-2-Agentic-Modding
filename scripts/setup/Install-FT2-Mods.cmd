@echo off
rem Double-click launcher: runs the installer next to this file, with execution policy bypassed for this run only.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-ft2-vortex-pack.ps1"
echo.
pause
