@echo off
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0servidor\encender.ps1"  %*
pause
