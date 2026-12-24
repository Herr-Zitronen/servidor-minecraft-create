# Guarda TPS, MSPT y memoria de spark en un archivo local. El servidor debe estar encendido.
param([string]$Config, [string]$Nombre = 'sesion', [int]$Muestras = 1)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
New-Item -ItemType Directory -Force $c.Mediciones | Out-Null
$sal = Join-Path $c.Mediciones ('{0}-{1:yyyyMMdd-HHmmss}.txt' -f ($Nombre -replace '[^\w-]', '_'), (Get-Date))
for ($i = 1; $i -le $Muestras; $i++) {
    $desde = Get-FinLog $c.Log
    foreach ($o in 'list', 'spark tps', 'spark gc') { Send-Orden $c $o }
    Start-Sleep 5
    $t = Read-LogDesde $c.Log $desde
    [IO.File]::AppendAllText($sal, "=== $(Get-Date -Format s)`r`n$t`r`n", $script:Utf8)
    Write-Host $t
    if ($i -lt $Muestras) { Start-Sleep 60 }
}
Write-Ok "Guardado en $sal"
