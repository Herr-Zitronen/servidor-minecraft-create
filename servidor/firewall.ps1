# Permite el puerto del juego solo desde Tailscale. Requiere permisos de administrador.
param([string]$Config)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$yo = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $yo.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Ábrelo con clic derecho > Ejecutar como administrador.' }
$c = Read-Configuracion $Config
$java = Find-Java21
if (-not $java) { throw 'Falta Java 21. Ejecuta primero Instalar.bat.' }
$nombre = 'Minecraft NeoForge (solo Tailscale)'
Get-NetFirewallRule -DisplayName $nombre -ErrorAction SilentlyContinue | Remove-NetFirewallRule
# 100.64.0.0/10 es el rango que usa Tailscale para sus equipos.
New-NetFirewallRule -DisplayName $nombre -Direction Inbound -Action Allow -Protocol TCP -LocalPort $c.Puerto -Program $java -RemoteAddress '100.64.0.0/10' | Out-Null
Write-Ok "Regla creada para TCP $($c.Puerto)."
$otras = Get-NetFirewallApplicationFilter -Program $java -ErrorAction SilentlyContinue | Get-NetFirewallRule |
    Where-Object { $_.DisplayName -ne $nombre -and $_.Direction -eq 'Inbound' -and $_.Enabled -eq 'True' }
foreach ($r in $otras) {
    if ($r.Action -eq 'Block') { Write-Aviso "La regla '$($r.DisplayName)' BLOQUEA este Java e impedirá entrar a tus amigos. Bórrala en Firewall de Windows > Reglas de entrada." }
    else { Write-Aviso "La regla '$($r.DisplayName)' abre este Java a otras redes. Conviene borrarla en Firewall de Windows > Reglas de entrada." }
}
