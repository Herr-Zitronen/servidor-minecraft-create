# Mide el mismo escenario sin y con optimizaciones, en mundos desechables. El servidor debe estar apagado.
# Es una carga artificial y repetible: no sustituye la medición con jugadores reales.
param([string]$Config, [string]$Semilla = '20261224', [int]$RadioGeneracion = 320)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config; $lock = Read-Lock; $java = Find-Java21
if (-not $java) { throw 'Falta Java 21. Ejecuta primero Instalar.bat.' }
$cerrojo = Open-Cerrojo $c
$m = Get-Memoria
if ([math]::Min($m.LibreMB, $m.CommitLibreMB) -lt $c.MemoriaMB + $c.MargenJavaMB) { throw 'No hay memoria libre suficiente. Cierra programas y repite.' }
$raiz = Join-Path $c.Carpeta 'comparacion'
if (Test-Path -LiteralPath $raiz) { throw "Ya existe $raiz de una prueba anterior. Revísala y bórrala antes de repetir." }
$heap = @("-Xms$([math]::Min(2048, $c.MemoriaMB))M", "-Xmx$($c.MemoriaMB)M")
$opt = @($lock.mods | Where-Object { $_.id -in 'lithium', 'ferrite-core', 'modernfix' } | ForEach-Object archivo)
$perfiles = @(
    @{ Nombre = 'antes';   Quitar = $opt; Java = $heap },
    @{ Nombre = 'despues'; Quitar = @();  Java = $heap + (Get-Content -LiteralPath "$PSScriptRoot\plantillas\java-g1.txt") })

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

$res = foreach ($pf in $perfiles) {
    $d = Join-Path $raiz $pf.Nombre
    New-Item -ItemType Directory -Force "$d\mods" | Out-Null
    Copy-Item -LiteralPath (Join-Path $c.Carpeta 'libraries') $d -Recurse
    Copy-Item -LiteralPath (Join-Path $c.Carpeta 'eula.txt') $d
    Copy-Item -LiteralPath "$PSScriptRoot\plantillas\server.properties" $d
    Get-ChildItem -LiteralPath (Join-Path $c.Carpeta 'mods') -Filter '*.jar' | Where-Object { $pf.Quitar -notcontains $_.Name } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName "$d\mods" }
    Set-Propiedades "$d\server.properties" @{ 'server-ip' = '127.0.0.1'; 'server-port' = 25599; 'level-seed' = $Semilla }
    $log = "$d\logs\latest.log"
    Write-Host "`n### Perfil: $($pf.Nombre)" -ForegroundColor Cyan
    $t0 = Get-Date
    $p = Start-Java $java $d $pf.Java
    try {
        [void](Wait-Texto $p $log 'Done \([\d.,]+s\)!' 0 900)
        $arranque = ((Get-Date) - $t0).TotalSeconds
        $pos = Get-FinLog $log; $t1 = Get-Date
        Send-Consola $p "chunky start minecraft:overworld square 0 0 $RadioGeneracion"
        [void](Wait-Texto $p $log 'Task finished for minecraft:overworld' $pos 900)
        $gen = ((Get-Date) - $t1).TotalSeconds
        # 256 chunks siempre activos y 300 criaturas: carga fija de lógica e inteligencia artificial.
        Send-Consola $p 'forceload add -128 -128 127 127'
        Send-Consola $p 'gamerule doMobSpawning false'
        for ($i = 0; $i -lt 300; $i++) {
            $x = -60 + 8 * ($i % 15); $z = -60 + 8 * [math]::Floor($i / 20)
            Send-Consola $p "execute positioned $x 0 $z positioned over motion_blocking run summon minecraft:$(@('villager','cow','sheep')[$i % 3]) ~ ~ ~ {PersistenceRequired:1b}"
        }
        Start-Sleep 90   # 25 s de estabilización y más de 60 s para la ventana de 1 minuto de spark
        $pos = Get-FinLog $log
        Send-Consola $p 'spark tps'; Send-Consola $p 'spark gc'; Start-Sleep 5
        $txt = Read-LogDesde $log $pos
        $p.Refresh(); $ram = $p.WorkingSet64 / 1MB
        Send-Consola $p 'stop'
        [pscustomobject]@{ Perfil = $pf.Nombre; ArranqueS = [math]::Round($arranque); GeneracionS = [math]::Round($gen); RamMB = [math]::Round($ram); Spark = $txt }
    } finally {
        if (-not $p.HasExited) { Send-Consola $p 'stop'; if (-not $p.WaitForExit(120000)) { $p.Kill() } }
    }
}
New-Item -ItemType Directory -Force $c.Mediciones | Out-Null
$sal = Join-Path $c.Mediciones ('comparacion-{0:yyyyMMdd-HHmmss}.txt' -f (Get-Date))
$texto = ($res | Format-Table Perfil, ArranqueS, GeneracionS, RamMB -AutoSize | Out-String) + (($res | ForEach-Object { "### $($_.Perfil)`r`n$($_.Spark)" }) -join "`r`n")
[IO.File]::WriteAllText($sal, $texto, $script:Utf8)
Write-Host $texto
Remove-Item -LiteralPath $raiz -Recurse   # solo contiene los mundos desechables creados arriba
$cerrojo.Dispose()
Write-Ok "Guardado en $sal"
