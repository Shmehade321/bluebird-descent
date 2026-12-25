# Builds the Windows game into build\game. Fetches Godot 4.8 into .tools on first use (about 1 GB) and checks it against the published SHA-512 sums.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot; $gd = Join-Path $root '.tools\godot'; $tpl = Join-Path $gd 'editor_data\export_templates\4.8.stable'
$base = 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable'
function Get-Verified($name, $out) {
    curl.exe -fL --retry 3 -o $out "$base/$name"; if ($LASTEXITCODE) { throw "Download failed: $name" }
    $line = (curl.exe -fsL "$base/SHA512-SUMS.txt") -split "`n" | Where-Object { $_ -match ([regex]::Escape($name) + '\s*$') }
    if (-not $line -or (Get-FileHash $out -Algorithm SHA512).Hash -ne ($line -split '\s+')[0]) { Remove-Item $out; throw "Checksum mismatch: $name" }
}
New-Item -ItemType Directory -Force $gd, (Join-Path $root 'build\game') | Out-Null
$exe = Join-Path $gd 'Godot_v4.8-stable_win64_console.exe'
if (-not (Test-Path $exe)) {
    $z = Join-Path $gd 'godot.zip'; Get-Verified 'Godot_v4.8-stable_win64.exe.zip' $z; Expand-Archive $z $gd -Force; Remove-Item $z
    New-Item -ItemType File -Force (Join-Path $gd '._sc_') | Out-Null
}
if (-not (Test-Path (Join-Path $tpl 'windows_release_x86_64.exe'))) {
    $z = Join-Path $gd 'templates.zip'; Get-Verified 'Godot_v4.8-stable_export_templates.tpz' $z
    $t = Join-Path $gd 'tpl'; Expand-Archive $z $t -Force; New-Item -ItemType Directory -Force $tpl | Out-Null
    Copy-Item (Join-Path $t 'templates\windows_release_x86_64.exe'), (Join-Path $t 'templates\windows_debug_x86_64.exe') $tpl; Remove-Item $z, $t -Recurse
}
New-Item -ItemType File -Force (Join-Path $root 'build\.gdignore') | Out-Null
& $exe --headless --path $root --import | Out-Null
& $exe --headless --path $root --export-release Windows (Join-Path $root 'build\game\BluebirdDescent.exe') | Out-Null
Copy-Item (Join-Path $root 'LICENSE'), (Join-Path $root 'LICENSING.md'), (Join-Path $root 'THIRD_PARTY.md') (Join-Path $root 'build\game')
Copy-Item (Join-Path $root 'assets\fonts\OFL-Barlow.txt') (Join-Path $root 'build\game')
if (-not (Test-Path (Join-Path $root 'build\game\BluebirdDescent.pck'))) { throw 'Export failed' }
"Built $root\build\game\BluebirdDescent.exe"
