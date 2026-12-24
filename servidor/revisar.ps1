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
Write-Host "Disco   : $disco GB libres"
Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "          $($_.FriendlyName) ($($_.MediaType))" }
if ($m.TotalMB -lt $necesita + 4096) { $malo = $true; Write-Aviso 'La RAM total es insuficiente. Baja MemoriaMB en config.psd1.' }
elseif ([math]::Min($m.LibreMB, $m.CommitLibreMB) -lt $necesita) { $malo = $true; Write-Aviso 'Ahora no hay RAM libre suficiente. Cierra programas antes de encender.' }
else { Write-Ok 'La RAM alcanza.' }
if ($disco -lt $c.DiscoLibreMinimoGB) { $malo = $true; Write-Aviso "Se recomiendan al menos $($c.DiscoLibreMinimoGB) GB libres." } else { Write-Ok 'El disco alcanza.' }
if (Find-Java21) { Write-Ok 'Java 21 instalado.' } else { Write-Aviso 'Falta Java 21; lo instala Instalar.bat.' }
$ip = Get-IPTailscale
if ($ip) { Write-Ok "Tailscale conectado: $ip" } else { Write-Aviso 'Tailscale no está instalado o conectado.' }
if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { Write-Aviso 'Es una laptop: mantenla conectada a la corriente y con la tapa abierta.' }
if ($malo) { exit 2 }
