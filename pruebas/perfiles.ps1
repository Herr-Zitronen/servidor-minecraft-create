# Prueba rápida, sin servidor, de la elección de perfil según la RAM.
$ErrorActionPreference = 'Stop'
. "$(Split-Path -Parent $PSScriptRoot)\servidor\comun.ps1"
$script:mal = 0
function Test-Igual([string]$Que, $Obtenido, $Esperado) {
    if ("$Obtenido" -eq "$Esperado") { Write-Ok $Que }
    else { $script:mal++; Write-Host "[FALLO] $Que`: se esperaba '$Esperado' y salió '$Obtenido'" -ForegroundColor Red }
}

foreach ($x in @(
        @(6000, $false, $null), @(7424, $false, 'minimo'), @(7600, $false, 'minimo'), @(8090, $false, 'minimo'),
        @(12200, $false, 'completo'), @(16200, $false, 'completo'),
        @(7600, $true, $null), @(12200, $true, $null), @(16200, $true, 'medio'))) {
    Test-Igual "Select-Perfil $($x[0]) MB, JuegaAqui=$($x[1])" (Select-Perfil $x[0] $x[1]).Nombre $x[2]
}

$d = Join-Path ([IO.Path]::GetTempPath()) "kit-perfiles-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory $d | Out-Null
function Read-Prueba([string]$Claves) {
    $f = Join-Path $d 'c.psd1'
    "@{ Carpeta='$d'; $Claves }" | Set-Content -LiteralPath $f -Encoding UTF8
    Read-Configuracion $f
}
function Format-Resultado($c) { "$($c.Perfil) $($c.MemoriaMB) $($c.MargenJavaMB) $($c.DistanciaVision) $($c.DistanciaSimulacion)" }
try {
    Test-Igual 'Manual' (Format-Resultado (Read-Prueba 'MemoriaMB=5000')) 'manual 5000 1536 8 6'
    Test-Igual 'Manual con margen propio' (Format-Resultado (Read-Prueba 'MemoriaMB=5000; MargenJavaMB=2000')) 'manual 5000 2000 8 6'
    Test-Igual 'Perfil forzado' (Format-Resultado (Read-Prueba "MemoriaMB='auto'; Perfil='minimo'")) 'minimo 3072 1280 6 4'
    Test-Igual 'Distancias de la config sobre el perfil' (Format-Resultado (Read-Prueba "Perfil='medio'; DistanciaVision=10; DistanciaSimulacion=3")) 'medio 4096 1536 10 3'
    Test-Igual 'Distancias de la config en manual' (Format-Resultado (Read-Prueba 'MemoriaMB=5000; DistanciaSimulacion=5')) 'manual 5000 1536 8 5'
    $fallo = try { [void](Read-Prueba "Perfil='enorme'") } catch { $_.Exception.Message }
    Test-Igual 'Perfil inexistente' ($fallo -match 'no existe') $true

    # Desde aquí la RAM es simulada.
    function Get-Memoria { [pscustomobject]@{ TotalMB = $script:ram; LibreMB = $script:ram; CommitLibreMB = $script:ram } }
    $script:ram = 16200
    Test-Igual 'Automático con 16 GB' (Format-Resultado (Read-Prueba "MemoriaMB='auto'")) 'completo 6144 1536 8 6'
    Test-Igual 'Sin MemoriaMB equivale a auto' (Read-Prueba 'JuegaAqui=$true').Perfil 'medio'
    Test-Igual 'Con memoria libre no hay problema' ($null -eq (Get-ProblemaMemoria (Read-Prueba "MemoriaMB='auto'") (Get-Memoria))) $true
    $script:ram = 6000
    $c = Read-Prueba "MemoriaMB='auto'; JuegaAqui=`$true"
    Test-Igual 'RAM insuficiente no lanza error' (Format-Resultado $c) 'ninguno 3072 1280 6 4'
    Test-Igual 'Sugiere jugar desde otra PC' ((Get-ProblemaMemoria $c (Get-Memoria)) -match 'otra PC') $true
    $poca = [pscustomobject]@{ TotalMB = 8090; LibreMB = 1000; CommitLibreMB = 9000 }
    Test-Igual 'Sin memoria libre lista los programas' ((Get-ProblemaMemoria (Read-Prueba "Perfil='minimo'") $poca) -match '(?s)No hay memoria.+: [\d.,\s]+MB') $true
} finally { Remove-Item -LiteralPath $d -Recurse }
if ($script:mal) { exit 1 }
