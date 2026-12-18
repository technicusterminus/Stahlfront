# Freie KI-Duelle, jede Paarung von beiden Startseiten.
param(
    [string]$Godot = "Godot_v4.7.2-stable_win64_console.exe",
    [int[]]$Seeds = @(1009, 2027),
    [switch]$HandMaps,
    [ValidateRange(1,12)][int]$Parallel = 3
)
$ErrorActionPreference = "Stop"
$engine = (Get-Command $Godot -CommandType Application).Source
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root (".godot/offensive-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff"))
New-Item -ItemType Directory -Path $folder | Out-Null
$runs = @()
$arenas = if ($HandMaps) { "hohlweg","zweifurten","kreuzpass" } else { "coast","land","bridge" }
foreach ($seed in ($Seeds | Select-Object -Unique)) {
    foreach ($arena in $arenas) {
        foreach ($pair in "shadow west","red shadow","west red") {
            $first,$second = $pair.Split(" ")
            foreach ($swap in 0,1) {
                while (@($runs | Where-Object { -not $_.Process.HasExited }).Count -ge $Parallel) {
                    Start-Sleep -Seconds 2
                }
                $path = Join-Path $folder "${arena}_${first}_${second}_${seed}_$swap"
                $options = "--headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --log-file `"$path.log`" --script res://tools/faction_match.gd -- --arena=$arena --faction=$first --opponent=$second --aiseed=$seed --speed=8 --duration=900 --verlauf --combat-report --economy-log"
                if ($swap) { $options += " --swap-starts" }
                $job = Start-Process -FilePath $engine -ArgumentList $options -WindowStyle Hidden -WorkingDirectory $root -RedirectStandardOutput "$path.out" -RedirectStandardError "$path.err" -PassThru
                if (-not $job.HasExited) { $job.PriorityClass = "Idle" }
                $runs += [pscustomobject]@{ Process=$job; Path=$path }
            }
        }
    }
}
$failed = @()
$rows = foreach ($run in $runs) {
    $run.Process.WaitForExit()
    $lines = @(Get-Content "$($run.Path).out" | Where-Object { $_ -match '^DUELL ' })
    if ($run.Process.ExitCode -ne 0 -or $lines.Count -ne 1 -or
        (Select-String -Path "$($run.Path).err","$($run.Path).log" -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)) {
        $failed += $run.Path
        continue
    }
    ($lines[0] -replace '^DUELL ','') | ConvertFrom-Json
}
$rows | Export-Csv -NoTypeInformation -Path (Join-Path $folder "duelle.csv")
$rows | Format-Table arena,first,second,seed,swapped,winner,seconds
Write-Output $folder
if ($failed.Count) { throw "Fehlende oder fehlerhafte Ergebnisse bei $($failed -join ', ')" }
