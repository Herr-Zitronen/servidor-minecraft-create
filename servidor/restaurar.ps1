# Recupera un respaldo. El mundo actual se aparta; no se borra.
param([string]$Config, [string]$Archivo, [switch]$SinPreguntar)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$cerrojo = Open-Cerrojo $c
if (Test-MundoEnUso $c) { throw 'El mundo está en uso por Java. Apaga el servidor primero.' }
if (-not $Archivo) {
    $lista = @(Get-ChildItem -LiteralPath $c.Respaldos -Filter 'mundo-*.zip' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if (-not $lista) { throw 'No hay respaldos.' }
    for ($i = 0; $i -lt $lista.Count; $i++) { Write-Host ('{0}) {1}  {2:N0} MB' -f ($i + 1), $lista[$i].Name, ($lista[$i].Length/1MB)) }
    $n = 0
    if (-not [int]::TryParse((Read-Host 'Número del respaldo'), [ref]$n) -or $n -lt 1 -or $n -gt $lista.Count) { throw 'Opción no válida.' }
    $Archivo = $lista[$n - 1].FullName
}
if (-not $SinPreguntar -and (Read-Host "Se usará $(Split-Path -Leaf $Archivo). Escribe SI para continuar") -cne 'SI') { throw 'Cancelado; no se cambió nada.' }
$marca = '{0:yyyyMMdd-HHmmss}' -f (Get-Date)
$tmp = Join-Path $c.Estado "restaurar-$marca"
[IO.Compression.ZipFile]::ExtractToDirectory($Archivo, $tmp)
if (-not (Test-Path -LiteralPath "$tmp\world\level.dat")) { throw 'El respaldo no contiene un mundo válido. El actual no se tocó.' }
if (Test-Path -LiteralPath $c.Mundo) {
    $aparte = Join-Path $c.Carpeta "mundo-apartado-$marca"
    Move-Item -LiteralPath $c.Mundo $aparte
    Write-Host "El mundo anterior quedó en $aparte. Bórralo tú cuando compruebes que todo está bien."
}
Move-Item -LiteralPath "$tmp\world" $c.Mundo
Remove-Item -LiteralPath $tmp
$cerrojo.Dispose()
Write-Ok 'Mundo restaurado.'
