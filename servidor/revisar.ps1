# Solo lectura: muestra si este equipo puede hospedar el servidor.
param([string]$Config)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$m = Get-Memoria; $necesita = $c.MemoriaMB + $c.MargenJavaMB; $disco = Get-DiscoLibreGB $c.Carpeta
$malo = $false
Write-Host "Windows : $((Get-CimInstance Win32_OperatingSystem).Caption)"
Write-Host "CPU     : $($cpu.Name.Trim()) ($($cpu.NumberOfCores) núcleos)"
Write-Host ('RAM     : {0:N1} GB en total, {1:N1} GB libres; el servidor necesita {2:N1} GB' -f ($m.TotalMB/1KB), ($m.LibreMB/1KB), ($necesita/1KB))
Write-Host "Perfil  : $($c.Perfil) (heap $($c.MemoriaMB) MB, visión $($c.DistanciaVision), simulación $($c.DistanciaSimulacion))"
Write-Host "Disco   : $disco GB libres"
Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "          $($_.FriendlyName) ($($_.MediaType))" }
$equipo = Get-RamEquipo $necesita $c.JuegaAqui
$problema = Get-ProblemaMemoria $c $m
if ($m.TotalMB -lt $equipo -and $c.Perfil -ne 'ninguno') {
    $problema = 'La RAM total es insuficiente: hacen falta {0:N1} GB contando Windows{1}. Usa un perfil menor o baja MemoriaMB en config.psd1.' -f ($equipo/1KB), $(if ($c.JuegaAqui) { ' y el juego' })
}
if ($problema) { $malo = $true; Write-Aviso $problema } else { Write-Ok 'La RAM alcanza.' }
if ($disco -lt $c.DiscoLibreMinimoGB) { $malo = $true; Write-Aviso "Se recomiendan al menos $($c.DiscoLibreMinimoGB) GB libres." } else { Write-Ok 'El disco alcanza.' }
if (Find-Java21) { Write-Ok 'Java 21 instalado.' } else { Write-Aviso 'Falta Java 21; lo instala Instalar.bat.' }
$ip = Get-IPTailscale
if ($ip) { Write-Ok "Tailscale conectado: $ip" } else { Write-Aviso 'Tailscale no está instalado o conectado.' }
if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { Write-Aviso 'Es una laptop: mantenla conectada a la corriente y con la tapa abierta.' }
if ($malo) { exit 2 }
