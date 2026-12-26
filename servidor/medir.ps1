# Guarda TPS, MSPT y memoria de spark en un archivo local. El servidor debe estar encendido.
param([string]$Config, [string]$Nombre = 'sesion', [int]$Muestras = 1)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
New-Item -ItemType Directory -Force $c.Mediciones | Out-Null

# Cada dato se lee por separado: si uno falla, los demás se guardan igual.
function Get-LineaMemoria {
    $java = $ram = $pag = 'no disponible'
    try {
        $encender = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" |
            Where-Object CommandLine -match 'encender\.ps1' | ForEach-Object ProcessId)
        $hallados = @(Get-CimInstance Win32_Process -Filter "Name='java.exe'" |
            Where-Object { $encender -contains $_.ParentProcessId -or $_.CommandLine -like '*@user_jvm_args.txt*' })
        if ($hallados.Count -eq 1) {
            $p = Get-Process -Id $hallados[0].ProcessId
            $java = 'PID {0}, WorkingSet {1:N0} MB, privada {2:N0} MB, pico {3:N0} MB' -f $p.Id, ($p.WorkingSet64/1MB), ($p.PrivateMemorySize64/1MB), ($p.PeakWorkingSet64/1MB)
        } elseif ($hallados) { $java = "hay $($hallados.Count) procesos posibles (PID $($hallados.ProcessId -join ', ')); no se elige ninguno" }
        else { $java = 'no se encontró el proceso del servidor' }
    } catch { }
    try { $ram = '{0:N0} MB' -f (Get-Memoria).LibreMB } catch { }
    # CIM y no Get-Counter: los nombres de contador se traducen en Windows en español.
    try { $pag = '{0}' -f (Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).PagesInputPersec } catch { }
    "Java: $java | RAM libre: $ram | Páginas/s leídas del disco: $pag"
}

$sal = Join-Path $c.Mediciones ('{0}-{1:yyyyMMdd-HHmmss}.txt' -f ($Nombre -replace '[^\w-]', '_'), (Get-Date))
for ($i = 1; $i -le $Muestras; $i++) {
    $desde = Get-FinLog $c.Log
    foreach ($o in 'list', 'spark tps', 'spark gc') { Send-Orden $c $o }
    Start-Sleep 5
    $t = (Read-LogDesde $c.Log $desde) + "`r`n" + (Get-LineaMemoria)
    [IO.File]::AppendAllText($sal, "=== $(Get-Date -Format s)`r`n$t`r`n", $script:Utf8)
    Write-Host $t
    if ($i -lt $Muestras) { Start-Sleep 60 }
}
Write-Ok "Guardado en $sal"
