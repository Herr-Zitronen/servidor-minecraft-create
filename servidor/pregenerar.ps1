# Fija el borde y genera el mundo por adelantado con Chunky. El servidor debe estar encendido.
# -Muestra genera un área pequeña y estima el total. Repetir el script continúa lo pendiente.
# -Verificar solo comprueba qué estructuras importantes quedan dentro del borde.
param([string]$Config, [switch]$Muestra, [switch]$Verificar)
. "$PSScriptRoot\comun.ps1"
trap { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
$c = Read-Configuracion $Config
$zonas = @(
    @{ Id = 'minecraft:overworld';  Radio = $c.RadioMundo;  Region = 'region' },
    @{ Id = 'minecraft:the_nether'; Radio = $c.RadioNether; Region = 'DIM-1\region' },
    @{ Id = 'minecraft:the_end';    Radio = $c.RadioEnd;    Region = 'DIM1\region' })
function Get-Chunks([int]$Radio) { [math]::Pow(2 * [math]::Ceiling($Radio / 16) + 1, 2) }
function Get-TamanoMundo { (Get-ChildItem -LiteralPath $c.Mundo -Recurse -File -Force | Measure-Object Length -Sum).Sum }
function Invoke-Zona([string]$Id, [int]$Radio) {
    $desde = Get-FinLog $c.Log
    $t = Get-Date
    Send-Orden $c "chunky start $Id square 0 0 $Radio"
    Send-Orden $c 'chunky confirm'
    [void](Wait-Log $c ('Task finished for ' + [regex]::Escape($Id)) $desde 172800)
    ((Get-Date) - $t).TotalSeconds
}
function Test-Estructuras {
    $lista = @(
        @('fortaleza (portal del End)', 'overworld', 'betterstrongholds:stronghold'),
        @('Cataclysm: pirámide maldita', 'overworld', 'cataclysm:cursed_pyramid'),
        @('Cataclysm: prisión helada', 'overworld', 'cataclysm:frosted_prison'),
        @('Cataclysm: acrópolis', 'overworld', 'cataclysm:acropolis'),
        @('Cataclysm: fábrica antigua', 'overworld', 'cataclysm:ancient_factory'),
        @('Cataclysm: ciudad hundida', 'overworld', 'cataclysm:sunken_city'),
        @('Cataclysm: arena ardiente', 'the_nether', 'cataclysm:burning_arena'),
        @('Cataclysm: ciudadela en ruinas', 'the_end', 'cataclysm:ruined_citadel'))
    $fuera = 0
    foreach ($e in $lista) {
        $desde = Get-FinLog $c.Log
        Send-Orden $c "execute in minecraft:$($e[1]) run locate structure $($e[2])"
        $t = Wait-Log $c 'The nearest .+ is at \[|Could not find a structure|There is no structure|Use /locate structure' $desde 170
        if ($t -match 'is at \[(-?\d+), [^,]+, (-?\d+)\]' -and [math]::Max([math]::Abs([int]$Matches[1]), [math]::Abs([int]$Matches[2])) -lt $c.RadioMundo) {
            Write-Ok "$($e[0]) dentro del borde, en $($Matches[1]), $($Matches[2])"
        } else { $fuera++; Write-Aviso "$($e[0]) fuera del borde o no encontrada" }
    }
    if ($fuera) { Write-Host 'Si falta la fortaleza o quieres más jefes, usa otra semilla o aumenta RadioMundo antes de abrir el servidor.' }
}
if ($Verificar) { Test-Estructuras; return }
Send-Orden $c 'worldborder center 0 0'
Send-Orden $c "worldborder set $(2 * $c.RadioMundo)"

if ($Muestra) {
    $radio = [math]::Min(400, $c.RadioMundo)
    $desde = Get-FinLog $c.Log; Send-Orden $c 'save-all flush'; [void](Wait-Log $c 'Saved the game' $desde 300)
    $antes = Get-TamanoMundo
    $inicio = Get-Date
    [void](Invoke-Zona 'minecraft:overworld' $radio)
    $desde = Get-FinLog $c.Log; Send-Orden $c 'save-all flush'; [void](Wait-Log $c 'Saved the game' $desde 300)
    $seg = ((Get-Date) - $inicio).TotalSeconds   # incluye la escritura en disco
    $mb = ((Get-TamanoMundo) - $antes) / 1MB
    $factor = ($zonas | ForEach-Object { Get-Chunks $_.Radio } | Measure-Object -Sum).Sum / (Get-Chunks $radio)
    Write-Host ('Muestra: {0:N0} chunks, {1:N0} s, {2:N0} MB' -f (Get-Chunks $radio), $seg, $mb)
    Write-Host ('Estimación total: {0:N1} horas y {1:N1} GB. Es aproximada: el Nether y el End cuestan distinto.' -f ($seg * $factor / 3600), ($mb * $factor / 1KB))
    return
}
$marca = Join-Path $c.Mundo 'kit-pregenerado.txt'   # viaja con el mundo y sus respaldos
foreach ($z in $zonas) {
    $clave = "$($z.Id) $($z.Radio)"
    if ((Test-Path -LiteralPath $marca) -and (Get-Content -LiteralPath $marca) -contains $clave) { Write-Ok "$clave ya estaba listo"; continue }
    Write-Host "Generando $clave... El avance aparece en la ventana del servidor."
    $seg = Invoke-Zona $z.Id $z.Radio
    Add-Content -LiteralPath $marca $clave
    Write-Ok ('{0} listo en {1:N0} min' -f $clave, ($seg / 60))
}
Test-Estructuras
Write-Ok 'Mundo pregenerado.'
