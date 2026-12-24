# Genera en dist\ el .zip para el anfitrión y el .mrpack para los jugadores.
param([string]$Version = '1.0.0')
$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\modpack\exportar.ps1" -Version $Version
$sal = "$PSScriptRoot\dist\KitServidor-$Version.zip"
if (Test-Path -LiteralPath $sal) { Remove-Item -LiteralPath $sal }
$cosas = @('config.psd1', 'mods.lock.json', 'servidor', 'docs\ANFITRION.md') + @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.bat' | ForEach-Object Name)
Compress-Archive -Path ($cosas | ForEach-Object { Join-Path $PSScriptRoot $_ }) -DestinationPath $sal
Write-Host "Kit: $sal"
