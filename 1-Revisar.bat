@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0servidor\revisar.ps1"  %*
pause
