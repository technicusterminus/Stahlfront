param([string]$Folder = 'export/Stahlfront')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path
$log = Join-Path $env:TEMP ("Stahlfront-" + [guid]::NewGuid() + ".log")
$originalPath = $env:PATH
$originalAppData = $env:APPDATA
try {
    $env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
    if (Get-Command python,python3,py,godot,godot4 -ErrorAction SilentlyContinue) {
        throw "Python oder Godot im Testpfad gefunden."
    }
    $job = Start-Process -FilePath "$root/Stahlfront.exe" -WorkingDirectory $root -WindowStyle Hidden -Wait -PassThru -ArgumentList (
        "--headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --quit-after 1500 --log-file `"$log`" " +
        "-- --demo --enemies=2 --seed=41 --aiseed=41 --verbose --speed=6 --quit=15")
    $report = Get-Content -LiteralPath $log -Raw
    if ($job.ExitCode -ne 0 -or !$report -or $report -match 'SCRIPT ERROR|ERROR:' -or
        $report -notmatch 'STATUS nach 15 s' -or $report -notmatch 'P2 shadow alive=true' -or
        ((Test-Path "$root/native/search.dll") -and $report -notmatch 'NATIVE Suche=true Bewegung=true')) {
        throw "Starttest fehlgeschlagen. Protokoll $log"
    }
    # Partie mit Spieler: der Bericht für den Spielertest muss im Benutzerordner entstehen (eigener Ordner, nicht der echte)
    $env:APPDATA = Join-Path $env:TEMP ("Stahlfront-Daten-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $job = Start-Process -FilePath "$root/Stahlfront.exe" -WorkingDirectory $root -WindowStyle Hidden -Wait -PassThru -ArgumentList (
        "--headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --quit-after 1500 -- --autostart --spielertest --seed=41 --quit=10")
    $match = Get-ChildItem "$env:APPDATA/Godot/app_userdata/Stahlfront/spielertest/*.json" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($job.ExitCode -ne 0 -or !$match) { throw "Partiebericht fehlt unter $env:APPDATA" }
    $data = Get-Content -LiteralPath $match.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($data.ausgang -ne 'abgebrochen' -or !$data.fassung) { throw "Partiebericht unvollstaendig: $($match.FullName)" }
    Write-Output "Starttest bestanden. Fassung $($data.fassung). Protokoll $log"
} finally {
    $env:PATH = $originalPath
    if ($env:APPDATA -ne $originalAppData) { Remove-Item -LiteralPath $env:APPDATA -Recurse -Force -ErrorAction SilentlyContinue }
    $env:APPDATA = $originalAppData
}
