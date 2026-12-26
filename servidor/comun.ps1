# Funciones compartidas. Compatible con Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$script:Kit = Split-Path -Parent $PSScriptRoot
$script:Utf8 = New-Object System.Text.UTF8Encoding($false)

# Perfiles de memoria, de mayor a menor (MB y distancias en chunks).
$script:TablaPerfiles = @(
    @{ Nombre = 'completo'; MemoriaMB = 6144; MargenJavaMB = 1536; DistanciaVision = 8; DistanciaSimulacion = 6 },
    @{ Nombre = 'medio';    MemoriaMB = 4096; MargenJavaMB = 1536; DistanciaVision = 7; DistanciaSimulacion = 5 },
    @{ Nombre = 'minimo';   MemoriaMB = 3072; MargenJavaMB = 1280; DistanciaVision = 6; DistanciaSimulacion = 4 })
$script:ReservaWindowsMB = 3072
$script:ClienteMB = 5632   # el juego abierto en la misma PC

# RAM total que debe tener el equipo para un servidor de ese tamaño.
function Get-RamEquipo([int]$ServidorMB, [bool]$JuegaAqui) {
    $ServidorMB + $script:ReservaWindowsMB + $(if ($JuegaAqui) { $script:ClienteMB } else { 0 })
}

function Select-Perfil([int]$TotalMB, [bool]$JuegaAqui) {
    foreach ($pf in $script:TablaPerfiles) {
        if ((Get-RamEquipo ($pf.MemoriaMB + $pf.MargenJavaMB) $JuegaAqui) -le $TotalMB) { return $pf }
    }
    $null
}

function Read-Configuracion([string]$Ruta) {
    if (-not $Ruta) { $Ruta = Join-Path $script:Kit 'config.psd1' }
    $c = Import-PowerShellDataFile -LiteralPath $Ruta
    $c.Carpeta    = [IO.Path]::GetFullPath($c.Carpeta).TrimEnd('\')
    $c.Estado     = Join-Path $c.Carpeta 'estado'
    $c.Cola       = Join-Path $c.Estado 'cola'
    $c.Respaldos  = Join-Path $c.Carpeta 'respaldos'
    $c.Mediciones = Join-Path $c.Carpeta 'mediciones'
    $c.Mundo      = Join-Path $c.Carpeta 'world'
    $c.Log        = Join-Path $c.Carpeta 'logs\latest.log'

    $c.JuegaAqui = [bool]$c.JuegaAqui
    $nombre = 'manual'; $pf = $null
    if ($c.Perfil) {
        $pf = $script:TablaPerfiles | Where-Object { $_.Nombre -eq $c.Perfil }
        if (-not $pf) { throw "El perfil '$($c.Perfil)' de config.psd1 no existe. Usa 'completo', 'medio' o 'minimo'." }
        $nombre = $pf.Nombre
    } elseif (-not $c.ContainsKey('MemoriaMB') -or $c.MemoriaMB -eq 'auto') {
        $pf = Select-Perfil (Get-Memoria).TotalMB $c.JuegaAqui
        if ($pf) { $nombre = $pf.Nombre }
        # Sin perfil posible no se falla aquí: apagar o restaurar también leen la configuración.
        else { $pf = $script:TablaPerfiles[-1]; $nombre = 'ninguno' }
    }
    $c.Perfil = $nombre
    if ($pf) { $c.MemoriaMB = $pf.MemoriaMB; $c.MargenJavaMB = $pf.MargenJavaMB }
    else {
        $c.MemoriaMB = [int]$c.MemoriaMB
        if (-not $c.ContainsKey('MargenJavaMB')) { $c.MargenJavaMB = 1536 }
        $pf = $script:TablaPerfiles[0]   # distancias del perfil completo
    }
    foreach ($k in 'DistanciaVision', 'DistanciaSimulacion') { if (-not $c.ContainsKey($k)) { $c[$k] = $pf[$k] } }
    $c
}

function Read-Lock { Get-Content -LiteralPath (Join-Path $script:Kit 'mods.lock.json') -Raw -Encoding UTF8 | ConvertFrom-Json }

function Write-Ok([string]$t)    { Write-Host "[ OK ] $t" -ForegroundColor Green }
function Write-Aviso([string]$t) { Write-Host "[AVISO] $t" -ForegroundColor Yellow }

function Get-Memoria {
    $o = Get-CimInstance Win32_OperatingSystem
    [pscustomobject]@{
        TotalMB       = [int]($o.TotalVisibleMemorySize / 1KB)
        LibreMB       = [int]($o.FreePhysicalMemory / 1KB)
        # "Commit": memoria que Windows aún puede prometer (RAM + archivo de paginación).
        CommitLibreMB = [int]($o.FreeVirtualMemory / 1KB)
    }
}

# $null si se puede encender; si no, la explicación.
function Get-ProblemaMemoria($c, $m) {
    $necesita = $c.MemoriaMB + $c.MargenJavaMB
    if ($c.Perfil -eq 'ninguno') {
        $t = 'La RAM total de este equipo ({0:N1} GB) no alcanza: el perfil mínimo necesita {1:N1} GB.' -f ($m.TotalMB/1KB), ((Get-RamEquipo $necesita $c.JuegaAqui)/1KB)
        if ($c.JuegaAqui) { $t += ' Juega desde otra PC y pon JuegaAqui=$false en config.psd1.' }
        return $t
    }
    if ([math]::Min($m.LibreMB, $m.CommitLibreMB) -ge $necesita) { return $null }
    $mayores = Get-Process | Where-Object ProcessName -notin 'Memory Compression', 'svchost' | Group-Object ProcessName |
        ForEach-Object { [pscustomobject]@{ Nombre = $_.Name; MB = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB } } |
        Sort-Object MB -Descending | Select-Object -First 5 | ForEach-Object { '  {0}: {1:N0} MB' -f $_.Nombre, $_.MB }
    $menor = $script:TablaPerfiles[-1]
    ('No hay memoria suficiente: se necesitan {0:N1} GB; hay {1:N1} GB de RAM libre y {2:N1} GB reservables. Cierra programas o reinicia la PC.' -f ($necesita/1KB), ($m.LibreMB/1KB), ($m.CommitLibreMB/1KB)) +
        $(if ($c.MemoriaMB -gt $menor.MemoriaMB) { " También puedes poner Perfil = 'minimo' en config.psd1." }) +
        "`nLos programas que más memoria usan:`n" + ($mayores -join "`n")
}

function Get-DiscoLibreGB([string]$Ruta) {
    [math]::Round((New-Object IO.DriveInfo([IO.Path]::GetPathRoot($Ruta))).AvailableFreeSpace / 1GB, 1)
}

function Find-Java21 {
    $casas = @($env:JAVA_HOME)
    foreach ($base in "$env:ProgramFiles\Microsoft", "$env:ProgramFiles\Eclipse Adoptium", "$env:ProgramFiles\Java") {
        if (Test-Path -LiteralPath $base) {
            $casas += Get-ChildItem -LiteralPath $base -Directory | Where-Object Name -match '^jdk-?21' |
                Sort-Object LastWriteTime -Descending | ForEach-Object FullName
        }
    }
    foreach ($casa in $casas | Where-Object { $_ }) {
        $exe = Join-Path $casa 'bin\java.exe'; $rel = Join-Path $casa 'release'
        if ((Test-Path -LiteralPath $exe) -and (Test-Path -LiteralPath $rel) -and
            ((Get-Content -LiteralPath $rel -Raw) -match 'JAVA_VERSION="21[."]')) { return $exe }
    }
}

function Find-Tailscale {
    $exe = "$env:ProgramFiles\Tailscale\tailscale.exe"
    if (Test-Path -LiteralPath $exe) { $exe }
}

function Get-IPTailscale {
    $exe = Find-Tailscale
    if (-not $exe) { return }
    $ip = & { $ErrorActionPreference = 'Continue'; & $exe ip -4 2>$null } | Select-Object -First 1
    # Solo vale si Windows tiene esa dirección activa ahora mismo.
    if ($ip -and (Get-NetIPAddress -IPAddress $ip -ErrorAction SilentlyContinue)) { "$ip".Trim() }
}

function Resolve-DireccionIP($c) {
    if ($c.DireccionIP -ne 'auto') { return $c.DireccionIP }
    $ip = Get-IPTailscale
    if (-not $ip) { throw 'Tailscale no está conectado. Ábrelo, inicia sesión y vuelve a intentarlo.' }
    $ip
}

# Un archivo abierto en exclusiva hace de cerrojo: Windows lo libera aunque el script falle.
function Open-Cerrojo($c) {
    New-Item -ItemType Directory -Force $c.Estado | Out-Null
    try { [IO.File]::Open((Join-Path $c.Estado 'cerrojo'), 'OpenOrCreate', 'ReadWrite', 'None') }
    catch [IO.IOException] { throw 'El servidor está encendido o hay un respaldo en curso.' }
}

function Test-Encendido($c) {
    if (-not (Test-Path -LiteralPath $c.Estado)) { return $false }
    try { (Open-Cerrojo $c).Dispose(); $false } catch { $true }
}

# Java mantiene bloqueado world\session.lock mientras usa el mundo.
function Test-MundoEnUso($c) {
    $f = Join-Path $c.Mundo 'session.lock'
    if (-not (Test-Path -LiteralPath $f)) { return $false }
    try {
        $s = [IO.File]::Open($f, 'Open', 'ReadWrite', 'ReadWrite')
        try { $s.Lock(0, [math]::Max(1, $s.Length)); $false } finally { $s.Dispose() }
    } catch { $true }
}

# Los demás scripts dejan órdenes en una carpeta; encender.ps1 se las pasa a la consola del juego.
function Send-Orden($c, [string]$Orden) {
    if (-not (Test-Encendido $c)) { throw 'El servidor no está encendido.' }
    $base = Join-Path $c.Cola ('{0:D20}-{1}' -f [DateTime]::UtcNow.Ticks, [guid]::NewGuid().ToString('N').Substring(0, 6))
    [IO.File]::WriteAllText("$base.tmp", $Orden, $script:Utf8)
    Move-Item -LiteralPath "$base.tmp" "$base.orden"
}

function Read-LogDesde([string]$Ruta, [long]$Posicion) {
    if (-not (Test-Path -LiteralPath $Ruta)) { return '' }
    $s = [IO.File]::Open($Ruta, 'Open', 'Read', 'ReadWrite,Delete')
    try {
        if ($Posicion -gt $s.Length) { $Posicion = 0 }
        [void]$s.Seek($Posicion, 'Begin')
        (New-Object IO.StreamReader($s, $script:Utf8)).ReadToEnd()
    } finally { $s.Dispose() }
}
function Get-FinLog([string]$Ruta) { if (Test-Path -LiteralPath $Ruta) { (Get-Item -LiteralPath $Ruta).Length } else { 0 } }

function Wait-Log($c, [string]$Patron, [long]$Desde, [int]$Segundos) {
    $fin = (Get-Date).AddSeconds($Segundos)
    while ((Get-Date) -lt $fin) {
        $t = Read-LogDesde $c.Log $Desde
        if ($t -match $Patron) { return $t }
        if (-not (Test-Encendido $c)) { throw 'El servidor se apagó mientras esperaba.' }
        Start-Sleep -Milliseconds 500
    }
    throw "No hubo respuesta del servidor en $Segundos segundos."
}

function Set-Propiedades([string]$Archivo, [hashtable]$Valores) {
    $lineas = @(Get-Content -LiteralPath $Archivo -Encoding UTF8)
    foreach ($k in $Valores.Keys) {
        $lineas = @($lineas | Where-Object { $_ -notmatch ('^' + [regex]::Escape($k) + '=') }) + "$k=$($Valores[$k])"
    }
    [IO.File]::WriteAllLines($Archivo, [string[]]$lineas, $script:Utf8)
}

function Start-Java([string]$Java, [string]$Carpeta, [string[]]$OpcionesJava) {
    $lock = Read-Lock
    $args1 = "libraries/net/neoforged/neoforge/$($lock.neoforge.version)/win_args.txt"
    if (-not (Test-Path -LiteralPath (Join-Path $Carpeta $args1))) { throw 'NeoForge no está instalado. Ejecuta primero Instalar.bat.' }
    [IO.File]::WriteAllLines((Join-Path $Carpeta 'user_jvm_args.txt'), $OpcionesJava, $script:Utf8)
    $i = New-Object Diagnostics.ProcessStartInfo
    $i.FileName = $Java
    $i.Arguments = "@user_jvm_args.txt @$args1 nogui"
    $i.WorkingDirectory = $Carpeta
    $i.UseShellExecute = $false
    $i.RedirectStandardInput = $true
    # Con la consola en UTF-8, .NET antepone un BOM invisible y Minecraft ignora la primera orden.
    try { [Console]::InputEncoding = $script:Utf8 } catch [IO.IOException] { }   # sin consola
    $p = [Diagnostics.Process]::Start($i)
    Send-Consola $p ''   # si aun así hubiera BOM, lo absorbe esta línea vacía
    $p
}
function Send-Consola($Proceso, [string]$Orden) {
    $b = $script:Utf8.GetBytes($Orden + "`n")
    $s = $Proceso.StandardInput.BaseStream
    $s.Write($b, 0, $b.Length); $s.Flush()
}

function Get-Sha256Flujo($Flujo) {
    $h = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($h.ComputeHash($Flujo)) } finally { $h.Dispose() }
}

# Crea el respaldo, compara cada archivo con el original y solo entonces borra los antiguos.
# Quien llame debe tener el cerrojo.
function New-Respaldo($c) {
    if (-not (Test-Path -LiteralPath (Join-Path $c.Mundo 'level.dat'))) { throw 'No hay un mundo que respaldar.' }
    if (Test-MundoEnUso $c) { throw 'El mundo sigue en uso por Java; no se puede respaldar ahora.' }
    New-Item -ItemType Directory -Force $c.Respaldos | Out-Null
    $archivos = @(Get-ChildItem -LiteralPath $c.Mundo -Recurse -File -Force | Where-Object Name -ne 'session.lock')
    $gb = ($archivos | Measure-Object Length -Sum).Sum / 1GB
    if ((Get-DiscoLibreGB $c.Respaldos) -lt ($gb + 2)) {
        throw ('Falta disco: el mundo ocupa {0:N1} GB y conviene dejar 2 GB libres. No se borró ningún respaldo.' -f $gb)
    }
    $destino = Join-Path $c.Respaldos ('mundo-{0:yyyyMMdd-HHmmss}.zip' -f (Get-Date))
    $parcial = "$destino.parcial"
    Write-Host ('Respaldando el mundo ({0:N2} GB)...' -f $gb)
    try {
        $zip = [IO.Compression.ZipFile]::Open($parcial, 'Create')
        try {
            foreach ($a in $archivos) {
                $nombre = 'world/' + $a.FullName.Substring($c.Mundo.Length + 1).Replace('\', '/')
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $a.FullName, $nombre, 'Fastest')
            }
        } finally { $zip.Dispose() }
        $zip = [IO.Compression.ZipFile]::OpenRead($parcial)
        try {
            if ($zip.Entries.Count -ne $archivos.Count) { throw 'El respaldo está incompleto.' }
            foreach ($a in $archivos) {
                $e = $zip.GetEntry('world/' + $a.FullName.Substring($c.Mundo.Length + 1).Replace('\', '/'))
                $s1 = $e.Open(); $s2 = [IO.File]::OpenRead($a.FullName)
                try { if ((Get-Sha256Flujo $s1) -ne (Get-Sha256Flujo $s2)) { throw "El respaldo no coincide en $($a.Name)." } }
                finally { $s1.Dispose(); $s2.Dispose() }
            }
        } finally { $zip.Dispose() }
        Move-Item -LiteralPath $parcial $destino
    } catch {
        if (Test-Path -LiteralPath $parcial) { Remove-Item -LiteralPath $parcial }
        throw
    }
    Get-ChildItem -LiteralPath $c.Respaldos -Filter 'mundo-*.zip' | Sort-Object Name -Descending |
        Select-Object -Skip ([math]::Max(1, $c.RespaldosMaximos)) | Remove-Item
    Write-Ok "Respaldo verificado: $destino"
}
