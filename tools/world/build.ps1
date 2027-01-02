# Windows, PowerShell 7. Keep third-party tools out of the game and exports.
param([switch]$Fetch,[switch]$Publish)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$src = $PSScriptRoot
$lab = Join-Path $root '.godot/worldlab'
New-Item $lab -ItemType Directory -Force | Out-Null
& "$root/tools/godot_still.ps1" -Skript 'init' -NurKlasse

function Expand-WorldTool($Name,$Url,$Digest) {
    $file = "$lab/$Name.zip"
    if (!(Test-Path -LiteralPath $file) -and $Fetch) {
        curl.exe -fsSL --retry 2 -o $file $Url
        if ($LASTEXITCODE) {throw "Download $Name"}
    }
    if (!(Test-Path -LiteralPath $file)) {throw "$Name fehlt. Zum Abruf -Fetch verwenden."}
    if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $Digest) {throw "SHA256 $Name"}
    $files = tar.exe -tf $file
    if ($LASTEXITCODE -or ($files -match '(^[A-Za-z]:|^[/\\]|(^|[/\\])\.\.([/\\]|$))')) {throw "Archiv $Name"}
    New-Item "$lab/$Name" -ItemType Directory -Force | Out-Null
    tar.exe -xf $file -C "$lab/$Name"
    if ($LASTEXITCODE) {throw "Entpacken $Name"}
}

function Confirm-WorldRun([string]$Result,[string]$Output) {
    $Result
    if ($Result -notmatch '^fenster-sichtbar=0 .*zeitablauf=0 exit=0$') {throw $Result}
    if (!(Test-Path -LiteralPath $Output) -or (Get-Item $Output).LastWriteTimeUtc -lt $started) {
        throw "Keine aktuelle Ausgabe $Output"
    }
}

Expand-WorldTool 'Effekseer' 'https://github.com/effekseer/Effekseer/releases/download/1808/Effekseer1.80.8Win.zip' '99a61cd6dae02a63a2025e615e73f0c8f63683e9c141539bc0ab25b6f0b64c45'
Expand-WorldTool 'EffekseerForGodot4' 'https://github.com/effekseer/EffekseerForGodot4/releases/download/1.80.5.1/EffekseerForGodot4-180_5_1.zip' '1a4987f748156b4707659e9b96b9e28dad42614e2862dc63ec0da8408e089cb6'
Expand-WorldTool 'godot_voxel' 'https://github.com/Zylann/godot_voxel/releases/download/v1.7/godot.windows.editor.x86_64.exe.zip' 'e2292adb0b671508ab220fce5bcd052b1c20674a3385d89c6b38601e6e1f956b'
Expand-WorldTool 'Terrain3D' 'https://github.com/TokisanGames/Terrain3D/releases/download/v1.1.0-stable/Terrain3D_v1.1.0-stable.zip' '51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243'
$wicked = "$lab/wicked"
if (!(Test-Path "$wicked/.git") -and $Fetch) {
    git clone --filter=blob:none --sparse --depth=1 --branch v0.72.178 https://github.com/turanszkij/WickedEngine.git $wicked
    if ($LASTEXITCODE) {throw "Wicked Engine"}
    git -C $wicked sparse-checkout set --no-cone '/WickedEngine/*.h' '/WickedEngine/**/*.hpp' '/WickedEngine/**/*.inl' '/WickedEngine/*.hlsli' '/LICENSE*'
    if ($LASTEXITCODE) {throw "Wicked Engine headers"}
}
if ((git -C $wicked rev-parse HEAD) -ne '67d62580eed9dc82784b571eaf6ae1b8995eac12' -or
    (git -C $wicked status --porcelain)) {throw "Wicked Engine v0.72.178 fehlt oder ist verändert"}
$base="$lab/Terrain3D"
$voxel="$lab/godot_voxel/godot.windows.editor.x86_64.exe"
$mmdev="$lab/mmdev"
if (!(Test-Path "$mmdev/.git") -and $Fetch) {
    git clone --depth=1 --branch 1.8 --filter=blob:none --sparse https://github.com/RodZill4/material-maker.git $mmdev
    if ($LASTEXITCODE) {throw "Material Maker"}
}
if ((git -C $mmdev rev-parse HEAD) -ne '7d6daae3c74c09720afe4138ce09699ab3591ce1') {throw "Material Maker 1.8"}
if (!(Test-Path "$mmdev/addons/gut")) {
    git -C $mmdev sparse-checkout set addons/material_maker addons/flexible_layout addons/gut material_maker splash_screen
    if ($LASTEXITCODE) {throw "Material Maker sources"}
}
# Start rendering only when the device is ready and join the worker on exit.
# Patch only the pinned command-line entry point in the dedicated cache.
$cli = (git -C $mmdev show HEAD:parse_args.gd) -join "`n"
if ($LASTEXITCODE) {throw "Material Maker CLI"}
$cli = $cli.Replace('func _ready():',"func _ready():`n`tawait get_tree().create_timer(1.5).timeout")
$cli = $cli.Replace('get_tree().quit()', "await mm_renderer.stop_rendering_thread()`n`tget_tree().quit()")
Set-Content "$mmdev/parse_args.gd" $cli -Encoding utf8
$gd = (Get-Command Godot_v4.7.2-stable_win64_console.exe).Source
$import = Start-Process -FilePath $gd -ArgumentList "--headless --audio-driver Dummy --path `"$mmdev`" --import --log-file `"$lab/mm-import.log`"" -WindowStyle Hidden -Wait -PassThru
if ($import.ExitCode) {throw "Material Maker import"}
$eff="$lab/Effekseer/Effekseer1.80.8Win/Tool/bin/Effekseer.exe"

New-Item -ItemType Directory -Force "$base/.godot" |Out-Null
Copy-Item "$lab/EffekseerForGodot4/EffekseerForGodot4-180_5_1/addons/effekseer" "$base/addons" -Recurse -Force
Set-Content "$base/.godot/extension_list.cfg" "res://addons/terrain_3d/terrain.gdextension`nres://addons/effekseer/effekseer.gdextension" -Encoding ascii
Set-Content "$base/project.godot" '[application]
config/name="Stahlfront World Bake"
[display]
window/size/viewport_width=256
window/size/viewport_height=256
[physics]
3d/physics_engine="Jolt Physics"' -Encoding ascii

$started = [DateTime]::UtcNow
$cc = Start-Process -FilePath "$src/bake_noise.cmd" -WorkingDirectory $root -WindowStyle Hidden -PassThru -Wait
if ($cc.ExitCode -ne 0 -or (Get-Item "$lab/strata.f32").Length -ne 262144) {throw "Wicked noise"}
New-Item "$lab/material" -ItemType Directory -Force | Out-Null
Copy-Item "$src/schiefer.ptex" "$lab/schiefer.ptex"
Confirm-WorldRun ([Still]::Run("`"$gd`" --path `"$mmdev`" --audio-driver Dummy --single-threaded --log-file `"$lab/mm-src.log`" --export-material --size 512 -o `"$lab/material`" `"$lab/schiefer.ptex`"",$mmdev,100)) "$lab/material/schiefer_heightmap.png"
if ((Get-Item "$lab/material/schiefer_normal.png").LastWriteTimeUtc -lt $started -or
    (Select-String -Path "$lab/mm-src.log" -Pattern 'ERROR:|errors encountered')) {throw "Material Maker output"}
Confirm-WorldRun ([Still]::Run("`"$eff`" -cui -in `"$src/grit.efkproj`" -o `"$base/grit.efkefc`" -e `"$base/grit.efk`" -m 1",(Split-Path $eff),35)) "$base/grit.efkefc"
Copy-Item "$src/grit.gd","$src/bake.gd","$lab/strata.f32","$lab/material/schiefer_heightmap.png","$lab/material/schiefer_normal.png" $base
Confirm-WorldRun ([Still]::Run("`"$voxel`" --audio-driver Dummy --fixed-fps 60 --path `"$base`" --log-file `"$lab/grit.log`" -s res://grit.gd",$base,70)) "$base/grit.png"
Confirm-WorldRun ([Still]::Run("`"$voxel`" --audio-driver Dummy --fixed-fps 60 --path `"$base`" --log-file `"$lab/bake.log`" -s res://bake.gd",$base,70)) "$base/slab5.res"
Get-Content "$lab/grit.log","$lab/bake.log"
$assets = @("slab0","slab1","slab2","slab3","slab4","slab5","grit","schiefer_heightmap","schiefer_normal")
foreach ($asset in $assets) {
    if ((Get-Item "$base/$asset.res").LastWriteTimeUtc -lt $started) {throw $asset}
}
if ($Publish) {
    foreach ($asset in $assets) {
        Copy-Item -LiteralPath "$base/$asset.res" -Destination "$root/models/strata/"
    }
}
