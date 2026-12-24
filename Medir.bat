@echo off
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0servidor\medir.ps1"  %*
pause
