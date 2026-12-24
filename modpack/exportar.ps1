# Genera dist\*.mrpack desde mods.lock.json. El paquete solo lleva enlaces a Modrinth y hashes.
param([string]$Version = '1.0.0')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$raiz = Split-Path -Parent $PSScriptRoot
$lock = Get-Content -LiteralPath "$raiz\mods.lock.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$files = @($lock.mods | Where-Object lado -ne 'servidor' | ForEach-Object {
    [ordered]@{
        path = "mods/$($_.archivo)"
        hashes = [ordered]@{ sha1 = $_.sha1; sha512 = $_.sha512 }
        env = [ordered]@{ client = 'required'; server = $(if ($_.lado -eq 'cliente') { 'unsupported' } else { 'required' }) }
        downloads = @($_.url)
        fileSize = $_.tamano
    }
})
$json = [ordered]@{
    formatVersion = 1; game = 'minecraft'; versionId = $Version; name = 'Create y Aventura'
    summary = 'Modpack para el servidor privado'
    files = $files
    dependencies = [ordered]@{ minecraft = $lock.minecraft; neoforge = $lock.neoforge.version }
} | ConvertTo-Json -Depth 6
New-Item -ItemType Directory -Force "$raiz\dist" | Out-Null
$sal = "$raiz\dist\CreateYAventura-$Version.mrpack"
if (Test-Path -LiteralPath $sal) { Remove-Item -LiteralPath $sal }
$zip = [IO.Compression.ZipFile]::Open($sal, 'Create')
try {
    $w = New-Object IO.StreamWriter($zip.CreateEntry('modrinth.index.json').Open(), (New-Object Text.UTF8Encoding($false)))
    $w.Write($json); $w.Dispose()
} finally { $zip.Dispose() }
Write-Host "Modpack: $sal ($($files.Count) mods)"
