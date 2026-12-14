param([string]$Folder = 'export/Stahlfront')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path
$log = Join-Path $env:TEMP ("Stahlfront-" + [guid]::NewGuid() + ".log")
$originalPath = $env:PATH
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
    Write-Output "Starttest bestanden. Protokoll $log"
} finally {
    $env:PATH = $originalPath
}
