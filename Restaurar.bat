@echo off
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0servidor\restaurar.ps1"  %*
pause
