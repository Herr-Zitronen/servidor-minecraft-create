# Prueba de extremo a extremo sobre una instalación desechable. Pensada para la CI, no para el servidor real.
param([Parameter(Mandatory)][string]$Carpeta, [ValidateSet('completo', 'medio', 'minimo')][string]$Perfil = 'minimo')
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent $PSScriptRoot; $srv = "$kit\servidor"
if (Test-Path -LiteralPath $Carpeta) { throw "La carpeta $Carpeta ya existe; usa una nueva." }
New-Item -ItemType Directory $Carpeta | Out-Null
function New-Config([string]$Memoria = "Perfil='$Perfil'") {
    $f = Join-Path $env:TEMP "kit-$([guid]::NewGuid().ToString('N')).psd1"
    "@{ Carpeta='$Carpeta'; $Memoria; DireccionIP='127.0.0.1'; Puerto=25565; RespaldosMaximos=2; DiscoLibreMinimoGB=5; RadioMundo=3000; RadioNether=160; RadioEnd=160 }" | Set-Content -LiteralPath $f -Encoding UTF8
    $f
}
$cfg = New-Config
$vision, $simulacion = @{ completo = 8, 6; medio = 7, 5; minimo = 6, 4 }[$Perfil]
. "$srv\comun.ps1"; $c = Read-Configuracion $cfg
function Invoke-Kit([string]$Nombre, [string[]]$Mas = @(), [string]$Conf = $cfg) {
    $ErrorActionPreference = 'Continue'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$srv\$Nombre.ps1" -Config $Conf @Mas | Out-Host
    $script:codigo = $LASTEXITCODE
}
function Assert([bool]$Cond, [string]$Que) { if ($Cond) { Write-Ok $Que } else { throw "FALLÓ: $Que" } }
function Start-Servidor {
    $n = [guid]::NewGuid().ToString('N')
    if (Test-Path -LiteralPath $c.Log) { Remove-Item -LiteralPath $c.Log }
    $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$srv\encender.ps1`" -Config `"$cfg`"" -PassThru -NoNewWindow -RedirectStandardOutput "$env:TEMP\$n.log" -RedirectStandardError "$env:TEMP\$n.err"
    [void]$p.Handle
    $fin = (Get-Date).AddMinutes(12)
    while ((Read-LogDesde $c.Log 0) -notmatch 'Done \([\d.,]+s\)!') {
        if ($p.HasExited -or (Get-Date) -gt $fin) { Get-Content "$env:TEMP\$n.log" -Tail 60 | Out-Host; throw 'FALLÓ: el servidor no llegó a Done' }
        Start-Sleep 1
    }
    $p
}
function Get-Zips { @(Get-ChildItem -LiteralPath $c.Respaldos -Filter 'mundo-*.zip' -ErrorAction SilentlyContinue) }

[IO.File]::WriteAllText("$Carpeta\eula.txt", "eula=true`n")
Invoke-Kit 'instalar'; Assert ($codigo -eq 0) 'Instalación completa'
Invoke-Kit 'instalar'; Assert ($codigo -eq 0) 'La instalación se puede repetir'
Invoke-Kit 'encender' @() (New-Config 'MemoriaMB=900000'); Assert ($codigo -eq 1) 'Se niega a encender sin memoria suficiente'

$p = Start-Servidor
Assert $true 'El servidor llega a Done con todos los mods'
$con = @(Get-NetTCPConnection -State Listen -LocalPort 25565)
Assert (($con.LocalAddress | Select-Object -Unique) -eq '127.0.0.1') 'Escucha solo en la dirección configurada'
$prop = Get-Content -LiteralPath "$Carpeta\server.properties"
foreach ($x in 'online-mode=true', 'white-list=true', 'enforce-whitelist=true', "view-distance=$vision", "simulation-distance=$simulacion", 'enable-rcon=false') { Assert ($prop -contains $x) $x }
python "$PSScriptRoot\conexion.py" 127.0.0.1 25565; Assert ($LASTEXITCODE -eq 0) 'Exige cuenta oficial al conectar'
Invoke-Kit 'encender'; Assert ($codigo -eq 1) 'Impide encenderlo dos veces'
Invoke-Kit 'respaldar'; Assert ($codigo -eq 1) 'Impide respaldar con el servidor encendido'
Invoke-Kit 'pregenerar' @('-Muestra'); Assert ($codigo -eq 0) 'Muestra de pregeneración'
Invoke-Kit 'pregenerar' @('-Verificar'); Assert ($codigo -eq 0) 'Búsqueda de estructuras dentro del borde'
Invoke-Kit 'medir'; Assert ($codigo -eq 0) 'Medición con spark'
$med = Get-ChildItem -LiteralPath $c.Mediciones -Filter 'sesion-*.txt' | Select-Object -Last 1
Assert ((Get-Content -LiteralPath $med.FullName -Raw) -match 'TPS from last') 'La medición contiene los TPS'
Assert ((Get-Content -LiteralPath $med.FullName -Raw) -match 'WorkingSet \d') 'La medición contiene la memoria del proceso'
Copy-Item -LiteralPath $c.Log "$Carpeta\logs\ciclo.txt"
Invoke-Kit 'apagar'; $p.WaitForExit()
Assert ($codigo -eq 0 -and $p.ExitCode -eq 0) 'Apagado ordenado con respaldo'
Assert ((Get-Zips).Count -eq 1) 'Hay un respaldo'

$h = (Get-FileHash -LiteralPath "$($c.Mundo)\level.dat").Hash
[IO.File]::WriteAllText("$($c.Mundo)\level.dat", 'dañado')
Invoke-Kit 'restaurar' @('-SinPreguntar', '-Archivo', (Get-Zips)[0].FullName)
Assert ($codigo -eq 0 -and (Get-FileHash -LiteralPath "$($c.Mundo)\level.dat").Hash -eq $h) 'Restauración idéntica'

$p = Start-Servidor
Assert $true 'El mundo restaurado vuelve a abrir'
Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id) AND Name='java.exe'" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$p.WaitForExit()
Assert ($p.ExitCode -eq 1 -and (Get-Zips).Count -eq 1) 'Tras un cierre brusco no crea ni borra respaldos'

$err = @(Select-String -LiteralPath "$Carpeta\logs\ciclo.txt" -Pattern '/(ERROR|FATAL)\]' | ForEach-Object Line)
Write-Host "`nLíneas ERROR/FATAL en el registro: $($err.Count)"; $err | Select-Object -First 40 | Out-Host
Write-Ok 'Ciclo completo superado'
