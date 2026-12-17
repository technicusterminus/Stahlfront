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
    west_react_step0='Westbund · Mimik'; red_react_step0='Rote Allianz · Mimik'; shadow_react_step0='Schattenfront · Mimik'
    west_stride_step0='Westbund · Haltung'; red_stride_step0='Rote Allianz · Haltung'; shadow_stride_step0='Schattenfront · Haltung'
    west_blink_step0='Westbund · Blickwechsel'; red_blink_step0='Rote Allianz · Blickwechsel'; shadow_blink_step0='Schattenfront · Blickwechsel'
    west_close='Westbund · Gesicht'; red_close='Rote Allianz · Gesicht'; shadow_close='Schattenfront · Gesicht'
    west_squat='Westbund · Haltung'; red_squat='Rote Allianz · Haltung'; shadow_squat='Schattenfront · Haltung'
    west_helmet='Westbund · Helm'; red_helmet='Rote Allianz · Helm'; shadow_helmet='Schattenfront · Kopftuch'
    west_hands='Westbund · Handschuhe'; red_hands='Rote Allianz · Handschuhe'; shadow_hands='Schattenfront · Handschuhe'
    west_walk_step0='Westbund · Schrittfolge'; red_walk_step0='Rote Allianz · Schrittfolge'; shadow_walk_step0='Schattenfront · Schrittfolge'
    west_low='Westbund · Ducken'; red_low='Rote Allianz · Ducken'; shadow_low='Schattenfront · Ducken'
    west_arty='Westbund · Fahrzeug'; west_dunebuggy='Westbund · Geländewagen'; west_jet='Westbund · Jet'
    red_dozer='Rote Allianz · Planierraupe'; red_heavy='Rote Allianz · Koloss'; red_heli='Rote Allianz · Hubschrauber'
    shadow_tech='Schattenfront · Pickup'; shadow_buggy='Schattenfront · Buggy'; shadow_glider='Schattenfront · Flugzeug'
    west_hq='Westbund · Hauptquartier'; red_hq='Rote Allianz · Hauptquartier'; shadow_hq='Schattenfront · Hauptquartier'
    west_harv='Westbund · Sammler'; red_harv='Rote Allianz · Sammler'; shadow_harv='Schattenfront · Sammler'
    west_tank='Westbund · Kettenfahrzeug'; red_tank='Rote Allianz · Kettenfahrzeug'; shadow_tank='Schattenfront · Kettenfahrzeug'
    west_inf='Westbund · Infanterie'; red_inf='Rote Allianz · Infanterie'; shadow_inf='Schattenfront · Infanterie'
    west_camp='Westbund · Vorplatz'; red_camp='Rote Allianz · Vorplatz'; shadow_camp='Schattenfront · Vorplatz'
    detail='Westbund · Nahansicht'; fjord='Wolfsfjord · Mittag'; dusk='Wolfsfjord · Abend'
    mira='Westbund · Mira Tanaka'; funke='Rote Allianz · Dmitri Karpow'; asha='Schattenfront · Asha Karim'
    eagle='Adler'; crow='Krähe'; gull='Möwe'; duck='Ente'
    west_lkw='Westbund · Kofferlaster'; red_lkw='Rote Allianz · Planenlaster'; shadow_lkw='Schattenfront · Pickup'
    west_face='Mira Tanaka · Gesicht'; red_face='Dmitri Karpow · Gesicht'; shadow_face='Asha Karim · Gesicht'
    west_profil='Mira Tanaka · Profil'; red_profil='Dmitri Karpow · Profil'; shadow_profil='Asha Karim · Profil'
    west_speech_step0='Mira Tanaka · Mimik'; red_speech_step0='Dmitri Karpow · Mimik'; shadow_speech_step0='Asha Karim · Mimik'
    west_stand='Westbund · Stand'; red_stand='Rote Allianz · Stand'; shadow_stand='Schattenfront · Stand'
    west_step0='Westbund · Gehen'; red_step0='Rote Allianz · Gehen'; shadow_step0='Schattenfront · Gehen'
    p_mira_step0='Funk · Mira · Alarm'; p_funke_step0='Funk · Dmitri · Freude'; p_asha_step0='Funk · Asha · Frage'
    west='Infanterie · Westbund'; red='Infanterie · Rote Allianz'; shadow='Infanterie · Schattenfront'
    wald18='Wald · Nahansicht'; wald54='Wald · Übersicht'; boden='Wiese'
    aufmarsch='Aufmarsch'; schlacht='Gefecht'; front='Front'; abend='Abendlicht'; nah='Nahansicht'
}
foreach ($side in 'west','red','shadow') {
    $party = @{west='Westbund';red='Rote Allianz';shadow='Schattenfront'}[$side]
    $labels[$side+'_impact2'] = "$party · Treffer"
    $labels[$side+'_impact6'] = "$party · Staub"
    $labels[$side+'_impact12'] = "$party · Ausweichen"
    $labels[$side+'_dash_step0'] = "$party · Deckungssuche"
    foreach ($role in 'inf','at') {
        $unit = if ($role -eq 'inf') {'Schütze'} else {'Panzerjäger'}
        $id = "$($side)_$($role)"
        $labels[$id+'_carry'] = "$party · $unit · Tragehaltung"
        $labels[$id+'_cover'] = "$party · $unit · Deckung"
        $labels[$id+'_return'] = "$party · $unit · Feuer aus Deckung"
        $labels[$id+'_fire_step0'] = "$party · $unit · Rückstoß"
    }
}
$pairs = foreach ($scene in $Scenes) {
    $size = $null
    $images = foreach ($prefix in $Before,$After) {
        $file = Join-Path $root ".godot/$prefix$scene.png"
        if ($prefix -eq $Before -and $scene -match '^([a-z]+_(?:inf|at))_return$' -and !(Test-Path -LiteralPath $file)) {
            $file = Join-Path $root ".godot/$prefix$($Matches[1])_cover.png"
        }
        if ($prefix -eq $Before -and $scene -match '^([a-z]+)_blink_step\d+$' -and !(Test-Path -LiteralPath $file)) {
            $file = Join-Path $root ".godot/$prefix$($Matches[1])_close.png"
        }
        # Ältere Helden besitzen keine Gesichtsmuskulatur. Dieselbe neutrale
        # Aufnahme dient dann für sämtliche Phasen als Vergleich.
        if ($prefix -eq $Before -and $scene -match '^([a-z]+)_speech_step\d+$' -and !(Test-Path -LiteralPath $file)) {
            $file = Join-Path $root ".godot/$prefix$($Matches[1])_face.png"
        }
        $bytes = [IO.File]::ReadAllBytes($file)
        $dimensions = [BitConverter]::ToString($bytes,16,8)
        if ($size -and $size -ne $dimensions) { throw "Abweichende Auflösung bei $scene" }
        $size = $dimensions
        'data:image/png;base64,' + [Convert]::ToBase64String($bytes)
    }
    $title = if ($labels.ContainsKey($scene)) { $labels[$scene] } else { $scene }
    @{ title=$title; images=$images; group=($scene -replace '_step\d+$','_step') }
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
<footer id="motion" style="display:none"><button id="play">Pause</button><input id="phase" type="range" min="0" value="0" aria-label="Einzelbild"></footer>
<p id="note">Ziehe die Trennlinie oder wähle eine ganze Ansicht.</p>
<script>
const pairs = PAIRS;
const get = id => document.getElementById(id);
const stage=get('stage'), menu=get('scene'), slider=get('slider');
const groups=new Map(), phase=get('phase'), play=get('play');
for(const p of pairs){
  if(!groups.has(p.group)){
    groups.set(p.group,[]);
    menu.add(new Option(p.title,p.group));
  }
  groups.get(p.group).push(p);
}
let frames, timer;
function render(){
  const pair=frames[Number(phase.value)];
  get('old').src=pair.images[0];
  get('new').src=pair.images[1];
  if(pair.group.endsWith('_react_step')){
    const states=['Ruhe','Anstrengung','Anstrengung','Konzentration','Konzentration','Treffer','Erholung','Erholung'];
    get('note').textContent=states[Number(phase.value)]+' · '+(Number(phase.value)+1)+' / 8 · Verlangsamte Einzelphasen';
  }
}
function animate(on){
  clearInterval(timer);
  timer=null;
  play.textContent=on?'Pause':'Abspielen';
  if(on) timer=setInterval(()=>{
    phase.value=(Number(phase.value)+1)%frames.length;
    render();
  },1000/(frames[0].group.endsWith('_dash_step')?30/7:frames[0].group.endsWith('_react_step')?2:/_(walk|stride)_step$/.test(frames[0].group)?frames.length:12));
}
function show(){
  frames=groups.get(menu.value);
  phase.max=frames.length-1;
  phase.value=0;
  get('motion').style.display=frames.length>1?'flex':'none';
  stage.style.maxWidth=menu.value.startsWith('p_')?'500px':'';
  get('note').textContent=menu.value.startsWith('p_')?'Stumme Mimikprobe mit vorgegebenem Sprachpegel. Im Spiel folgt der Mund der Aufnahme.':'Ziehe die Trennlinie oder wähle eine ganze Ansicht.';
  if(menu.value.endsWith('_speech_step')) get('note').textContent='Stumme 3D-Probe mit festen Mundformen und Lidschluss. Im Spiel steuert die Stimme die Lippen.';
  if(menu.value.endsWith('_blink_step')) get('note').textContent='Acht ausgewählte Phasen mit Blickwechsel und Blinzeln. Vorher bleibt die alte Nahaufnahme stehen.';
  if(menu.value.endsWith('_fire_step')) get('note').textContent='Acht Einzelbilder aus einer halben Sekunde. Mit Pause lässt sich jede Phase einzeln prüfen.';
  if(menu.value.endsWith('_return')) get('note').textContent='Vorher blieb der Soldat beim Feuern in der normalen Hocke. Nachher siehst du den Rückstoß aus der Deckung.';
  render();
  animate(frames.length>1);
}
play.onclick=()=>animate(timer===null);
phase.oninput=()=>{animate(false);render()};
function split(value){
  slider.value=value;
  stage.style.setProperty('--split',slider.value+'%');
}
function drag(e){
  const r=stage.getBoundingClientRect();
  split((e.clientX-r.left)*100/r.width);
}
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
