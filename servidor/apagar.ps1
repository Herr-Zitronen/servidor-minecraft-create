# Pide el apagado y espera a que terminen el guardado y el respaldo.
param([string]$Config, [int]$MinutosMaximos = 20)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$inicio = Get-Date
Send-Orden $c 'stop'
Write-Host 'Apagando y respaldando; puede tardar unos minutos...'
while (Test-Encendido $c) {
    if ((Get-Date) -gt $inicio.AddMinutes($MinutosMaximos)) { throw 'Sigue encendido. Mira la ventana del servidor; no fuerces el cierre.' }
    Start-Sleep 1
}
$z = Get-ChildItem -LiteralPath $c.Respaldos -Filter 'mundo-*.zip' -ErrorAction SilentlyContinue | Where-Object LastWriteTime -ge $inicio | Select-Object -Last 1
if (-not $z) { throw 'El servidor se apagó, pero no hay respaldo nuevo. Revisa la ventana del servidor.' }
Write-Ok "Apagado. Respaldo: $($z.FullName)"
