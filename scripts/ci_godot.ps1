# Instala en el pipeline la version exacta de Godot, comprobando su huella. Define GODOT.
param([switch]$Templates)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$base = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable'

function Get-Checked([string]$file, [string]$hash) {
    $path = Join-Path $env:RUNNER_TEMP $file
    Invoke-WebRequest "$base/$file" -OutFile $path
    if ((Get-FileHash $path -Algorithm SHA512).Hash -ne $hash) { throw "La huella de $file no coincide" }
    return $path
}

$zip = Get-Checked 'Godot_v4.7.2-stable_win64.exe.zip' '83decd58fdf67b9d657958a1ae6bf1929c20785315a81effe245874cdc57acb709bf868e00778a96984338c1b29dafdb453c6847747694621c6ecf5da2259993'
$folder = Join-Path $env:RUNNER_TEMP 'godot'
Expand-Archive $zip $folder
"GODOT=$folder\Godot_v4.7.2-stable_win64_console.exe" | Out-File $env:GITHUB_ENV -Append -Encoding utf8

if ($Templates) {
    $pack = Get-Checked 'Godot_v4.7.2-stable_export_templates.tpz' 'ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079'
    $target = Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable'
    New-Item -ItemType Directory -Force $target | Out-Null
    tar -xf $pack -C $target --strip-components 1
    if ($LASTEXITCODE -ne 0) { throw 'No se pudieron extraer las plantillas' }
}
