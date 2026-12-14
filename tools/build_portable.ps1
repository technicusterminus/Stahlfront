param(
    [string]$Godot = 'Godot_v4.7.2-stable_win64_console.exe',
    [string]$Template = "$env:APPDATA\Godot\export_templates\4.7.2.stable\windows_release_x86_64.exe"
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$engine = (Get-Command $Godot).Source
if (!(Test-Path -LiteralPath $Template -PathType Leaf)) {
    throw "Windows-Exportvorlage fehlt. Godot 4.7.2 Exportvorlagen installieren oder -Template angeben."
}
$out = 'export/Stahlfront'
New-Item -ItemType Directory -Force -Path $out | Out-Null
New-Item -ItemType File -Force -Path 'export/.gdignore' | Out-Null
function Invoke-StahlfrontBuild([string]$options) {
    $job = Start-Process -FilePath $engine -ArgumentList "--headless --audio-driver Dummy --path . $options" -WindowStyle Hidden -Wait -PassThru
    if ($job.ExitCode -ne 0) { throw "Godot-Fehler $($job.ExitCode) bei $options" }
}
Invoke-StahlfrontBuild '--editor --import'
Invoke-StahlfrontBuild '--script res://tools/export_licenses.gd'
Invoke-StahlfrontBuild "--export-pack `"Windows Portable`" $out/Stahlfront.pck"
Copy-Item -LiteralPath $Template -Destination "$out/Stahlfront.exe"
if (Test-Path native/search.dll) {
    New-Item -ItemType Directory -Force -Path "$out/native" | Out-Null
    Copy-Item native/search.dll "$out/native/search.dll"
    (Get-Content native/search.gdextension -Raw).Replace('res://native/search.dll','search.dll') |
        Set-Content "$out/native/search.gdextension" -Encoding ASCII
} elseif (Test-Path "$out/native/search.dll") {
    throw "Alte DLL im Ausgabeordner. Bitte native/build.cmd ausführen oder in einen frischen Ordner exportieren."
}
# Anleitung und Fassung für den Spielertest (docs/spielertest.md); die Fassung steht in jedem Partiebericht
Copy-Item "$PSScriptRoot/spielertest/LIESMICH.txt" "$out/LIESMICH.txt"
$commit = (git rev-parse --short HEAD)
if ($LASTEXITCODE -eq 0) {
    if (git status --porcelain --untracked-files=no -- scripts scenes shaders project.godot) { $commit += '-veraendert' }
    Set-Content "$out/fassung.txt" $commit -Encoding ASCII
}
& "$PSScriptRoot/test_portable.ps1" -Folder $out
Compress-Archive -LiteralPath $out -DestinationPath export/Stahlfront-Windows-x64.zip -Force
Write-Output "Spielordner: $out"
