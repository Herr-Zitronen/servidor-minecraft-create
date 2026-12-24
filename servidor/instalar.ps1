# Instala Java 21, NeoForge y los mods del archivo mods.lock.json. Se puede repetir sin riesgo.
param([string]$Config)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config; $lock = Read-Lock
New-Item -ItemType Directory -Force $c.Carpeta | Out-Null
$cerrojo = Open-Cerrojo $c

function Get-Verificado([string]$Url, [string]$Destino, [string]$Algoritmo, [string]$Hash) {
    if ((Test-Path -LiteralPath $Destino) -and (Get-FileHash -LiteralPath $Destino -Algorithm $Algoritmo).Hash -eq $Hash) { return }
    $tmp = "$Destino.descarga"
    # WebClient: en PowerShell 5.1, Invoke-WebRequest -OutFile interpreta corchetes como comodines.
    $w = New-Object Net.WebClient
    try { $w.DownloadFile($Url, $tmp) } finally { $w.Dispose() }
    if ((Get-FileHash -LiteralPath $tmp -Algorithm $Algoritmo).Hash -ne $Hash) {
        Remove-Item -LiteralPath $tmp
        throw "El archivo descargado no coincide con el esperado y se descartó: $(Split-Path -Leaf $Destino)"
    }
    Move-Item -LiteralPath $tmp $Destino -Force
}

$java = Find-Java21
if (-not $java) {
    Write-Host 'Instalando Java 21 (Microsoft OpenJDK)...'
    winget install --id Microsoft.OpenJDK.21 --exact --source winget --accept-source-agreements --accept-package-agreements
    $java = Find-Java21
    if (-not $java) { throw 'No se pudo instalar Java 21. Instálalo desde https://learn.microsoft.com/java/openjdk/download' }
}
Write-Ok "Java 21: $java"

if (-not (Test-Path -LiteralPath (Join-Path $c.Carpeta "libraries/net/neoforged/neoforge/$($lock.neoforge.version)/win_args.txt"))) {
    Write-Host "Instalando NeoForge $($lock.neoforge.version)..."
    $inst = Join-Path $c.Carpeta 'neoforge-instalador.jar'
    Get-Verificado $lock.neoforge.url $inst 'SHA256' $lock.neoforge.sha256
    $p = Start-Process -FilePath $java -ArgumentList '-jar', 'neoforge-instalador.jar', '--installServer', '.' -WorkingDirectory $c.Carpeta -NoNewWindow -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw 'Falló la instalación de NeoForge. Revisa la conexión y repite.' }
}
Write-Ok "NeoForge $($lock.neoforge.version)"

$mods = Join-Path $c.Carpeta 'mods'; New-Item -ItemType Directory -Force $mods | Out-Null
$lista = @($lock.mods | Where-Object lado -ne 'cliente')
$n = 0
foreach ($m in $lista) {
    $n++; Write-Host "  [$n/$($lista.Count)] $($m.archivo)"
    Get-Verificado $m.url (Join-Path $mods $m.archivo) 'SHA512' $m.sha512
}
$extra = @(Get-ChildItem -LiteralPath $mods -Filter '*.jar' | Where-Object { $lista.archivo -notcontains $_.Name })
if ($extra) {
    $ret = Join-Path $c.Carpeta 'mods-retirados'; New-Item -ItemType Directory -Force $ret | Out-Null
    $extra | ForEach-Object { Move-Item -LiteralPath $_.FullName $ret -Force; Write-Aviso "Fuera de la lista, movido a mods-retirados: $($_.Name)" }
}
Write-Ok "$($lista.Count) mods verificados"

$prop = Join-Path $c.Carpeta 'server.properties'
if (-not (Test-Path -LiteralPath $prop)) { Copy-Item -LiteralPath "$PSScriptRoot\plantillas\server.properties" $prop }

$eula = Join-Path $c.Carpeta 'eula.txt'
if (-not ((Test-Path -LiteralPath $eula) -and (Get-Content -LiteralPath $eula -Raw) -match '(?m)^eula=true')) {
    Write-Host "`nPara usar el servidor debes leer y aceptar la licencia de Minecraft: https://aka.ms/MinecraftEULA"
    if ((Read-Host 'Escribe ACEPTO si estás de acuerdo') -ceq 'ACEPTO') { [IO.File]::WriteAllText($eula, "eula=true`n", $script:Utf8) }
    else { Write-Aviso 'Sin aceptar la licencia, el servidor no encenderá. Puedes repetir este paso.' }
}
$cerrojo.Dispose()
Write-Ok "Instalación lista en $($c.Carpeta)"
