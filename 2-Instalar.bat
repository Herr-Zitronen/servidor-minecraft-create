@echo off
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0servidor\instalar.ps1"  %*
pause
