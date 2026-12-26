# Mide el mismo escenario sin y con optimizaciones, en mundos desechables. El servidor debe estar apagado.
# Es una carga artificial y repetible: no sustituye la medición con jugadores reales.
# -Perfiles compara los perfiles de memoria con todos los mods y diez zonas activas separadas.
param([string]$Config, [string]$Semilla = '20261224', [int]$RadioGeneracion = 320, [switch]$Perfiles)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config; $lock = Read-Lock; $java = Find-Java21
if (-not $java) { throw 'Falta Java 21. Ejecuta primero Instalar.bat.' }
$cerrojo = Open-Cerrojo $c
$exigido = $c
if ($Perfiles) {
    $jcmd = Join-Path (Split-Path -Parent $java) 'jcmd.exe'
    if (-not (Test-Path -LiteralPath $jcmd)) { throw "Falta $jcmd (viene con el JDK)." }
    $exigido = $script:TablaPerfiles[0]   # la mayor variante
}
$problema = Get-ProblemaMemoria $exigido (Get-Memoria)
if ($problema) { throw $problema }
$raiz = Join-Path $c.Carpeta 'comparacion'
if (Test-Path -LiteralPath $raiz) { throw "Ya existe $raiz de una prueba anterior. Revísala y bórrala antes de repetir." }
function Get-Heap([int]$MB) { "-Xms$([math]::Min(2048, $MB))M", "-Xmx$($MB)M" }
$g1 = @(Get-Content -LiteralPath "$PSScriptRoot\plantillas\java-g1.txt")
if ($Perfiles) {
    $variantes = foreach ($nombre in 'completo', 'minimo', 'minimo-ihop45', 'minimo-vision8') {
        $base = $script:TablaPerfiles | Where-Object { $_.Nombre -eq ($nombre -replace '-.*') }
        $opciones = @(Get-Heap $base.MemoriaMB) + $g1 + '-Xlog:gc:file=gc.log'
        if ($nombre -like '*-ihop45') {
            $opciones = $opciones -replace 'InitiatingHeapOccupancyPercent=20$', 'InitiatingHeapOccupancyPercent=45'
            if ($opciones -notcontains '-XX:InitiatingHeapOccupancyPercent=45') { throw 'java-g1.txt ya no tiene InitiatingHeapOccupancyPercent=20.' }
        }
        @{ Nombre = $nombre; Quitar = @(); Java = $opciones; Vision = $(if ($nombre -like '*-vision8') { 8 } else { $base.DistanciaVision }); Simulacion = $base.DistanciaSimulacion }
    }
} else {
    $heap = @(Get-Heap $c.MemoriaMB)
    $opt = @($lock.mods | Where-Object { $_.id -in 'lithium', 'ferrite-core', 'modernfix' } | ForEach-Object archivo)
    $variantes = @(
        @{ Nombre = 'antes';   Quitar = $opt; Java = $heap },
        @{ Nombre = 'despues'; Quitar = @();  Java = $heap + $g1 })
}

function Wait-Texto($P, [string]$Log, [string]$Patron, [long]$Desde, [int]$Seg) {
    $fin = (Get-Date).AddSeconds($Seg)
    while ((Get-Date) -lt $fin) {
        $t = Read-LogDesde $Log $Desde
        if ($t -match $Patron) { return $t }
        if ($t -match 'Unknown or incomplete command.*\s.*chunky') { throw "El servidor no reconoció una orden. Revisa $Log" }
        if ($P.HasExited) { throw "El servidor de prueba se cerró. Revisa $Log" }
        Start-Sleep -Milliseconds 300
    }
    throw "Sin respuesta en $Seg s. Revisa $Log"
}

function Send-Criatura($P, [int]$I, $X, $Z) {
    Send-Consola $P "execute positioned $X 0 $Z positioned over motion_blocking run summon minecraft:$(@('villager','cow','sheep')[$I % 3]) ~ ~ ~ {PersistenceRequired:1b}"
}

# Diez zonas separadas, como jugadores repartidos; los centros (en chunks) son iguales en todas las variantes.
function Add-CargaZonas($P, [string]$Log, [int]$Sim, [int]$Vision) {
    Send-Consola $P 'gamerule doMobSpawning false'
    foreach ($cx in -48, -24, 0, 24, 48) {
        foreach ($cz in -12, 12) {
            $bx = $cx * 16 + 8; $bz = $cz * 16 + 8
            $pos = Get-FinLog $Log
            Send-Consola $P "chunky start minecraft:overworld square $bx $bz $($Vision * 16)"
            Send-Consola $P 'chunky confirm'
            [void](Wait-Texto $P $Log 'Task finished for minecraft:overworld' $pos 900)
            # (2*sim+1) chunks por lado; con simulación 6 son 169, bajo el máximo de 256 por orden.
            Send-Consola $P "forceload add $(($cx - $Sim) * 16) $(($cz - $Sim) * 16) $(($cx + $Sim) * 16 + 15) $(($cz + $Sim) * 16 + 15)"
            # forceload carga 2 anillos más allá de lo activo. Si la visión llega más lejos, 12 chunks sueltos
            # cargan el resto hasta 17x17; también quedan activos, así que exageran un poco la carga.
            if ($Vision -gt $Sim + 2) {
                foreach ($dx in -6, -2, 2, 6) { foreach ($dz in -6, -2, 2, 6) {
                    if ([math]::Max([math]::Abs($dx), [math]::Abs($dz)) -eq 6) { Send-Consola $P "forceload add $(($cx + $dx) * 16) $(($cz + $dz) * 16)" }
                } }
            }
            for ($i = 0; $i -lt 30; $i++) { Send-Criatura $P $i ($bx - 20 + 8 * ($i % 6)) ($bz - 16 + 8 * [math]::Floor($i / 6)) }
            Start-Sleep 2   # que Chunky libere la tarea antes de pedir la siguiente
        }
    }
}

# Las pausas completas de jcmd no cuentan porque el registro se lee antes de llamarlo.
function Get-ResumenGC([string]$Texto) {
    $ms = @([regex]::Matches($Texto, '(?m)GC\(\d+\) Pause .* ([\d.]+)ms\r?$') | ForEach-Object { [double]$_.Groups[1].Value })
    $e = $ms | Measure-Object -Average -Maximum
    @{ Pausas = $ms.Count; MediaMs = [math]::Round([double]$e.Average, 1); MaxMs = [math]::Round([double]$e.Maximum, 1)
       Ciclos = [regex]::Matches($Texto, '(?m)Concurrent Mark Cycle [\d.]+ms\r?$').Count }
}

function Invoke-Jcmd([int]$Id, [string]$Orden) {
    $ErrorActionPreference = 'Continue'
    $t = & $jcmd $Id $Orden 2>&1 | Out-String
    if ($LASTEXITCODE) { throw "jcmd $Orden falló: $t" }
    $t
}

$res = foreach ($pf in $variantes) {
    $d = Join-Path $raiz $pf.Nombre
    New-Item -ItemType Directory -Force "$d\mods" | Out-Null
    Copy-Item -LiteralPath (Join-Path $c.Carpeta 'libraries') $d -Recurse
    Copy-Item -LiteralPath (Join-Path $c.Carpeta 'eula.txt') $d
    Copy-Item -LiteralPath "$PSScriptRoot\plantillas\server.properties" $d
    Get-ChildItem -LiteralPath (Join-Path $c.Carpeta 'mods') -Filter '*.jar' | Where-Object { $pf.Quitar -notcontains $_.Name } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName "$d\mods" }
    Set-Propiedades "$d\server.properties" @{ 'server-ip' = '127.0.0.1'; 'server-port' = 25599; 'level-seed' = $Semilla }
    if ($Perfiles) { Set-Propiedades "$d\server.properties" @{ 'view-distance' = $pf.Vision; 'simulation-distance' = $pf.Simulacion } }
    $log = "$d\logs\latest.log"
    Write-Host "`n### Perfil: $($pf.Nombre)" -ForegroundColor Cyan
    $t0 = Get-Date
    $p = Start-Java $java $d $pf.Java
    try {
        [void](Wait-Texto $p $log 'Done \([\d.,]+s\)!' 0 900)
        $arranque = ((Get-Date) - $t0).TotalSeconds
        $t1 = Get-Date
        if ($Perfiles) {
            Add-CargaZonas $p $log $pf.Simulacion $pf.Vision
            $gen = ((Get-Date) - $t1).TotalSeconds
            Start-Sleep 120
        } else {
            $pos = Get-FinLog $log
            Send-Consola $p "chunky start minecraft:overworld square 0 0 $RadioGeneracion"
            [void](Wait-Texto $p $log 'Task finished for minecraft:overworld' $pos 900)
            $gen = ((Get-Date) - $t1).TotalSeconds
            # 256 chunks siempre activos y 300 criaturas: carga fija de lógica e inteligencia artificial.
            Send-Consola $p 'forceload add -128 -128 127 127'
            Send-Consola $p 'gamerule doMobSpawning false'
            for ($i = 0; $i -lt 300; $i++) { Send-Criatura $p $i (-60 + 8 * ($i % 15)) (-60 + 8 * [math]::Floor($i / 20)) }
            Start-Sleep 90   # 25 s de estabilización y más de 60 s para la ventana de 1 minuto de spark
        }
        $pos = Get-FinLog $log
        Send-Consola $p 'spark tps'; Send-Consola $p 'spark gc'; Start-Sleep 5
        $txt = Read-LogDesde $log $pos
        $p.Refresh(); $ram = $p.WorkingSet64 / 1MB
        $fila = [ordered]@{ Perfil = $pf.Nombre; ArranqueS = [math]::Round($arranque); GeneracionS = [math]::Round($gen); RamMB = [math]::Round($ram) }
        if ($Perfiles) {
            # jcmd va al final: su limpieza completa alteraría el MSPT y el registro de pausas.
            $fila.PicoMB = [math]::Round($p.PeakWorkingSet64 / 1MB)
            $fila.PrivadaMB = [math]::Round($p.PrivateMemorySize64 / 1MB)
            $gc = Get-ResumenGC (Read-LogDesde "$d\gc.log" 0)
            [void](Invoke-Jcmd $p.Id 'GC.class_histogram')   # fuerza la limpieza completa
            $info = Invoke-Jcmd $p.Id 'GC.heap_info'
            if ($info -notmatch 'used (\d+)K') { throw "No se pudo leer el heap: $info" }
            $fila.HeapVivoMB = [math]::Round([int]$Matches[1] / 1KB)
            $fila.Pausas = $gc.Pausas; $fila.PausaMediaMs = $gc.MediaMs; $fila.PausaMaxMs = $gc.MaxMs; $fila.CiclosConc = $gc.Ciclos
        }
        $fila.Spark = $txt
        Send-Consola $p 'stop'
        [pscustomobject]$fila
    } finally {
        if (-not $p.HasExited) { Send-Consola $p 'stop'; if (-not $p.WaitForExit(120000)) { $p.Kill() } }
    }
    if ($Perfiles -and (Read-LogDesde $log 0) -match 'OutOfMemoryError') { throw "Sin memoria (OutOfMemoryError) en $($pf.Nombre). Revisa $log" }
}
New-Item -ItemType Directory -Force $c.Mediciones | Out-Null
$sal = Join-Path $c.Mediciones ('{0}-{1:yyyyMMdd-HHmmss}.txt' -f $(if ($Perfiles) { 'perfiles' } else { 'comparacion' }), (Get-Date))
$texto = ($res | Select-Object * -ExcludeProperty Spark | Format-Table -AutoSize | Out-String -Width 200) + (($res | ForEach-Object { "### $($_.Perfil)`r`n$($_.Spark)" }) -join "`r`n")
[IO.File]::WriteAllText($sal, $texto, $script:Utf8)
Write-Host $texto
Remove-Item -LiteralPath $raiz -Recurse   # solo contiene los mundos desechables creados arriba
$cerrojo.Dispose()
Write-Ok "Guardado en $sal"
