# Respaldo manual, con el servidor apagado.
param([string]$Config)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$cerrojo = Open-Cerrojo $c
New-Respaldo $c
$cerrojo.Dispose()
