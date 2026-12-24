# Comprueba que cada .bat encuentra su script y lee la configuración, desde una carpeta con espacios y paréntesis.
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent $PSScriptRoot
$d = Join-Path ([IO.Path]::GetTempPath()) "Kit de prueba (1) $([guid]::NewGuid().ToString('N').Substring(0, 6))"
New-Item -ItemType Directory $d | Out-Null
Copy-Item "$kit\*.bat", "$kit\config.psd1", "$kit\mods.lock.json", "$kit\servidor" $d -Recurse
$f = "$d\config.psd1"
(Get-Content -LiteralPath $f -Raw -Encoding UTF8).Replace('C:\MinecraftServer', "$d\srv") | Set-Content -LiteralPath $f -Encoding utf8BOM
$esperado = [ordered]@{
    '1-Revisar' = 'RAM     :'; 'Encender' = 'Falta aceptar la licencia|Falta Java 21'; 'Apagar' = 'no est. encendido'; 'Medir' = 'no est. encendido'
    '5-Muestra del mundo' = 'no est. encendido'; '6-Pregenerar mundo' = 'no est. encendido'; 'Respaldar' = 'No hay un mundo'; 'Restaurar' = 'No hay respaldos'
}
$mal = 0
foreach ($b in $esperado.Keys) {
    $i = [Diagnostics.ProcessStartInfo]::new("$d\$b.bat")
    $i.UseShellExecute = $false; $i.RedirectStandardInput = $true; $i.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($i); $p.StandardInput.Close()
    $t = $p.StandardOutput.ReadToEnd(); $p.WaitForExit()
    if ($t -match $esperado[$b]) { "[ OK ] $b" } else { $mal++; "[FALLO] $b`n$t" }
}
Remove-Item -LiteralPath $d -Recurse
if ($mal) { exit 1 }
