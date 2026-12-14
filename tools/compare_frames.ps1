# Erzeugt aus zwei Godot-Bildläufen eine offline nutzbare HTML-Datei.
# ./tools/compare_frames.ps1 -Before nature_before_ -After nature_after_ -Scenes west,red,shadow
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Before,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$After,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string[]]$Scenes,
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name = 'Bildvergleich'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$labels = @{
    west='Infanterie · Westbund'; red='Infanterie · Rote Allianz'; shadow='Infanterie · Schattenfront'
    wald18='Wald · Nahansicht'; wald54='Wald · Übersicht'; boden='Wiese'
    aufmarsch='Aufmarsch'; schlacht='Gefecht'; front='Front'; abend='Abendlicht'; nah='Nahansicht'
}
$pairs = foreach ($scene in $Scenes) {
    $size = $null
    $images = foreach ($prefix in $Before,$After) {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $root ".godot/$prefix$scene.png"))
        $dimensions = [BitConverter]::ToString($bytes,16,8)
        if ($size -and $size -ne $dimensions) { throw "Abweichende Auflösung bei $scene" }
        $size = $dimensions
        'data:image/png;base64,' + [Convert]::ToBase64String($bytes)
    }
    $title = if ($labels.ContainsKey($scene)) { $labels[$scene] } else { $scene }
    @{ title=$title; images=$images }
}
$page = @'
<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Stahlfront · Bildvergleich</title>
<style>
*{box-sizing:border-box}body{background:#11181e;color:#f8f3e8;max-width:1160px;padding:0 2%;margin:4vh auto;font:16px system-ui}
header,footer{display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap}
h1{font-size:clamp(20px,3vw,30px)}small{color:#efb765;letter-spacing:.2em}
select,button{font:inherit;color:inherit;background:#222f39;border:1px solid #586368;border-radius:6px;padding:9px;cursor:pointer}
main{position:relative;overflow:hidden;margin:16px 0;border-radius:8px;--split:50%;cursor:ew-resize;touch-action:pan-y}
img{display:block;width:100%;pointer-events:none}#old,i{position:absolute;top:0}#old{clip-path:inset(0 calc(100% - var(--split)) 0 0)}
i{left:var(--split);height:100%;width:2px;background:white;box-shadow:0 0 5px #000}
input{flex:1;min-width:100px;accent-color:#efb765;cursor:ew-resize}p{color:#b6c6cb;font-size:14px}
</style>
<small>STAHLFRONT</small><header><h1>Vorher und nachher</h1><select id="scene" aria-label="Motiv"></select></header>
<main id="stage"><img id="new" alt="Nachher"><img id="old" alt="Vorher"><i></i></main>
<footer><button id="left">Vorher</button><input id="slider" type="range" value="50" aria-label="Anteil des alten Bildes"><button id="right">Nachher</button></footer>
<p>Ziehe die Trennlinie oder wähle eine ganze Ansicht. Wind, Körperhaltung und Effekte können sich zwischen Aufnahmen unterscheiden.</p>
<script>
const pairs = PAIRS;
const get = id => document.getElementById(id);
const stage=get('stage'), menu=get('scene'), slider=get('slider');
function show(){
  const pair=pairs[menu.selectedIndex];
  get('old').src=pair.images[0];
  get('new').src=pair.images[1];
}
function split(value){
  slider.value=value;
  stage.style.setProperty('--split',slider.value+'%');
}
function drag(e){
  const r=stage.getBoundingClientRect();
  split((e.clientX-r.left)*100/r.width);
}
pairs.forEach(p=>menu.add(new Option(p.title)));
menu.onchange=show;
slider.oninput=()=>split(slider.value);
get('left').onclick=()=>split(100);
get('right').onclick=()=>split(0);
stage.onpointerdown=e=>{stage.setPointerCapture(e.pointerId);drag(e)};
stage.onpointermove=e=>{if(stage.hasPointerCapture(e.pointerId))drag(e)};
show();
</script></html>
'@
$folder = Join-Path $root 'export'
[IO.Directory]::CreateDirectory($folder) | Out-Null
$path = Join-Path $folder "$Name.html"
[IO.File]::WriteAllText($path,$page.Replace('PAIRS',(ConvertTo-Json -InputObject @($pairs) -Depth 4 -Compress)))
Get-Item -LiteralPath $path
