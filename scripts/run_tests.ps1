# Importa si hace falta, corre la suite y el humo. Sale con 1 ante cualquier error.
param([string]$Godot = $(if ($env:GODOT) { $env:GODOT } else { 'C:\Tools\godot\Godot_v4.7.2-stable_win64_console.exe' }), [switch]$Import, [switch]$Stress)
$root = Split-Path $PSScriptRoot -Parent
if (-not (Test-Path $Godot)) { Write-Output "No encuentro Godot en $Godot. Usa -Godot o la variable GODOT."; exit 1 }

function Invoke-Step([string]$name, [string]$arguments) {
    $out = cmd /c "`"$Godot`" --headless --path `"$root`" $arguments 2>&1"
    $code = $LASTEXITCODE
    # La prueba de red provoca a propósito un certificado falso.
    $bad = $out | Where-Object { $_ -notmatch 'TLS handshake error' } | Select-String -Pattern 'SCRIPT ERROR', 'Parse Error', 'Assertion failed', '^\s*ERROR:', 'FALLO', 'ObjectDB instances leaked'
    if ($code -ne 0 -or $bad) { $out | Select-Object -Last 40; Write-Output "FALLA: $name (codigo $code)"; exit 1 }
    $out | Select-String -Pattern '^(OK|HUMO|RED|SIM|ESTRES)' | ForEach-Object { $_.Line }
}

$cache = Join-Path $root '.godot\global_script_class_cache.cfg'
$newest = Get-ChildItem $root -Recurse -Include *.gd, *.tres, *.gdshader -File | Sort-Object LastWriteTime | Select-Object -Last 1
if ($Import -or -not (Test-Path $cache) -or $newest.LastWriteTime -gt (Get-Item $cache).LastWriteTime) { Invoke-Step 'importacion' '--import' }
Invoke-Step 'unitarias' '-s tests/run_tests.gd'
if (Test-Path (Join-Path $root 'tests\smoke.gd')) { Invoke-Step 'humo' '--fixed-fps 60 -s tests/smoke.gd' }
Invoke-Step 'red' '-s tests/net_play.gd'
if ($Stress) { Invoke-Step 'estres' '-s tests/stress.gd' }
Write-Output 'TODO VERDE'
