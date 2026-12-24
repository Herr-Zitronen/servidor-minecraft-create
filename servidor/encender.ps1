# Enciende el servidor, atiende su consola y respalda el mundo cuando se apaga bien.
param([string]$Config)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$java = Find-Java21
if (-not $java) { throw 'Falta Java 21. Ejecuta primero Instalar.bat.' }
$cerrojo = Open-Cerrojo $c
$eula = Join-Path $c.Carpeta 'eula.txt'
if (-not ((Test-Path -LiteralPath $eula) -and (Get-Content -LiteralPath $eula -Raw) -match '(?m)^eula=true')) { throw 'Falta aceptar la licencia. Ejecuta Instalar.bat.' }
if (Test-MundoEnUso $c) { throw 'Otro proceso de Java está usando este mundo. Ciérralo antes de continuar.' }

$m = Get-Memoria; $necesita = $c.MemoriaMB + $c.MargenJavaMB
if ([math]::Min($m.LibreMB, $m.CommitLibreMB) -lt $necesita) {
    throw ('No hay memoria suficiente: se necesitan {0:N1} GB; hay {1:N1} GB de RAM libre y {2:N1} GB reservables. Cierra programas o baja MemoriaMB en config.psd1.' -f ($necesita/1KB), ($m.LibreMB/1KB), ($m.CommitLibreMB/1KB))
}
$disco = Get-DiscoLibreGB $c.Carpeta
if ($disco -lt $c.DiscoLibreMinimoGB) { throw "Solo quedan $disco GB libres en disco; el mínimo es $($c.DiscoLibreMinimoGB) GB." }

$ip = Resolve-DireccionIP $c
Set-Propiedades (Join-Path $c.Carpeta 'server.properties') @{ 'server-ip' = $ip; 'server-port' = $c.Puerto }
New-Item -ItemType Directory -Force $c.Cola | Out-Null
Get-ChildItem -LiteralPath $c.Cola -File | Remove-Item   # órdenes de una sesión anterior

$opciones = @("-Xms$([math]::Min(2048, $c.MemoriaMB))M", "-Xmx$($c.MemoriaMB)M") + (Get-Content -LiteralPath "$PSScriptRoot\plantillas\java-g1.txt")
$caidas = Join-Path $c.Carpeta 'crash-reports'
$inicio = Get-Date

# Evita la suspensión mientras este script siga vivo; no cambia el plan de energía.
$api = Add-Type -Name Energia -Namespace Kit -PassThru -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void]$api::SetThreadExecutionState([uint32]2147483649)

$teclado = -not [Console]::IsInputRedirected
if ($teclado) { [Console]::TreatControlCAsInput = $true }   # Ctrl+C se convierte en un apagado ordenado
Write-Host "Encendiendo en ${ip}:$($c.Puerto) con $($c.MemoriaMB) MB. Escribe 'stop' para apagar; no cierres la ventana con la X." -ForegroundColor Cyan
$p = Start-Java $java $c.Carpeta $opciones
try {
    $linea = ''
    while (-not $p.HasExited) {
        try {
            foreach ($f in Get-ChildItem -LiteralPath $c.Cola -Filter '*.orden' | Sort-Object Name) {
                Send-Consola $p ([IO.File]::ReadAllText($f.FullName)).Trim()
                Remove-Item -LiteralPath $f.FullName
            }
            while ($teclado -and [Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true)
                if ($k.Key -eq 'C' -and $k.Modifiers -eq 'Control') { Write-Host "`nApagando..."; Send-Consola $p 'stop' }
                elseif ($k.Key -eq 'Enter') { Write-Host ''; if ($linea) { Send-Consola $p $linea }; $linea = '' }
                elseif ($k.Key -eq 'Backspace') { if ($linea) { $linea = $linea.Substring(0, $linea.Length - 1); Write-Host "`b `b" -NoNewline } }
                elseif ([int]$k.KeyChar -ge 32) { $linea += $k.KeyChar; Write-Host $k.KeyChar -NoNewline }
            }
        } catch [IO.IOException] { }   # Java se cerró justo mientras le escribíamos
        Start-Sleep -Milliseconds 200
    }
    $p.WaitForExit()
} finally {
    if (-not $p.HasExited) { Send-Consola $p 'stop'; $p.WaitForExit() }
    if ($teclado) { [Console]::TreatControlCAsInput = $false }
    [void]$api::SetThreadExecutionState([uint32]2147483648)
}

$caida = (Test-Path -LiteralPath $caidas) -and (Get-ChildItem -LiteralPath $caidas -File | Where-Object LastWriteTime -ge $inicio)
$guardado = (Read-LogDesde $c.Log 0) -match 'All dimensions are saved'
if ($p.ExitCode -ne 0 -or $caida -or -not $guardado) {
    throw "El servidor no cerró bien (código $($p.ExitCode)). NO se hizo respaldo y los anteriores siguen intactos. Revisa logs\latest.log y crash-reports."
}
New-Respaldo $c
$cerrojo.Dispose()
Write-Ok 'Servidor apagado.'
