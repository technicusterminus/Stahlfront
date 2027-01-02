# Stahlfront

Im freien Gefecht stehen **55 Karten mit zehn Geländeformen** zur Auswahl. Unter „Karte und Tageszeit“ blättert „Neue Karten“ durch die Vorlagen 44 bis 55. Über „Kartentyp“ kannst du jede Form für eine eigene Karte verwenden. Dazu kommen sechs **von Hand entworfene Karten** (Nr. 56 bis 61, „Handkarten ›“; Anleitung zum Testen: [docs/spieltest.md](docs/spieltest.md)): **Hohlweg** (1 gegen 1, Felsgrat mit Hohlweg und zwei Pässen), **Zwei Furten** (1 gegen 1, ein Fluss mit zwei Übergängen), **Kreuzpass** (bis 4 Parteien, Felsring mit vier Toren) und **Binnensee** (1 gegen 1, großer See mit Buchten bis ans Lager, die KI baut Schiffe), **Dünenkessel** (bis 4 Parteien, offener Kessel mit Dünenhügeln) und **Meerenge** (1 gegen 1, zwei Meeresarme und eine Landbrücke). Sie sind punktsymmetrisch gebaut, beide Seiten haben dasselbe Gelände. Die Formen stehen in `scripts/handmaps.gd`.

| Kartentyp | Vorlagen |
|---|---|
| Ringinsel | Atoll der Gezeiten, Eisring |
| Zwillingsfluss | Zweistromland, Grenzkanäle |
| Fjordland | Wolfsfjord, Kap der Stürme |
| Windrad | Vier Winde, Rosendorn |
| Flussdelta | Smaragddelta, Schilfstrom |
| Tafelberge | Rote Mesas, Himmelstreppe |

**Echtzeitstrategie in Godot 4.7** – drei grundverschiedene Fraktionen, Basisbau mit Nachschub-Wirtschaft, Generalsfähigkeiten, Superwaffen, Nebel des Krieges, Luftwaffe und ein Computergegner. Alle Grafik, Effekte und der Großteil der Modelle entstehen im Code oder in Blender-Skripten; es werden keine fremden Assets verwendet.

> Stand: spielbarer Prototyp (Skirmish gegen KI oder Zuschauermodus). Vier Tutorials und drei Kampagnen (21 Kapitel), Ton (Stimmen und Geräusche), Mehrspieler im lokalen Netz (zwei bis acht Plätze) mit Wiederholungen. Siehe [Stand und bekannte Lücken](#stand-und-bekannte-lücken).

## Windows-Version ohne Installation

Die ZIP-Datei `Stahlfront-Windows-x64.zip` vollständig entpacken und im Ordner `Stahlfront` die Datei `Stahlfront.exe` starten. Die gleichnamige PCK-Datei und der optionale Ordner `native` bleiben daneben. Zum Spielen sind weder Python noch Godot, Blender oder die Visual Studio Build Tools erforderlich. Getestet unter Windows 11 x64. Für die Grafik wird eine Vulkan-fähige Grafikkarte benötigt.

Der GitHub-Quellcode enthält keine fertige EXE. Auch beim Start aus dem Quellcode mit Godot ist Python nicht erforderlich. Die Python-Skripte unter `tools` dienen der Entwicklung und der Erzeugung von Spielinhalten.

### Windows-Paket selbst erstellen

Godot 4.7.2 mit den passenden Exportvorlagen installieren. Optional zuerst `native\build.cmd` für die C++-Beschleunigung ausführen. Dann im Projektordner mit PowerShell:

```powershell
.\tools\build_portable.ps1
```

Das Skript erstellt die Spieldaten und Lizenzhinweise, kopiert die Windows-Laufzeit sowie die vorhandene C++-Erweiterung und testet ein kurzes Dreiergefecht ohne Python oder Godot im Suchpfad. Die fertige ZIP liegt unter `export\Stahlfront-Windows-x64.zip`. Mit `-Godot` und `-Template` können die Pfade zur Godot-Konsolen-EXE und zu `windows_release_x86_64.exe` direkt angegeben werden. Für einen erneuten Starttest dient `.\tools\test_portable.ps1 -Folder .\export\Stahlfront`.

## Visuelle Testfassung

Öffne `project.godot` mit Godot 4.7, lass die Modelle importieren und starte mit F5. Unter Windows startet `Start-Stahlfront.cmd` das Spiel mit einem installierten Godot-4.7-Build. Beim ersten Durchlauf importiert Godot Land-, Luft- und Seemodelle sowie Gebäude und Texturen. Das kann einige Minuten dauern.

- Der Westbund-Falke hat ein eigenes Modell mit geformter Wanne, niedrigerem Turm und einzeln bewegten Kettengliedern. Der Lack zeigt in der Nahsicht Abrieb und vertikale Laufspuren. Am Laufwerk setzt sich mehr Staub ab als am Turm. Räder und Ketten verwenden in Godot instanzierte Meshes. Andere Bodenfahrzeuge neigen ihre Aufbauten beim Beschleunigen und Bremsen.
- Die neun Modellvarianten für Infanterie, Panzerabwehrtrupps und Arbeiter tragen verstärkte Handschuhe und Knieschoner. Der Westbund setzt auf segmentierte Schutzplatten, die Rotfront auf gepolsterte Gewebewesten und die Schattenfraktion auf gewickelten Staubschutz. Die GLB-Dateien enthalten die Animationen für Stehen, Gehen, Schießen und Fallen.
- Bei Fahrzeugen, Luftfahrzeugen und Schiffen bleiben gebackene Texturen auf dem Originallack erhalten. Lackierte Oberflächen sind zurückhaltender eingefärbt, Kurvenbewegungen flüssiger und Heckwellen vom Tempo abhängig.
- Beschädigte Gebäude verrußen stufenweise (ab 70, 50 und 25 % Leben). Brocken platzen bei schweren Treffern ab, Brände wachsen mit der Stufe, unter 25 % fallen Lichter aus und der Bau sackt schief ab. Unter 50 % Leben arbeiten Produktion und Forschung mit drei Viertel Tempo, unter 25 % mit halbem. Reparatur macht alles rückgängig.
- Beim Einsturz bricht die getroffene Fassade zuerst weg. Die Dachhälften knicken ein, Platten und Träger prallen am Boden ab. Die Ruinen bleiben bis zum Wiederaufbau oder rund 80 Sekunden liegen. [Drei animierte Vergleiche und sechs Ruinen im Bild](docs/gebaeudezerstoerung.md) zeigen die Unterschiede zwischen den Parteien.
- Gebäude erhalten differenzierte Oberflächen und Zugangsbereiche. In Fabriken und Werften schließt der Greifer an der Kiste, hebt sie, setzt sie an der zweiten Station ab und fährt leer zurück. Rollen, Winde und einzelne Kettenglieder bewegen sich mit. An Nachschubzentren fährt ein Lastschlitten, und am Flugfeld arbeiten Windsack und Lauflichter. Lüfter laufen bei Strommangel aus. Betriebsanzeigen und Fabrikschranken reagieren auf Produktion und Auslieferung.

### Rohstoffvorkommen

Die fünf Vorkommen (Nachschubdepot, Holzlager, Erzfels, Ölquelle, Goldader) sind neu gestaltet: Gesteinsformen aus verformten Kugeln mit Facetten, Stammstapel mit Rinden- und Schnitttextur, Erzfels mit Rostadern und Lore auf Schienen, Pumpe mit Pendelbalken, Fässern und Rohrleitung, Goldader aus hellem Quarzgestein mit leuchtenden Adern und Nuggetkiste, Holzkisten mit Spanngurten und Plane. Entwurfsblatt und Farbtexturen wurden mit einem Bildmodell erzeugt: `tools/art/resource_art.py` (Prompts in `tools/art/resource_prompts.json`) legt die Quellbilder unter `models/source/resources/` ab, samt Kosten in `provenance.json`; `tools/art/resource_textures.py` macht daraus kachelbare Spieltexturen unter `models/resources/`. Das Material `shaders/resource.gdshader` projiziert sie dreiseitig und beachtet den Nebel des Krieges. Test: `--depotshow` (alle fünf nebeneinander), `--depotreal=gold|wood|iron|oil|supply` (nächstes echtes Vorkommen), `--depotfocus=0..4`.

### Oberflächen-Entwürfe

Die Entwurfsblätter legen Materialwahl und Formensprache für Gebäude, Fahrzeuge und Fußtruppen fest. Vier Materialvorlagen liefern Metall, Beton, Gewebe und Holz. Das Blender-Skript `tools/blender/make_surface_detail.py` gleicht Beleuchtungsverläufe aus und erzeugt kachelbare Detail-, Rauheits- und Reliefkarten. Godot mischt sie über die vorhandenen Materialien. Stahlfront verwendet beim Spielen lokale Texturen und läuft offline.

Die Entwurfsdaten (Prompts, Modell, die vier Materialvorlagen) liegen unter `tools/` und `models/source/`. Die Laufzeitkarten lassen sich mit `make_surface_detail.py` erneut erzeugen (Aufruf im Kopfkommentar des Skripts). Für einen direkten Vergleich lässt sich der Durchgang mit `--plain-surfaces` ausblenden.

---

## Inhalt

1. [Schnellstart](#schnellstart)
2. [Spielprinzip](#spielprinzip)
3. [Die Fraktionen](#die-fraktionen)
4. [Einheiten und Gebäude](#einheiten-und-gebäude)
5. [Steuerung](#steuerung)
   - [Mehrspieler](#mehrspieler)
6. [Story](#story)
7. [Grafik und Technik](#grafik-und-technik)
8. [Eigene Modelle und Blender-Werkzeuge](#eigene-modelle-und-blender-werkzeuge)
9. [Projektstruktur](#projektstruktur)
10. [Testschalter und Balance-Messung](#testschalter-und-balance-messung)
11. [Stand und bekannte Lücken](#stand-und-bekannte-lücken)

---

## Schnellstart

**Voraussetzungen**

- [Godot 4.7](https://godotengine.org/) (Standard-Edition, Forward+ / Vulkan). Windows: `winget install GodotEngine.GodotEngine`
- Eine Grafikkarte mit Vulkan-Unterstützung. Getestet nur unter Windows 11.
- Optional: [Blender 5.1](https://www.blender.org/), nur wenn die Modelle neu erzeugt werden sollen.

**Starten**

```
godot --path .
```

oder das Projekt im Godot-Editor öffnen und F5 drücken. Das Startmenü bietet:

- **Fraktion** wählen (Westbund, Rote Allianz, Schattenfront)
- **Gegner:** 1 bis 3 KI-Gegner (jeder gegen jeden)
- **Gegnerische Fraktion:** Im Duell frei wählbar, auch dieselbe Fraktion auf beiden Seiten
- **Schwierigkeit:** Leicht, Mittel, Schwer
- **KI gegen KI zuschauen:** Zuschauermodus ohne eigene Einheiten

---

## Spielprinzip

**Angriffsmarsch (A)** – Der Westbund bündelt Feuer, die Rote Allianz rückt in geschlossenen Gruppen beim Nachladen vor und die Schattenfront überfällt mit schnellen Fahrzeugen den Nachschub. [Manöver und Befehle für alle drei Parteien](docs/angriffsmarsch.md)

**Wachposten (V)** – Bewaffnete Einheiten wählen, V drücken und den Posten anklicken. Wachen suchen bei Beschuss ohne aktuelles Ziel und nach Zielverlust sofort beim nächsten Wachschritt nach einem Gegner. Sie kehren nach der Verfolgung zurück. Wer am Posten stehen bleibt, nutzt die [Stärken der eigenen Partei](docs/wachposten.md).

Im freien Gefecht haben die drei Fraktionen unterschiedliche Eröffnungen. Der Westbund kann sofort eine Spähdrohne in der Kommandozentrale ausbilden und nach Nachschubzentrum und Reaktor direkt in die Waffenfabrik investieren. Die Sandviper trägt dabei einen Schild von 150 Punkten für frühe Gefechte gegen Infanterie. Die Rote Allianz kann mit einer Kaserne vor dem Kraftwerk beginnen und früh drei Trupps für den Hordenbonus zusammenziehen. Die Schattenfront kann nach dem Umschlagplatz eine Schrottwerkstatt für Kradräuber errichten. Für deren übrige Fahrzeuge braucht sie zusätzlich ein Ausbildungslager.

- **Westbund-Schildnetz:** Eine eigene Spähdrohne unterstützt abgeschirmte Bodenfahrzeuge in 24 m Umkreis. Ihre Schilde beginnen nach 2,5 statt 4 Sekunden ohne Treffer zu laden und laden mit 20 statt 12 Prozent der Kapazität pro Sekunde. Mehrere Drohnen addieren den Bonus nicht. Der sichtbare Ring an ausgewählten Drohnen zeigt die Reichweite.
- **Nachschubplan:** Oben in der Rohstoffleiste stehen Ausgewogen, Stahlproduktion und Forschung zur Wahl. Der Plan verteilt freie und sammelnde Fahrzeuge einmalig auf verfügbare Vorkommen. Bereits geladene Fracht wird zuerst abgeliefert.
- **Gefechtsverlauf:** Nach einem Gefecht zeigt ein Zeitregler Truppen, Sammler, Produktionsgebäude, Einnahmen und Verluste in 20-Sekunden-Schritten. Verluste wichtiger Gebäude und Sammler erscheinen mit Zeitstempel. Der Bericht lässt sich als JSON exportieren.
- **Feldbauten im freien Gefecht:** Das stromversorgte Schildrelais des Westbunds unterstützt Bodenfahrzeuge in 24 m Umkreis. Das Feldlazarett der Roten Allianz versorgt Infanterie in 20 m Umkreis nach vier Sekunden ohne Treffer. Das Schrottdepot der Schattenfront gewinnt in 26 m Umkreis Stahl aus ausgeschalteten gegnerischen Bodenfahrzeugen ab 350 Credits Baukosten.
- **Neutrale Anlagen:** Im freien Gefecht und im Mehrspieler nimmst du mit Infanterie Anlagen ein (8 s im Umkreis von 7 m, kein Gegner daneben). Jede Partei hat eine Ölpumpe auf halbem Weg zur Kartenmitte (100 Credits alle 10 s). In der Mitte liegen Feldlazarett (heilt Infanterie auf der ganzen Karte), Reparaturhof (repariert Fahrzeuge im Umkreis von 14 m) und Funkturm (Sicht 45 m). Die KI nimmt sie ebenfalls ein. Die Übersichtskarte zeigt sie als Quadrate in der Farbe des Besitzers (`scripts/outposts.gd`). In 108 KI-Duellen ([Messung](docs/anlagen-balance.md)) gewann die Rote Allianz mit Anlagen etwas häufiger, die Spieldauer blieb fast gleich.
- **KI-Nachschubschutz:** Nach Beschuss auf Sammler oder Nachschubzentren schickt die KI bis zu drei verfügbare Kampfeinheiten aus der Nähe. Bauplätze für Feldbauten sucht sie in der Nähe ihres Nachschubs, sobald passende Truppen und Mittel vorhanden sind.

Gegen einen menschlichen Spieler setzt die KI auf Leicht und Mittel offensive Generalsfähigkeiten (Sperrfeuer, Luftschlag, Gift, Fallschirmjäger) erst 180 Sekunden nach Gefechtsbeginn ein, damit der erste Wirtschaftsaufbau nicht sofort beschossen wird; auf Schwer gilt keine Sperre. Im freien Gefecht gilt sie auch zwischen KI-Gegnern. Beim ersten Bauschritt markiert das Spiel Baudrohne und Nachschubdepot über der Szene.

Du startest mit einem Hauptquartier, 5.000 Credits und einem Bautrupp. Die Schattenfront beginnt mit zwei Arbeitern. Die Kommandoleiste zeigt während des Einstiegs den nächsten Bauschritt für deine Fraktion. Der Hinweis bleibt auch bei ausgewählten Einheiten sichtbar und endet mit der ersten fertigen Fahrzeugfabrik.

1. **Nachschub:** Baue ein Nachschubzentrum nahe einem Depot. Es liefert einen Sammler-Lkw mit, der automatisch Credits aus dem Depot holt. Ohne Nachschubzentrum gibt es kein Einkommen.
2. **Strom** (Westbund und Rote Allianz): Kraftwerke versorgen Produktionsgebäude. Bei Strommangel halbiert sich die Produktion, Abwehr und Superwaffe fallen aus. Die Schattenfront braucht keinen Strom.
3. **Produktion:** Kaserne für Infanterie, Fabrik für Fahrzeuge, Flugfeld für Luftwaffe. Spätere Einheiten setzen das Forschungsgebäude voraus.
4. **Generalsrang:** Abschüsse bringen Erfahrung. Jeder Rang gibt einen **Generalspunkt**, mit dem du eine von drei Fähigkeiten freischaltest (Taste **G**).
5. **Superwaffe:** Forschung, dann das Superwaffen-Gebäude (5.000 Credits). Nach der Aufladezeit wählst du ein Ziel.
6. **Sieg:** Zerstöre alle Gebäude und Einheiten der Gegner.

**Häuser besetzen:** Infanterie auswählen und mit Rechtsklick ein Haus anklicken. Bis zu sechs Schützen gehen hinein. Sie nehmen nur ein Viertel des Schadens normaler Waffen und schießen 5 m weiter. Feuer und Gift wirken im Haus stärker (×1,4), Artillerie und Bomben zu 60 %. Ein Marschbefehl holt die Truppe heraus. Auf den meisten Gefechtskarten stehen zwölf Häuser, fair um die Mitte verteilt; kleine oder enge Karten können leer bleiben. In den Missionen sind die Stadthäuser besetzbar.

**Gebäude einnehmen:** Nach der Forschung in der Kaserne (Enterkommando, Politoffiziere oder Unterwanderung) übernimmt Infanterie gegnerische Gebäude: Trupp auswählen, `C` und das Gebäude anklicken, oder direkt Strg+Rechtsklick. Ein Mann braucht 20 s, zwei 13 s, drei 10 s. Der Balken mit der Fahne zeigt den Fortschritt, der Besitzer bekommt eine Warnung. Wer weggeht oder fällt, verliert den Fortschritt wieder. Schäden bleiben, laufende Ausbildung und Forschung des Vorbesitzers sind verloren, Superwaffen laden neu. Das Gebäude bleibt, was es war: Ein rotes Panzerwerk baut dem Westbund rote Panzer, sofern die nötigen Gebäudearten stehen, und trägt die Fahne des neuen Besitzers. Die KI nimmt im freien Gefecht unverteidigte Gebäude ein. Im Feldzug ist das Einnehmen aus. Test: `tools/capture_smoke.gd`, einmal je Fraktion.

**Häuser zerstören:** Jedes besetzbare Haus hält etwa 2.000 Punkte aus. Granaten, Raketen, Bomben, Feuer und Sprengladungen beschädigen es, Gewehre kaum. Gezielt beschießt du es mit Strg+Rechtsklick; sitzt sichtbar der Gegner darin, genügt ein Rechtsklick. Zwei Kampfpanzer brauchen rund 40 Sekunden. Ruß, zerschossene Fenster und Brände zeigen den Zustand, die Fahne über einem besetzten Haus nennt ihn in Prozent. Bei null stürzt es ein: Die Besatzung rettet sich mit höchstens 40 % ihrer Lebenspunkte ins Freie, der Schutt bleibt liegen, der Weg darüber ist frei. Wer eigene oder verbündete Truppen im Haus hat, beschädigt es nicht. Hochhäuser, Hallen und Ruinen der Missionskarten bleiben stehen. Code: `scripts/strongholds.gd`, Bild: `scripts/house_ruin.gd`, Test: `tools/house_smoke.gd`.

**Truppentransporter:** Jede Fraktion baut einen Radpanzer (Fabrik), einen Transporthubschrauber (Flugfeld) und ein Landungsboot (Werft). Infanterie auswählen und mit Rechtsklick den Transporter anklicken, oder umgekehrt: Die Truppe läuft hin, Heli und Boot kommen ihr entgegen. `U` setzt alle an Ort und Stelle ab, `L` und ein Klick ins Gelände fährt erst dorthin. Die gelben Felder unter dem Lebensbalken zeigen die belegten Plätze. Wer an Bord ist, kann nicht getroffen werden und schießt nicht. Wird ein Radpanzer zerstört, springt die Truppe mit höchstens halben Lebenspunkten ab; mit Heli oder Boot geht sie verloren. Im freien Gefecht nutzt auch die KI Transporter und setzt Trupps neben schwach verteidigten Gebäuden ab. Test: `tools/transport_smoke.gd`. Modelle: `tools/blender/make_transports.py`.

**Generalsfähigkeiten:** Taste `G` öffnet das Fenster. Zu Beginn gibt es einen Punkt und je Beförderung einen weiteren, höchstens fünf (dazu selten einer aus einem Ereignis auf der Karte). Zur Wahl stehen acht Fähigkeiten je Fraktion, gestaffelt nach Generalsrang. Manche wirken dauerhaft, manche verbessern eine andere, die man zuerst braucht. Beim Zielen zeigt ein Kreis das Wirkungsgebiet. Die KI wählt im freien Gefecht unterschiedlich, in der Kampagne bleibt sie bei den drei Grundfähigkeiten. Test: `tools/general_smoke.gd`, einmal je Fraktion.

| Fraktion | Rang | Fähigkeit | Wirkung |
|---|---|---|---|
| Westbund | 1 | Aufklärungsdrohne | Deckt ein großes Gebiet 40 Sekunden lang auf. |
| Westbund | 1 | Präzisionsluftschlag | Drei Bomber treffen das Zielgebiet. |
| Westbund | 1 | Fallschirmjäger | Sechs Soldaten landen am Zielort. |
| Westbund | 2 | Offiziersschule | Neue Infanterie und leichte Fahrzeuge bis 700 Credits kommen als Veteranen, auch die Fallschirmjäger. |
| Westbund | 2 | Reparaturschwarm | Nanodrohnen heilen eigene und verbündete Einheiten im Gebiet um 50 % und laden ihre Schilde. Gebäude gewinnen 20 %. |
| Westbund | 3 | Zweite Staffel | Der Präzisionsluftschlag fliegt mit fünf statt drei Bombern und lädt 30 s schneller. |
| Westbund | 3 | Impulsschlag | Legt feindliche Fahrzeuge, Schiffe und Gebäude im Gebiet 12 s lang lahm und löscht ihre Schilde. Kein Schaden, Infanterie kämpft weiter. |
| Westbund | 4 | Schwere Bombe | Ein Transporter wirft eine einzige Bombe ab, die alles im großen Umkreis trifft. |
| Rote Allianz | 1 | Artilleriesperrfeuer | 20 Granaten schlagen im Zielgebiet ein. |
| Rote Allianz | 1 | Staatsreserve | Sofort 1500 Credits aus der Staatskasse. |
| Rote Allianz | 1 | Volksmiliz | Acht Grenadiere erscheinen am Zielort. |
| Rote Allianz | 2 | Kaderschmiede | Neue Infanterie kommt als Veteran aus der Kaserne, auch die Volksmiliz. |
| Rote Allianz | 2 | Sturmbefehl | Eigene und verbündete Einheiten im Gebiet machen 20 s lang 30 % mehr Schaden. |
| Rote Allianz | 3 | Trommelfeuer | Das Artilleriesperrfeuer schießt 34 statt 20 Granaten auf ein etwas größeres Gebiet. |
| Rote Allianz | 3 | Kriegswirtschaft | Alle Gebäude bilden 20 % schneller aus und forschen 20 % schneller. |
| Rote Allianz | 4 | Feuersturm | Drei Bomber legen einen Brandteppich, der 9 s lang brennt. Verheerend für Infanterie, Häuser und Gebäude. |
| Schattenfront | 1 | Giftnebel | Eine Giftwolke vergiftet das Gebiet 15 Sekunden lang. |
| Schattenfront | 1 | Feldreparatur | Alle eigenen Einheiten werden voll repariert. |
| Schattenfront | 1 | Hinterhalt | Acht Rebellen tauchen am Zielort auf. |
| Schattenfront | 2 | Kopfgeldliste | Das Kopfgeld steigt von 20 % auf 35 % des Werts jedes Abschusses. |
| Schattenfront | 2 | Sabotage | Feindliche Gebäude im Gebiet stehen 20 s still: keine Ausbildung, keine Abwehr. Dazu fließen bis zu 800 Credits des Gegners in deine Kasse. |
| Schattenfront | 3 | Giftregen | Der Giftnebel ist größer, wirkt stärker und hält 20 statt 15 Sekunden. |
| Schattenfront | 3 | Schrauberbande | Neue Landfahrzeuge und Schiffe kommen als Veteranen aus Werkstatt und Hafen. |
| Schattenfront | 4 | Raketenregen | 24 Raketen gehen nacheinander auf das Zielgebiet nieder. |

**Upgrades:** Neun je Fraktion. Kaserne, Fabrik, Flugfeld und Forschungsgebäude erforschen dauerhafte Verbesserungen für alle eigenen Einheiten, auch die vorhandenen. Je Gebäude läuft eine Forschung, die Produktion geht weiter. Rechtsklick bricht ab und erstattet alles. Man sieht sie den Einheiten an: Panzerplatten, Westen, farbige Ringe an der Mündung, Munitionspacks, Schildkugeln und Auspuffrohre. *(T)* = braucht das Forschungsgebäude.

| Fraktion | Upgrade | Gebäude | Credits | Wirkung |
|---|---|---|---|---|
| Westbund | Schutzwesten | Kaserne | 1000 | Infanterie hält 25 % mehr aus. |
| Westbund | Verbundpanzer | Fabrik *(T)* | 1800 | Schwere Fahrzeuge halten 20 % mehr aus. |
| Westbund | Laserkristalle | Forschung | 1500 | Laserwaffen machen 25 % mehr Schaden. |
| Westbund | Kondensatoren | Forschung | 2000 | Energieschilde sind 40 % stärker. |
| Westbund | Feldsanitäter | Kaserne | 900 | Infanterie heilt sich in Feuerpausen selbst. |
| Westbund | Zieloptik | Fabrik *(T)* | 1500 | Panzerkanonen und Laser schießen 12 % weiter. |
| Westbund | Titanzellen | Flugfeld | 1500 | Alles, was fliegt, hält 25 % mehr aus, auch Baudrohnen. |
| Westbund | Feuerleitnetz | Forschung | 1500 | Patriot-Batterien machen 25 % mehr Schaden und schießen 10 % weiter. |
| Westbund | Enterkommando | Kaserne | 1000 | Infanterie kann gegnerische Gebäude einnehmen. |
| Rote Allianz | Volksmunition | Kaserne | 1200 | Infanterie macht 20 % mehr Schaden. |
| Rote Allianz | Wolframkern | Fabrik *(T)* | 1800 | Kanonen machen 20 % mehr Schaden. |
| Rote Allianz | Napalm | Forschung | 1200 | Flammenwerfer machen 30 % mehr Schaden. |
| Rote Allianz | Reaktivpanzer | Forschung | 2000 | Schwere Fahrzeuge halten 20 % mehr aus. |
| Rote Allianz | Eilmarsch | Kaserne | 900 | Infanterie läuft 15 % schneller. |
| Rote Allianz | Ladeautomat | Fabrik *(T)* | 1800 | Kanonen schießen 15 % schneller. |
| Rote Allianz | Panzerwanne | Flugfeld | 1400 | Alles, was fliegt, hält 25 % mehr aus. |
| Rote Allianz | Stahlbeton | Forschung | 1600 | Alle Gebäude halten 25 % mehr aus, auch künftige. |
| Rote Allianz | Politoffiziere | Kaserne | 1000 | Infanterie kann gegnerische Gebäude einnehmen. |
| Schattenfront | Hartkern | Kaserne | 1000 | Gewehre und MGs machen 20 % mehr Schaden, auch auf Fahrzeugen. |
| Schattenfront | Frisierte Motoren | Fabrik | 1200 | Landfahrzeuge fahren 15 % schneller, auch Sammler. |
| Schattenfront | Hohlladung | Forschung | 1800 | Raketen machen 20 % mehr Schaden. |
| Schattenfront | Beta-Gift | Forschung | 1200 | Giftwaffen machen 35 % mehr Schaden. |
| Schattenfront | Beutewesten | Kaserne | 1000 | Infanterie hält 20 % mehr aus, auch Arbeiter. |
| Schattenfront | Bordschweißer | Fabrik | 1000 | Landfahrzeuge und Schiffe reparieren sich mehr als doppelt so schnell. |
| Schattenfront | Doppel-Waffenträger | Flugfeld | 1000 | Flugzeuge machen 30 % mehr Schaden. |
| Schattenfront | Lenkdraht | Forschung | 1500 | Raketen fliegen 12 % weiter. |
| Schattenfront | Unterwanderung | Kaserne | 800 | Infanterie kann gegnerische Gebäude einnehmen. |

### Ressourcenbaum

Neben Credits gibt es vier Rohstoffe auf der Karte und einen veredelten:

| Rohstoff | Fundort | Verwendung |
|---|---|---|
| **Holz** | Wäldchen mit Stammstapeln, je zwei neben jeder Startbasis | fast alle Gebäude |
| **Eisen** | Erzfelsen neben jeder Startbasis | wird zu Stahl geschmolzen |
| **Öl** | Ölquellen mit nickendem Förderbock am Rand jeder Startbasis | Stahlwerk und alle Flugzeuge |
| **Gold** | Adern in der Kartenmitte, umkämpft | Forschung, Superwaffen, teuerste Einheiten |
| **Stahl** | entsteht automatisch: jedes fertige Nachschubgebäude schmilzt pro Sekunde aus 2 Eisen und 1 Öl einen Stahl | Fabriken, Abwehr, schwere Fahrzeuge |

Sammler holen jeden Rohstoff: Rechtsklick auf ein Vorkommen, oder die Schaltflächen *Holz / Eisen / Öl / Gold sammeln*. Die Kosten stehen im Tooltip jeder Schaltfläche, die Kopfleiste zeigt alle Vorräte. Mehrere Nachschubgebäude schmelzen schneller. Die KI verteilt ihre Sammler reihum auf alle Rohstoffe.

### Seestreitkräfte

Die Karte hat einen **Mittelsee**, vier **Kanäle** zu den Ecken und je eine **Bucht** vor jeder Startbasis. Das Wasser bildet einen Baum ohne Schleifen und sperrt das Land nirgends ab. Ab dem Fabrikbau bauen Spieler am Ufer eine **Werft** (muss am Meer stehen, Pier zeigt zum Wasser). Schiffe fahren nur auf dem Meer, stampfen und rollen im Seegang und ziehen Heckwellen.

| | Werft | leichtes Schiff | schwerer Kreuzer (braucht Forschung) |
|---|---|---|---|
| **Westbund** | Marinewerft mit Glashalle und Portalkran | Sentinel-Korvette: Raketen gegen Boote und Flugzeuge, Schildgenerator | Aegis-Kreuzer: Senkrechtstarter, Artillerie 52 m, Hubschrauberdeck |
| **Rote Allianz** | Schiffswerft mit Sägedach, Schlot, Drehkran | Sturm-Kanonenboot: billig und robust | Oktober-Schlachtkreuzer: drei Doppelgeschütze, zerlegt Gebäude |
| **Schattenfront** | Schmugglerhafen aus Holz, Zeltplane, Ausguck | Schmuggler-Kutter: schnell, MG | Piraten-Fregatte: Raketensalven, Containerstapel, Totenkopfflagge |

Alle Schiffe haben Reling, Bullaugen, Rettungsboote, Besatzung, drehendes Radar, wehende Flaggen und Rauch. Die KI baut eine Werft und eine Flotte von höchstens sechs Schiffen, die ab drei Schiffen die Werft oder Küste des Gegners angreift. Test: `--seashow` stellt Werft und alle Schiffe in die Heimatbucht. Test der Abwehrbauten: `--defensetest` (Drehung, Ausrichtung, Schaden je Fraktion). Karten: `--map=1..55`, `--size= --water= --islands= --resources= --hills= --forest= --seed=` und `--mapimg=datei.png` (Kartenbild in `shots/`); Tageszeit: `--hour=` und `--daycycle=` (Minuten pro Tag); Explosionen: `--boomtest`; Menü: `--mapdialog`, `--menupick=N`. Schnellboot (Rote Allianz) und Jetski (Schattenfront) sind schnelle, zerbrechliche Ergänzungen der Werft; der Westbund hat mit der Korvette sein Schnellschiff. Nahaufnahme der Arbeiterfiguren: `--workershow`. U-Boote (Rote Allianz, Schattenfront) sind getaucht unsichtbar, solange kein Gegner näher als 10 m ist, und tauchen nur nach einem Torpedoschuss kurz auf. Der Atlas-Flugzeugträger (Westbund) baut selbstständig bis zu vier Falken-Kampfdrohnen (je 250 Credits).

Der **Nebel des Krieges** verdeckt Gelände, das du noch nicht erkundet hast. Bauplätze müssen erkundet sein.

---

### Karten und Tageszeit

Im Startmenü öffnet **Karte und Tageszeit …** einen Dialog mit Vorschau:

- **40 Standardkarten:** zehn Landschaftstypen (Kreuzsee, Windungen, Seenplatte, Uferkanal, Hochland, Inselmeer, Waldwelt, Steppe, Schären, Klamm) in je vier Größen und Abwandlungen.
- **Goldbucht (Karte 41):** kompakte Karte für ein Duell mit zwei Goldadern am Seeufer und zwei weiteren Nachschubdepots. Die Landwege führen um den See, während Werften in den Buchten Zugang zum selben Gewässer bieten. Die KI zieht hier im Duell den Werftbau vor und schickt ihre erste Flotte zur feindlichen Werft oder in Richtung Goldader.
- **Küstenkontrolle:** Optionaler Siegmodus für freie Duelle auf Karten mit verbundenen Gewässern und zwei erreichbaren Küstenposten. Halte am selben Posten die Landzone mit Landkampfeinheiten und die Seezone mit Schiffen. Jede so gehaltene Küste bringt einen Punkt pro Sekunde. Ab 90 Punkten gewinnt die führende Seite. Wer den Gegner vollständig ausschaltet, gewinnt ebenfalls. Fehlen geeignete Küstenposten, startet ein reguläres Gefecht.
- **Mangrovenküste (Karte 42) und Basaltinsel (Karte 43):** Tropische Küste mit Frühnebel und eine Vulkaninsel mit Basalt und rauchendem Krater.
- **Regler für eigene Karten:** Größe (160 bis 336 m), Wasseranteil, Inseln, Rohstoffe, Hügel, Wald, dazu Gewässerform und Zufallszahl. Die Vorschau zeigt Gewässer, Höhen, Startpunkte und Vorkommen. „Zufällige Karte" würfelt alles.
- **Gewässerformen:** *Kreuzsee* (Mittelsee mit vier Kanälen zu den Buchten), *Windungen* (geschwungene Kanäle), *Getrennte Seen* (eigene See je Basis, keine Seeverbindung), *Uferkanal* (Kanal entlang dreier Ränder). Landbrücken sichern, dass alle Basen und Vorkommen zu Fuß erreichbar bleiben.
- **Tag und Nacht:** Startzeit und Tagesdauer (fest, 6, 14 oder 30 Minuten pro Tag). Sonne und Mond wandern, Himmel, Nebel und Belichtung wechseln, die Uhr steht in der Kopfleiste. Nachts sehen Einheiten und Gebäude etwa ein Viertel weniger weit.
## Die Fraktionen

| | **Westbund** | **Rote Allianz** | **Schattenfront** |
|---|---|---|---|
| **Stil** | Hightech, präzise, teuer | Masse, Panzer, Wille | Guerilla, Tarnung, Improvisation |
| **Farbe / Muster** | Blau, digitales Pixeltarn | Rot, Waldtarn, Sichtbeton | Sand und Rost, Wüstenplatten |
| **Strom** | benötigt | benötigt | nicht nötig |
| **Besonderheiten** | Energieschilde auf Fahrzeugen und Hubschraubern (laden nach 4 s ohne Treffer auf) · Fliegende Baudrohnen · Spähdrohne | Reguläre Infanterie wird **paarweise** ausgebildet · Hordenbonus (+33 % Feuerrate ab vier Kameraden) · 50 % schnellere Beförderung · Propaganda-Aura des Propagandazentrums | Infanterie **tarnt sich** nach 2 s Stillstand · **Schrottbergung** (Fahrzeuge werden bis Stufe 3 stärker) · **Kopfgeld** (20 % des Werts jedes Abschusses) · Fahrzeuge reparieren sich selbst |
| **Generalsfähigkeiten** | Aufklärungsdrohne · Präzisionsluftschlag · Fallschirmjäger · Offiziersschule · Reparaturschwarm · Zweite Staffel · Impulsschlag · Schwere Bombe | Artilleriesperrfeuer · Staatsreserve · Volksmiliz · Kaderschmiede · Sturmbefehl · Trommelfeuer · Kriegswirtschaft · Feuersturm | Giftnebel · Feldreparatur · Hinterhalt · Kopfgeldliste · Sabotage · Giftregen · Schrauberbande · Raketenregen |
| **Superwaffe** | Orbitalkanone (Laserstrahl) | Atomsilo | Giftraketen-Silo |
| **Luftwaffe** | Lanze-Jäger, Aegis-Tarnkappenbomber, Sperber-Heli | Sturm-Abfangjäger, Bär-Bomber, Taifun-Heli | Schrott-Gleiter, Giftsprüher |

---

## Einheiten und Gebäude

Kosten in Credits. *(T)* = braucht das Forschungsgebäude.

### Westbund

| Einheit | Kosten | Rolle |
|---|---|---|
| Baudrohne | 800 | Fliegender Baumeister, baut über jedes Gelände |
| Logistik-Lkw | 600 | Sammler |
| Marinesoldat / Panzerjäger | 150 / 300 | Infanterie / Raketen gegen Fahrzeuge und Luft |
| Sandviper-Buggy | 640 | Dünenbuggy mit schwerem MG: Aufklärer, jagt Nachschub und Infanterie |
| Falke-Kampfpanzer | 900 | Standardpanzer |
| Hornet-Flakwagen | 700 | Flugabwehr |
| Lanzen-Raketenwerfer *(T)* | 1.200 | Weitreichende Raketenartillerie |
| Bastion-Laserpanzer *(T)* | 1.600 | Laser, trifft auch Luftziele |
| Sperber-Kampfheli | 1.500 | Schwebender Jäger |
| Spähdrohne | 300 | Aufklärer mit riesiger Sichtweite |
| Lanze-Jäger | 1.300 | Jagdflieger, Lenkraketen gegen Luft und Boden |
| Aegis-Tarnkappenbomber *(T)* | 2.400 | Bombenteppich gegen Bodenziele |

Gebäude: Kommandozentrale, Fusionsreaktor, Nachschubzentrum, Kaserne, Waffenfabrik, Flugfeld, Patriot-Batterie, Forschungszentrum, Orbitalkanone.

### Rote Allianz

| Einheit | Kosten | Rolle |
|---|---|---|
| Bautraktor | 800 | Baumeister |
| Nachschub-Lkw | 600 | Sammler |
| Volksgrenadier / Panzerfaust-Trupp | 170 / 480 | Infanterie, je **ein Paar** |
| Bär-Kampfpanzer | 800 | Standardpanzer |
| Drache-Flammpanzer | 700 | Flammen gegen Infanterie und Gebäude |
| Gatling-Flakpanzer | 750 | Flugabwehr |
| Sturm-Haubitze *(T)* | 1.100 | Schwere Artillerie |
| Koloss-Panzer *(T)* | 2.000 | Doppelkanone, 1.500 Leben |
| Taifun-Kampfheli | 1.400 | Gatling-Hubschrauber |
| Sturm-Abfangjäger | 1.200 | Jagdflieger mit Bordkanonen |
| Bär-Bomber *(T)* | 2.500 | Viermotoriger Teppichbomber |

Gebäude: Hauptquartier, Kohlekraftwerk, Versorgungsdepot, Kaserne, Panzerwerk, Hubschrauberbasis, Gatling-Bunker, Propagandazentrum, Atomsilo.

### Schattenfront

| Einheit | Kosten | Rolle |
|---|---|---|
| Arbeiter | 250 | Baumeister (schwach, billig) |
| Sammler-Pickup | 500 | Sammler |
| Rebell / RPG-Kämpfer | 150 / 300 | Infanterie, tarnt sich |
| Kradräuber | 350 | Geländemotorrad, Sozius schießt: schnellster Überfall auf Nachschub |
| Technical | 500 | Pickup mit MG |
| Raketenbuggy | 900 | Raketensalven auf große Distanz |
| Skorpion | 700 | Leichter Panzer |
| Toxinlaster | 700 | Gift gegen Infanterie |
| Sprengwagen | 600 | Selbstzerstörung, verheerend gegen Gebäude |
| Flak-Pickup | 600 | Mobile Flugabwehr |
| Bombardier *(T)* | 1.300 | Giftrakete mit riesiger Reichweite |
| Schrott-Gleiter | 550 | Billiger Ultraleichtflieger mit MG |
| Giftsprüher | 1.100 | Doppeldecker, sprüht Gift auf Bodentruppen |

Gebäude: Versteck, Umschlagplatz, Ausbildungslager, Schrottwerkstatt, Schotterpiste, Stinger-Stellung, Schwarzmarkt, Giftraketen-Silo.

### Waffen und Panzerungen

Jede Waffe hat gegen jede Panzerungsklasse (Infanterie, leicht, schwer, Luft, Gebäude) einen eigenen Schadensfaktor (siehe `scripts/defs.gd`, Tabelle `DMG_MOD`). MG sind stark gegen Infanterie, Kanonen gegen Fahrzeuge, Flak gegen Luft, Artillerie und Bomben gegen Gebäude, Flammen und Gift gegen Infanterie.

**Gelände und Stellung** (`scripts/tactics.gd`, `scripts/field_cover.gd`)

- **Deckung im Freien** – Schützen und Panzerjäger suchen unter Beschuss in der Nähe Schutz an Gebäuden und frischen Fahrzeugwracks. Liegt das Hindernis zwischen Schütze und Ziel, sinkt der Schaden durch Gewehr- und MG-Feuer von Bodeneinheiten um 28 %. Ein Wrack schützt zehn Spielsekunden. Ein Marschbefehl hat Vorrang. Die kurze Pause beim Ausweichen verlängert sich durch weitere geschützte Treffer nicht. Das hilft besonders der Roten Allianz mit ihren kürzeren Gewehrreichweiten. [Messung und Testbefehle](docs/deckung-balance.md)

- **Flanke:** Fahrzeuge sind vorn am stärksten gepanzert. Direktes Feuer von der Seite macht 15 % mehr Schaden, von hinten 35 % mehr. Artillerie, Bomben, Gift und Sprengladungen treffen überall gleich.
- **Höhe:** Wer mindestens 2,5 m höher steht als sein Ziel, trifft 15 % härter. Von unten bergauf sind es 10 % weniger. Flieger sind ausgenommen.
- **Niederhalten:** Infanterie unter Gewehr-, MG-, Flammen- oder Artilleriefeuer duckt sich, sobald sie in kurzer Zeit etwa 40 % ihrer Lebenspunkte verliert. Sie bewegt sich dann 40 % langsamer und schießt seltener, bis das Feuer drei bis fünf Sekunden lang aussetzt. Die Statuszeile zeigt „Niedergehalten“. Helden und Truppen in Häusern lassen sich nicht niederhalten. Gemessene Wirkung auf die Balance: `docs/taktik-balance.md`; der Testschalter `--notactics` schaltet alle drei Regeln ab.

Über niedergehaltener eigener Infanterie erscheint ein orangefarbener Winkel. Bei einer ausgewählten Einheit zeigt die Statuszeile für kurze Zeit, um wie viel die Position den Schaden des letzten Treffers verändert hat.

**Luftwaffe:** Hubschrauber schweben. **Flächenflieger** (Jäger, Bomber, Gleiter, Sprühflieger) können nicht schweben: Sie fliegen mit Wendekreis und Querneigung Angriffsschleifen und kreisen um Ziel oder Wachpunkt.

---

## Steuerung

| Aktion | Eingabe |
|---|---|
| Auswählen | Linksklick |
| Rahmenauswahl | Linksklick ziehen |
| Zur Auswahl hinzufügen | Shift |
| Alle gleichen Typs auf dem Bildschirm | Doppelklick oder Strg+Klick |
| Bewegen / Angreifen | Rechtsklick |
| Angriffsbewegung | **A**, dann Ziel anklicken |
| [Vormarsch mit Panzern](docs/trupphilfe.md) | Nur Panzer und bewaffnete Infanterie auswählen, **A** drücken und auf den Boden klicken. Die Panzer fahren vor, Truppsanitäter bekommen die hinteren Plätze. |
| Wegpunkt anhängen | **Shift+Rechtsklick** ins Gelände oder auf die Minikarte. **A**, dann **Shift+Linksklick** hängt einen Angriffsmarsch an. Ein normaler Marschbefehl oder Stopp ersetzt die Route. |
| Gebäude einnehmen | Infanterie auswählen, **C** und das gegnerische Gebäude anklicken, oder Strg+Rechtsklick darauf |
| Stellung bewachen | **V**, dann Ziel anklicken. Bewaffnete Einheiten verteidigen ihren Posten und kehren nach dem Gefecht zurück. |
| Lockere Aufstellung | Ab vier bewaffneten Infanteristen staffelt sich ein reiner Fußtrupp am Ziel in versetzten Reihen. Gemischte Verbände behalten beim normalen Marsch ihre gewohnten Abstände. |
| Feste Formation | Mindestens zwei Einheiten auswählen und **Strg+F** drücken. Sie beziehen am Ziel wieder ihre gespeicherte Aufstellung. Bodentruppen passen ihr Marschtempo an die langsamste Einheit an und dürfen in Engstellen einzeln passieren. Erneut **Strg+F** löst die Formation für weitere Marschbefehle. |
| Fahrzeugwanne ausrichten | **Ausrichten** in der Befehlsleiste wählen und ins Gelände klicken. **F** richtet ausgewählte Bodenkampffahrzeuge direkt zum Mauszeiger aus. In einer festen Formation drehen sie parallel in die Richtung vom Gruppenmittelpunkt zum Ziel. |
| Stopp | **S** |
| Alle Kampfeinheiten | Strg+A |
| Schnell speichern / laden | F5 / F9 (Einzelspieler-Gefecht und Missionen) |
| Kontrollgruppe speichern / wählen | Strg+1…9 / 1…9 (2× drücken: Kamera hin) |
| Nachschub sammeln | Rechtsklick eines Sammlers auf ein Depot |
| Bauen / reparieren | Bauarbeiter auswählen, Gebäude unten wählen und platzieren; Rechtsklick auf Baustelle setzt fort |
| Sammelpunkt | Produktionsgebäude auswählen, R oder Fahne und Ziel auf dem Spielfeld oder der Minikarte wählen. Direkt per Rechtsklick geht es auch. Umschalt+R oder Rechtsklick auf die Schaltfläche löscht das Ziel. Sammler arbeiten automatisch. |
| Kamera | Pfeiltasten / Bildschirmrand / mittlere Maustaste ziehen |
| Zoom / Drehen | Mausrad / **Q** und **E** |
| Gefechtskamera | **F6** fährt dicht an die Bildmitte und senkt den Blickwinkel. Erneut **F6** für die Strategieansicht. Schwenken, Drehen und Zoomen bleiben möglich. |
| Zur letzten Meldung | Leertaste |
| Zum Hauptquartier | **H** |
| Zum nächsten untätigen Sammler springen und ihn auswählen | **I** |
| Zu Mira, Funke oder Asha springen und die Figur auswählen | **F2** oder Porträt neben dem Einheitennamen |
| Fähigkeit eines ausgebildeten Helden einsetzen | **D** oder **R**, dann das Ziel anklicken. Beide Befehle teilen sich die Abklingzeit. |
| Generalsfähigkeiten | **G** |
| Hilfe / Menü | **F1** / **Esc** |

Während einer Einzelspielermission oder eines freien Gefechts legt **Esc → Spielstand speichern** oder **F5** einen neuen Stand an. **F9** lädt sofort den neuesten Stand. Ältere Stände bleiben erhalten. Unter **Spielstand laden** im Haupt- oder Pausenmenü findest du sie mit Kapitel- oder Kartenname, Spielzeit und Datum. Nach dem Laden kannst du den nächsten Befehl geben, auch wenn beim Speichern gerade ein Bauauftrag, eine Ausbildung oder ein Nachschubabwurf lief.

Beim Platzieren eines Gebäudes zeigt ein Phantom, ob der Platz gültig ist; Shift hält den Modus für mehrere Bauten.

Ein Rechtsklick auf einen sammelbaren Rohstoff in der oberen Leiste gibt den ausgewählten Sammlern den Auftrag. Ohne Auswahl erhält ihn ein untätiger Sammler. Die Rohstoff-Tooltips zeigen, wie viele Sammler bereits damit beschäftigt sind.

Im freien Gefecht beginnt die Kamera zwischen Startbasis und nächstem Nachschubdepot. Beim Platzieren des ersten Nachschubzentrums markiert das Spiel einen gültigen Bauplatz auf der eigenen Seite des Depots, wenn es dort einen findet.

---

## Mehrspieler

Im Hauptmenü öffnet **Mehrspieler …** die Lobby für das lokale Netz. Ein Rechner wählt **Spiel eröffnen** und zeigt seine IP-Adresse an. Bis zu sieben andere tragen diese Adresse ein und wählen **Beitreten**. Alle wählen ihren Namen und ihre Fraktion. Karte, Tageszeit und Schwierigkeit kommen vom Eröffner. Die Verbindung verwendet UDP-Port 24680 und erfordert dieselbe Spielfassung auf allen Rechnern.

Für ein Teamgefecht gibt der Eröffner verbündeten Plätzen dieselbe Teamnummer. Für ein Duell oder ein freies Gefecht bleibt **Ohne Team** gewählt. Freie Plätze lassen sich mit KI besetzen. Das **Einheitenlimit** (100, 150, 200 oder 300 je Partei, Standard 200, oder ohne Grenze) zählt lebende Einheiten und Aufträge in Ausbildung; es hält große Partien flüssig. Testschalter `--unitcap=N`. Ab fünf Parteien kommen vier seitliche Startplätze hinzu, und die Karte wächst bei Bedarf. So können etwa zwei Freunde gegen zwei KI-Gegner antreten. Verbündete teilen die Sicht ihrer Truppen und ihrer Aufklärung. Hellblaue Markierungen auf der Übersichtskarte zeigen den Partner. Jeder verwaltet seine eigenen Rohstoffe und befehligt seine eigenen Truppen.

Während der Partie öffnet **Enter** den Chat für alle menschlichen Mitspieler. **Enter** sendet die Nachricht, **Esc** verwirft sie. Der Verlauf enthält die letzten 40 Nachrichten.

Wer als Gast geht, gibt seinen Platz auf. Wer seine letzte Einheit und sein letztes Gebäude verliert, kann weiter über die Sicht des Partners zuschauen. Gewinnt der Partner, bekommt auch der ausgeschiedene Mitspieler den Teamsieg. Das Team verliert, sobald sein letzter Platz ausscheidet. Verlässt der Eröffner die Partie, endet die Verbindung und jeder Rechner spielt allein weiter.

**Wiederholungen:** Neu gestartete freie Einzelspielergefechte und LAN-Partien werden aufgezeichnet (`user://wiederholungen`). Das Hauptmenü zeigt sie unter **Wiederholungen …**. Beim Abspielen ist die ganze Karte sichtbar, das Tempo reicht von Pause bis achtfach. Wähle eine Zielzeit und springe vor oder zurück. Bei einem Rücksprung baut das Spiel die Partie vom Anfang bis zur Zielzeit neu auf. Die Spielfassung muss zur Aufnahme passen. Kampagnen und aus Spielständen fortgesetzte Einzelspielergefechte haben keine Wiederholungen.

**Technik wie in Generals: Lockstep.** Übers Netz gehen nur Befehle, jeder Rechner rechnet die Partie selbst (`scripts/lockstep.gd`).
- Alle Spielerbefehle (Bauen, Ausbilden, Sammelpunkt, Bewegen, Angreifen, Ernten, Stoppen, Verkaufen, Generalsfähigkeiten, Superwaffe, Heldenfähigkeit, Aufgeben) laufen als Befehlsobjekte über `Game.issue` und werden in `Game.exec_cmd` auf allen Rechnern im selben Takt ausgeführt, mit 3 Takten Vorlauf (50 ms).
- Die Spiellogik ist deterministisch: fester Physiktakt, ein gemeinsam geseedeter Zufall (`Game.rng`), Objektnummern in Entstehungsreihenfolge, Zeitgeber der Generalsfähigkeiten im Spieltakt statt nach Bildrate, Sichtweite bei Nacht je Takt aus der Spielzeit. Zufall, der nur der Darstellung dient, bleibt frei.
- Alle 2 s vergleichen die Rechner eine Prüfsumme über Einheiten, Gebäude, Rohstoffe und den Zufallszustand. Weicht sie ab, meldet das Spiel den Takt. Fehlen Befehle des Mitspielers, hält die Simulation kurz an („Warte auf Mitspieler …“). Bricht die Verbindung ab, läuft die Partie allein weiter.
- Das Pausemenü hält die Partie im Mehrspieler nicht an.

**Testen auf einem Rechner** (zwei Instanzen, siehe Testschalter):

```
godot --path . -- --host --faction=west --seed=7 --netlog
godot --path . -- --join=127.0.0.1 --faction=red --netlog
```

Geprüft mit drei und vier Instanzen auf einem Rechner, jeweils mit gleichen Prüfsummen auf allen: vier KIs (276 s), drei Menschen und eine KI mit echten Spielerbefehlen (234 s), Verlassen mitten in der Partie, Aufgeben bei bestehender Verbindung, Lobby mit drei Spielern. Vier Aufnahmen liefen genau wie das Original, drei davon in achtfachem Tempo. Auf mehreren Rechnern ist es noch nicht getestet.

## Kampagne und Tutorial

**Entscheidungen im Feldzug**

Nach der Südbrücke (Westbund), „Das Signal“ (Rote Allianz) und „Das Pochen“ (Schattenfront) entscheidest du auf dem Siegbildschirm, wie deine Truppen bis zum Finale vorgehen. Ein erneuter Sieg im Entscheidungskapitel erlaubt dir, den anderen Weg zu wählen. Bei älterem Kampagnenfortschritt kannst du die Wahl vor dem nächsten Einsatz nachholen. Bereits gespeicherte Partien behalten ihren bisherigen Verlauf.

In „Zeugen“ und den beiden Passkapiteln der Allianz und der Schattenfront baust du mit Baudrohne, Bautraktor oder Arbeitern eine Basis auf. Der mobile Weg führt über die Fahrzeugproduktion zum gegnerischen Posten. Auf dem anderen Weg befestigst du die Stellung und wehrst drei oder vier Wellen ab. Schütze in beiden Fällen das Hauptquartier. Die Einsatzbesprechung und die Zielliste zeigen dir, welche Gebäude deine Fraktion benötigt.

Anschließend trifft die Reserve an festen Orten der Handlung ein. Auf dem mobilen Weg kommen zwei Fahrzeuge. Auf dem defensiven Weg kommen vier Wachleute und die Eskorte und deine Veteranen werden versorgt. In Aurelia räumst du je nach Wahl zwei Posten auf der Oststraße oder hältst die Zufahrt, bis die Reserve den Weg öffnet.

**Veteranen**

Nach einem Sieg rücken bis zu sechs überlebende Bodeneinheiten ab Veteranenrang ins nächste Kapitel vor. Zuerst zählt der Rang, dann die Erfahrung. Die Truppe kommt mit voller Gesundheit zurück. Helden, Figuren der Handlung, unbewaffnete Einheiten, Schiffe und Flugzeuge bleiben ausgenommen. Eine Wiederholung ersetzt bei einem Sieg die Liste für das nächste Kapitel. Nach einer Niederlage bleibt sie erhalten.

Die Einsatzbesprechung nennt Typ und Rang. Über **Veteranen auswählen** in der Zielliste holst du die Gruppe zusammen. In „Der Falke fliegt“ kommt sie erst nach der Landung zur Bodeneskorte.

**Funkentscheidungen im laufenden Einsatz**

In Kapitel 3 bis 5 jedes Feldzugs meldet sich ein Mitglied deiner Gruppe, sobald du einen wichtigen Ort erreichst oder einen Auftrag erfüllst. Über das Fadenkreuz im Funkfenster springst du zum Schauplatz. Du hast 30 Sekunden Spielzeit für deine Antwort. Läuft die Zeit ab, gilt die erste Option. Unter **Erledigte Ziele** kannst du die Entscheidung nachlesen.

* Beim **Westbund** musst du etwa im Eisregen entscheiden, ob die Lkw mehr aushalten oder mit Winterketten schneller fahren sollen.
* Bei der **Roten Allianz** kannst du nach dem Nachbeben die Familien am Tunnel versorgen oder mit Tragen schneller aus dem Pass bringen.
* Bei der **Schattenfront** entscheidest du am zweiten Beweiskasten, ob Lena die Verfolger ablenkt oder die letzte Kopie vorbereitet.

Wählst du am Lazarett oder am Viadukt die Versorgung, sammle beschädigte Bodeneinheiten im markierten Kreis. Die erste Behandlung erfolgt nach zwölf Sekunden, drei weitere folgen im Abstand von 18 Sekunden. Jeder Durchgang stellt bis zu 35 Prozent der maximalen Lebenspunkte wieder her. Eine offene Anfrage bleibt beim Speichern erhalten. Ältere Spielstände behalten ihren bisherigen Ablauf.

**Die Nacht von Aurelia**

In Kapitel 6 erlischt die Beleuchtung der Stadt Viertel für Viertel. Die Staffel des Westbunds kehrt über die Kuppel zurück, in der Roten Allianz steigt Dampf an der Kreuzung auf und Asha folgt den Lichtern im Nebel. Mit dem Erreichen der Kuppel antwortet das Prisma. In Kapitel 7 geht das Licht von der Metro aus wieder an. Welche Stationen als Nächstes aufleuchten, hängt von deinem Auftrag ab.

Sobald eine Szene in Sicht ist, erscheint in der Zielliste **Kamerafahrt**. Ein Klick zeigt das Geschehen acht Spielsekunden lang und führt dich dann zurück. Du kannst jederzeit selbst schwenken oder zoomen. Die Partie läuft dabei weiter. Im [Spielbericht mit Bildern](docs/kampagnen-spieltest.md) siehst du die sechs Kapitel im Vergleich.

Auch in den früheren Kapiteln reagieren die Menschen und Tiere rund um sichtbare Gefechte. Bewohner laufen in Deckung und kommen nach einer Ruhepause wieder hervor. Herden fliehen, Vögel steigen auf und in nahen Häusern flackert die Stromversorgung. Die sichtbaren Effekte verändern weder deine Sichtweite noch den Strom deiner Basis.

**Die drei Finale in Aurelia**

Die 21 Kapitel beginnen mit einer persönlichen Notiz und einem Porträt. Beim Westbund liest du das Logbuch, bei der Roten Allianz das Schichtbuch und bei der Schattenfront die Geschichten der Runde am Feuer.

Der Westbund sucht Vermisste, die Rote Allianz versorgt den Westschacht mit Luft und die Schattenfront bringt die Gesandten zum Feuer. Baue die Basis aus und bringe mindestens zwei von drei Wagen zur Kuppel. Während der Arbeiten müssen zwei Wagen am Einsatzort bleiben. Verlässt einer den Bereich und bleibt nur ein Wagen zurück, beginnt die Arbeitszeit beim nächsten Versuch von vorn. Rot markiert die Angriffsrichtung, Gelb das Ziel. Sobald die Wagen in Sicherheit sind, übernehmen die Hauptfiguren den Schluss des Kapitels.

An der Ostmetro zeigt der Film bereits den Ort, den du später im Stadtgebiet wiedererkennst. Die drei Parteien lösen dort unterschiedliche Aufgaben.

* **Westbund** – Wähle zwei der drei Sammelstellen bei Schule, Innenhof und Bäckerei. Schicke je einen Wagen für neun Sekunden hin oder fahre die Orte nacheinander ab. Sammle danach alle verbliebenen Wagen an der Metro.
* **Rote Allianz** – Teile den Verband. Besetze Nord- und Südpumpe mit jeweils mindestens drei Bodentruppen und die Metro mit zwei Wagen. Nach insgesamt 45 Sekunden gemeinsamer Arbeit ist der nötige Druck erreicht. Bei einem Ausfall pausiert die Uhr. Eine laufende Pumpe erkennst du am drehenden Rad.
* **Schattenfront** – Schicke ein bis drei Bodentruppen zuerst ans Tor und dann zum Brunnen. Das Gespräch dauert an jedem Ort 18 Sekunden. Eine vierte Einheit im Kreis unterbricht es. Ziehe sie ab, um neu zu beginnen.

Die Kreise wechseln bei erfüllter Bedingung von Gelb zu Grün. Bei einer zu großen Gruppe am Feuer werden sie rot. Ein Klick auf das Ziel bewegt die Kamera zum gesuchten Ort. Bereits laufende ältere Finale behalten die vier bisherigen Wellen.

![Die drei Feldzüge im Hauptmenü von Stahlfront](docs/review/kampagnenstart.jpg)

**Landschaft und Leben:** Die Kampagnenkarten sind 400 bis 576 m groß und haben benannte Orte (Dörfer, Lazarett, Kesselwerk, Ruinenstädte). In den Dörfern leben neutrale Völker (Talvolk, Bergvolk, Uferleute) mit Milizen, die vor Bewaffneten ins Haus fliehen (`scripts/villagers.gd`). Wasser hat Wellen, Brandung und Schaum; verkaufte Gebäude werden mit Gerüst und Funken zurückgebaut.

Im Hauptmenü wählst du unter **Kampagne** den bebilderten Feldzug deiner Partei. Die Kapitelwahl zeigt deinen Fortschritt. **Tutorial** öffnet die vier Übungen, **Freies Gefecht** die Karten- und Gegnerauswahl. Jede Mission beginnt mit einer Einsatzbesprechung. Links oben stehen die offenen Ziele. Ein Klick auf ein mit **⌖** markiertes Ziel führt die Kamera zum Einsatzort oder zur verfolgten Einheit. Die ausgewählten Truppen behalten ihren Befehl. Erledigte Ziele lassen sich im Verlauf nachlesen. Die Sprecher melden sich per Funk. Abgeschlossene Kapitel stehen in `user://campaign.json` und schalten das nächste Kapitel frei. Tutorials sind immer offen.

- **Tutorials** (mit der im Hauptmenü gewählten Fraktion, ohne Gegner-KI): 1 Erste Schritte (Auswählen, Bewegen, Nachschub, Strom, Kaserne, Truppe), 2 Wirtschaft und Fabrik, 3 Gefechtsbefehle (Rahmen, Gruppen, Angriffsmarsch), 4 Luft, See und Fähigkeiten.
- **Kampagne „Das Licht über Lysa“ (Westbund)**, sieben Kapitel nach der Erzählung: 1 Port Meridian (Basis aufbauen, Raubzüge der Schattenfront abwehren, zehn Minuten halten), 2 Der Falke fliegt (Messpunkte überfliegen, mit einem Foto Unterstützung gewinnen und die Aufzeichnung per Funkwagen bergen), 3 Der Pass (sechs Lkw eskortieren, die Drohne abfangen, Dorf und Mast in freier Reihenfolge anfahren und die Aufzeichnungen heimbringen), 4 Die Brücke über Lysa (Brücke erobern, Lena begegnen, Gegenangriff abwehren und Falkes Notsignal von beiden Ufern aus orten), 5 Zeugen (Falke und das Kind Pip heimgeleiten, das Lazarett gegen die Elitegarde des Rates halten, bis Dr. Brandt die Datenspur gesichert hat), 6 Die Nacht von Aurelia (Falke hält den Himmel, Mira und Brandt gehen zur Kuppel am Lysa-Ufer, Aldane wird entwaffnet, die letzte Welle abgewehrt), 7 Das Licht (Namenslisten retten, optional den Notstrom einschalten, ORAKEL abschalten und die Kuppel gegen drei Wellen halten, bis das Prisma den Lichtschild legt).
- **Kampagne „Der lange Marsch nach Aurelia“ (Rote Allianz)**, sieben Kapitel aus der Sicht von Wolkow, Nastja und Funke (`docs/story/02_rote_allianz.md`): 1 Die Halle in Kessel-Ost, 2 Das Signal, 3 Der Pass (Konvoi, Tunnel, Mischa), 4 Der lange Marsch (Funke baut unter Beschuss die Behelfsbrücke am gesprengten Viadukt), 5 Die Frequenz (Nastja sichert den Beweis gegen Lasarew an drei Masten), 6 Die Nacht von Aurelia (Wolkow rückt zur Kuppel vor, Lasarew), 7 Der Schlaf (Funke kriecht durch den Bunkerschacht und schaltet das Silo ab). Alle Kapitel haben Intro, Outro, Standbilder und Funkgespräche.
- **Kampagne „Wer am Feuer sitzt“ (Schattenfront)**, sieben Kapitel aus der Sicht von Asha, Jago und Karga (`docs/story/03_schattenfront.md`): 1 Was übrig blieb (drei Feuer der Runde, Spähtrupp abwehren), 2 Das Pochen (Familienwagen retten, den Störsender ausschalten und Karga von den Horchstellen zurück zur Runde begleiten), 3 Der Pass (Spuren lesen, der Kartograf), 4 Die Werkstatt (Dorns Generator reparieren, die Mütter), 5 Die Wahrheit unter den Füßen (drei Beweiskästen), 6 Die Nacht von Aurelia (durch die Tunnel zur Kuppel), 7 Das Feuer (ohne Waffen: Feuer bauen, Runde einberufen, das Prisma spricht). Alle neuen Kapitel (r4–r7, s1–s7) werden von einem gemeinsamen Testspieler mit der Angabe `auto` in `scripts/missions_ext.gd` durchgespielt (`--missionplay`).
- **Missionen schreiben:** `scripts/missions.gd` beschreibt jede Mission als Daten (Karte, Start, Ziele, Ereignisse, Funksprüche, Niederlage); `scripts/mission_runner.gd` führt sie aus. Neue Bedingungen und Aktionen stehen in `_cond` und `_do`.
- **Spielbare Kapitelauftakte.** Bei der Roten Allianz führst du Funke an das gesprengte Viadukt oder begleitest Nastja zu den Funkmasten. Bei der Schattenfront besuchst du mit Asha die Feuerstellen, hörst mit Karga den Pass ab oder bringst Jago zum Generator. Die Einsatzkarte zeigt das erste Ziel. Nach dem Intro sind die benötigten Figuren ausgewählt. Eskorten, Vorposten und Verteidigungsaufträge ergeben sich aus den Ereignissen im Kapitel.
- **Zwischensequenzen:** Jedes Kapitel hat ein Intro und ein Outro mit Kinobalken, Kamerafahrten, Standbild, Kapiteltitel und vertontem Funk mit Porträts (Leertaste überspringt). Die Schlüsselmomente jeder Kampagne (Kapitel 1, 3 und 6) sind als Szenen inszeniert: Darsteller (`actor`) marschieren (`move`), greifen an (`attack`), Explosionen, Lichtblitze, Kamera folgt einer Einheit (`follow`) oder kreist (`orbit`), Abblende (`fade`). Eine Funkzeile kann ihre Szene mitbringen (`act(...)` in `missions.gd`, fünftes Feld in `missions_ext.gd`), dann beginnt die Handlung mit dem ersten Wort. Darsteller existieren nur im Film und verschwinden an seinem Ende, auch beim Überspringen.
- **Kompakte Expeditionen:** Die kürzeren Fassungen für die Rote Allianz (`--mission=exp-r4` bis `exp-r7`) und Schattenfront (`--mission=exp-s1` bis `exp-s7`) lassen sich direkt starten und haben eigene Fortschritts-IDs. Siedlungen stehen unter `map.sites`. Ortsangaben können sich auf einen benannten Ort beziehen, etwa `["site:kontakt", 0, 12]`.
- **Spannungsbogen und Inszenierung:** Die Kampagnenkapitel haben ein filmisches Intro und Outro (Letterbox, Kamerafahrt, Titelkarte, Funksprüche; mit Leertaste überspringbar) und gliedern sich in Akte mit Bannern: Aufbau, Wendepunkt, Höhepunkt, Auflösung. Skript-Ereignisse sind unter anderem Alarmsirenen, Kamerafahrten zum Geschehen, Blackout mit Tageszeitwechsel, Artillerieeinschläge, Verstärkung, Abschüsse und Fluchtbewegungen. Entscheidungen zählen: In Kapitel 4 bleibt Lena nur am Leben, wenn du sie nicht ausdrücklich angreifst.
- **Funksprüche:** Vorhandene Aufnahmen liegen unter `audio/lines/`. Die neuen Kapitel der Roten Allianz und Schattenfront zeigen ihre neuen Funksprüche als Text, bis Sprachaufnahmen dafür vorliegen.
- **Test:** `--mission=<id>` startet `t1`–`t4`, `c1`–`c7`, `r1`–`r7` oder `s1`–`s7`. `--missionauto` überspringt die Besprechung, `--missioncheck` prüft Startzustand und Ortsangaben. `--missionplay` steuert den Autotest in den Kampagnen sowie t1 und t3. Dazu kann `--missionexit` Godot bei Sieg (0) oder Niederlage (1) ohne Spielstandschreiben beenden. `--quit=650` begrenzt die Spielzeit, `--missionchain` startet im normalen Testmodus das nächste Kapitel. `--cine` zeigt auch mit `--missionauto` die Filmsequenzen. `--campaignmenu` zeigt die Kapitelliste.

## Ton

- **Einheitenstimmen:** Beim Auswählen, Marschbefehl, Angriffsbefehl, Bauen und Nachschubholen spricht eine Einheit eine Funkzeile, je Fraktion mit eigener Stimme und eigenem Ton (Westbund kühl und präzise, Rote Allianz tief und streng mit Funkverzerrung, Schattenfront rau und lässig). Luft- und Seeeinheiten haben eigene Marschzeilen.
- **Gebäudegeräusche:** Klick auf ein eigenes Gebäude spielt einen Klang je Rolle (Hauptquartier, Kraftwerk, Nachschub, Kaserne, Fabrik, Flugfeld, Werft, Abwehr, Forschung, Superwaffe). Dazu Platzieren und „Einheit fertig“.
- **Musik:** Jede Fraktion hat ihren eigenen Stil. Der Westbund klingt kühl, elektronisch und präzise (Synthesizerflächen, Arpeggios, Drumcomputer, FM-Glocke). Die Rote Allianz klingt schwer, mit Blechbläsern, Männerchor, Marschtrommel und Pauken. Die Schattenfront klingt rau und perkussiv, mit verzerrter Gitarre, Handtrommeln, Schrott und Bordun. Die Musik folgt der Spiellage: Hauptmenü (dort klingt die gerade gewählte Fraktion), ruhiger Aufbau, Gefecht, Sieg und Niederlage. Dazu kommen eigene Stücke für die Einsatzbesprechung und das Kampagnenmenü. Ein gemeinsames Leitmotiv („Das Licht“) zieht sich durch alle drei Fraktionen und die Kampagne, so wie die Geschichte.
- **Gefechtsmusik:** Sobald in Sichtweite gekämpft wird (ein Treffer an einem eigenen Objekt oder zwei sichtbare Treffer), wechselt die Musik vom Aufbau ins Gefecht. 20 s nach dem letzten Treffer kehrt sie zum Aufbau zurück, frühestens nach 14 s Gefecht. Aufbau und Gefecht einer Fraktion haben dieselbe Tonart, dasselbe Tempo und dieselbe Länge. Deshalb überblendet der Wechsel in 2,5 s an derselben Taktstelle (`scripts/music.gd`).
- **Superwaffen und Wendepunkte:** Wird eine Superwaffe abgefeuert, erklingt ein Stück im Stil der Fraktion, der sie gehört. Der Höhepunkt fällt auf den Einschlag. In den Missionen hat jeder Wendepunkt seine Musik: Gefahr (Hinterhalt, Alarm), Rettung (Verstärkung, das Licht kehrt zurück) und Wendung (neuer Akt, Entdeckung). Das Spiel erkennt die Art an der Farbe der Einblendung; eine Sirene bedeutet immer Gefahr. Ein Ereignis dauert 10 bis 13 s, die laufende Musik tritt solange zurück und kehrt unter dem Ausklang wieder. Zwischen zwei Wendepunkten liegen mindestens 30 s.
- **Bedienung:** F8 schaltet den Ton samt Musik ein und aus. **Optionen …** im Hauptmenü und im Pausenmenü regelt Musik und Gesamtlautstärke. Die Musik läuft über einen eigenen Bus „Musik“. Die Einstellung gilt sofort und bleibt in `user://settings.cfg` gespeichert.
- **Erzeugung:** `tools/audio/make_voice.py` erzeugt die Sprachzeilen mit einem KI-Sprachmodell (Schlüssel aus einer Umgebungsvariable, siehe Kopfkommentar), `tools/audio/process_voice.py` schneidet zu und legt den Funkfilter darüber, `tools/audio/make_sfx.py` synthetisiert die Geräusche, `tools/audio/make_engines.py` die Fahrgeräusche (nahtlose Schleifen für Ketten, Räder, Krad, Boot, Rotor, Düse, Propeller und Drohne). `tools/audio/make_weapons.py` erzeugt Schuss- und Einschlagklänge je Waffenart (MG, Gatling, Flak, Kanone, Rakete, Geschütz, Laser, Flammen, Gift, Torpedo); sie erklingen räumlich, nur im Sichtbereich und gedrosselt, damit Dauerfeuer nicht zu Rauschen wird. Im Spiel klingen die acht nächsten Fahrzeuge vor der Kamera, Tonhöhe und Lautstärke folgen dem Tempo. `tools/audio/make_music.py` komponiert und synthetisiert die 31 Musikstücke: eigene Melodien, eigene Klangerzeugung, keine Samples. Im Chor singt jeder Sänger mit eigener Stimmquelle, eigenem Vokaltrakt und eigenem Vibrato; bei den Blechbläsern hängt der Klang jedes Spielers am Blasdruck. Die Stücke landen als OGG in `audio/music/`. Aufgerufen wird das Skript über Blender, das numpy und den OGG-Encoder mitbringt (siehe Kopfkommentar); Schleifen sind auf das Sample genau taktlang und laufen nahtlos. Test: `--audiotest`, `--enginelog` zeigt, welche Fahrzeuge gerade klingen, `--autostart --musictest` prüft die Musik, `tools/music_events_check.gd` listet je Mission, welche Einblendung welche Musik auslöst.

## Story

Drei Erzählungen derselben Ereignisse – in jeder gewinnt die erzählende Fraktion, jede hat eigene Helden und besondere Charaktere.

- [Die Welt: Der Kessel, Aurelia und das Prisma](docs/story/00_welt.md)
- [Das Licht über Lysa – Westbund](docs/story/01_westbund.md) (Elin, Falke, Glas)
- [Der lange Marsch nach Aurelia – Rote Allianz](docs/story/02_rote_allianz.md) (Wolkow, Nastja, Funke)
- [Wer am Feuer sitzt – Schattenfront](docs/story/03_schattenfront.md) (Asha, Jago, Karga)

Die drei Kampagnen sind spielbar. Die Missionsfiguren nutzen bestehende Einheitenmodelle.

---

## Landschaft und Wetter

- **Biome:** Die Kampagne nutzt alpine, steppe, boreal, marsh, coast, ashland und highland. Bodenfarben, Vegetation, Schneegrenze, Felsmenge, Tierherden und Vögel werden je Biom bestimmt. Zwölf Dekortypen werden nach Biom gewichtet, darunter Steinmarken, Baumstämme, Knochen und Wracks.
- **Bäume:** Fichten und Kiefern prägen Hochlagen und felsige Zonen, Weiden und Birken feuchtere Böden. Eichen stehen an trockeneren Standorten, abgestorbene Bäume häufen sich im Aschland. An der Mangrovenküste wachsen Stelzwurzeln am Wasser und Palmen auf höherem Boden. Die Kronen bestehen aus einzelnen Blättern, Nadelgruppen und Palmenfiedern, die mit ihren Stämmen pro Kachel instanziert werden. Das OpenRouter-Entwurfsblatt liegt unter `models/source/biome/tree_reference.png`, der Prompt unter `tools/art/tree_reference.json`.
- **Siedlungen:** Häuser, Ruinen, Hallen und Hochhäuser säumen die Straßen. Die Materialpipeline verwendet lokale Kacheln aus `models/resources/bio_*`. Die OpenRouter-Texturen für geflickte Zeltplane, Schrottblech, Ufer-Schlick und erkaltete Lava wurden mit FLUX.2 Pro erstellt. Prompts und Provenienz stehen unter `tools/art/biome_prompts.json` und `models/source/biome/`.
- **Regen:** c4 startet mit Regen. `--rain=0..1` überschreibt die Stärke. Missionen können `"rain"` setzen oder das Wetter mit `{"do":"weather","rain":0.7}` ändern. Bodeneinheiten verlieren abseits befestigter Wege bis zu 40 % Tempo. Bei stärkerem Regen werden Straßen bei der Wegsuche bevorzugt. F8 schaltet auch die Regenschleife stumm.
- **Nachtregen und Nebel:** Mondlicht bleibt bei Regen kräftiger, damit Boden und Einheiten lesbar bleiben. Lokale Nebelbänke liegen über Lysa und den Mangrovengewässern. Der Nebel der Karte beeinflusst die Darstellung. Die spielmechanische Sichtweite verwendet weiterhin Tageszeit und Regenstärke.
- **Themenkarten:** `--map=42` öffnet die Mangrovenküste mit Stelzwurzeln und Tideufern. `--map=43` öffnet die Basaltinsel mit Krater, glühendem Lavasee und aufsteigendem Rauch. Der Krater ist für Bodeneinheiten gesperrt.

## Grafik und Technik

**Optionale C++-Erweiterung für Bewegung und Zielsuche unter Windows x64.** Im Projektordner mit installiertem Godot 4.7 und den Visual Studio Build Tools 2022 (Desktopentwicklung mit C++) einmal `native\build.cmd` ausführen. Bei anderem Dateinamen den vollständigen Pfad zur Godot-Konsolenversion als erstes Argument übergeben. Der Build erzeugt die Schnittstelle mit dem lokalen Godot und legt `native/search.dll` ab. Nach Änderungen in `native/` oder einem Wechsel der Godot-Version bei geschlossenem Spiel neu bauen. Die DLL ist ein lokales Build-Ergebnis. Ohne sie verwendet das Spiel die Skriptvarianten. Mit `--script-motion` und `--script-search` lassen sich Bewegung und Zielsuche unabhängig auf ihre Skriptvariante umstellen, mit `--script-tick` der Takt der Fußeinheiten, mit `--script-index` das Raster, mit `--script-crowd` die Fernmodelle und mit `--script-run` der gemeinsame Takt aller Einheiten.

Im [Grafikvergleich der drei Parteien](docs/grafik-gefechte.md) zeigen animierte Aufnahmen aus dem Spiel, wie die Hauptquartiere einstürzen. Die Nahaufnahmen zeigen auch die neuen Fahrzeugseiten, Laufrollen und ausglühenden Wracks.

Der [Bildvergleich zur Infanterie](docs/frontlinie.md) zeigt die lockere Aufstellung, Trefferreaktionen und Wrackbrände. Bei höchstens 35 % Lebenspunkten zeigen Soldaten eine Schonhaltung. Sie erholen sich sichtbar, sobald ihre Lebenspunkte wieder über der Schwelle liegen. Auch bei länger brennenden Fahrzeugen gilt die Deckung weiterhin zehn Sekunden.

Bei schwerer Verwundung können Sanitäter oder freie Schützen Kameraden aus der Schusslinie ziehen. [Bergung, flüchtende Besatzungen und Schutzreaktionen](docs/gefechtsreaktionen.md) zeigen die Regeln und denselben Schauplatz vor und nach der Änderung.

An den Panzern aller drei Parteien lässt sich der Schaden jetzt auch am Laufwerk ablesen. Unter 50 % Lebenspunkten verzieht sich die Kette, unter 25 % hängt sie auf der getroffenen Seite herab. [Neun Vorher-Nachher-Vergleiche](docs/panzer_infanterie.md) zeigen die Panzer, ihre Gebrauchsspuren und die neuen Körperproportionen der Infanterie.

Beim Koloss feuern beide Rohre nacheinander mit eigenem Rückstoß. [Zwölf Bildpaare der sechs Panzer](docs/panzertuerme.md) zeigen die Geschütze, die Aufbauten auf dem Turm und die Motorbereiche von Westbund, Roter Allianz und Schattenfront.

Panzer sammeln je nach Fahrstrecke und Gelände Staub, Schlamm und Schnee. Regen spült losen Staub ab, angetrocknete Erde bleibt zurück. Lüfter und Kühllamellen reagieren auf die Fahrt, die Geschütze richten sich in der Höhe aus. [Drei bewegte Nahaufnahmen und 15 Bildpaare](docs/fahrspuren.md) zeigen die Unterschiede bei allen drei Parteien.

Jede Laufrolle federt einzeln über Bodenwellen. Die Ketten folgen dem Gelände und werfen auf nasser Erde Schlamm auf. [Drei Vergleichsfahrten und sechs Bildpaare](docs/fahrwerk.md) zeigen das Fahrwerk vor und nach dem Umbau.

Auf weichem Boden sinken die sechs Panzer unterschiedlich tief ein. Liegt nur eine Kette auf der Straße, neigt sich die Wanne zur weichen Seite. Im Gelände bleiben zwei Kettenspuren mit niedergedrückten Halmen zurück, auch nach dem Laden. [Fahrten aller drei Parteien vor und nach dem Umbau](docs/kettenspuren.md) zeigen das Profil und die Spuren eine Minute später.

Im Schlamm graben die Ketten jetzt [bis zu 30 cm tiefe Furchen](docs/spurrillen.md). Bei Regen sammelt sich darin Wasser. Wer in der Spur folgt, verliert Tempo und verdrängt das Wasser. Auch ein Lkw kann sich zur tieferen Seite neigen.

Öffnet eine Kette den Rand einer Pfütze, kann das Wasser durch die Rille in eine tiefere Mulde ablaufen. Ketten und Räder werfen dabei Wasser zur Seite. [Abfluss am Hang und Fahrt durch die Gischt im Bildvergleich](docs/wasserphysik.md).

Flussabwärts gewinnen Schiffe Tempo. Auf dem See folgen kleine Boote den Wellen stärker als große Schiffe. In Kurven bleibt die alte Fahrspur noch im Wasser, während sich am Bug zwei neue Wellenkämme bilden. [Drei animierte Vergleiche](docs/gewaesser.md) zeigen die Strömung, das Kielwasser und einen Einschlag neben einer Fregatte.

An steilen Ufern zeichnen sich feuchte Felsplatten und Sedimentschichten ab. Treffer lösen Geröll, das am Hang abprallt oder ins Wasser fällt. [Fünf Bildpaare von Zwei Furten, Wolfsfjord und Rote Mesas](docs/felsufer.md) zeigen die neuen Ufer und einen Steinschlag.

Böen streifen über die Baumkronen, biegen das Unterholz und kräuseln das Wasser. Morgens sammeln sich Nebelbänke an bewaldeten Ufern. Bei schweren Gebäudetreffern brechen ganze Wandfelder aus der Fassade. [Sechs Vorher-Nachher-Vergleiche und zwei Animationen](docs/landschaft.md) zeigen die Änderungen im Spiel.

Gebirgskämme laufen über den Kartenrand hinaus. Schnee sammelt sich auf Felsbändern, Geröll geht am Hangfuß in Gras über. In den Roten Mesas treten rötliche Schichten hervor, auf der Basaltinsel leuchtet die Kraterwand im Schein der Lava. [Sechs Bildpaare und die Wegprüfung aller 61 Karten](docs/berge.md) zeigen den Umbau.

Unter Bäumen liegen Zweige und Laub zwischen moosigen Wurzeln. Wo Wasser aus Felsrinnen austritt, sammeln sich kleine Steine. Feldwege mit zwei ausgefahrenen Spuren verbinden Lager und Startplätze. Sie dienen der Orientierung und lassen das Fahrtempo unverändert. [Sechs Vorher/Nachher-Vergleiche](docs/boden.md) zeigen Waldboden, Geröll, Felsrücken und Straßen aus der Nähe und aus der Spielperspektive.

Beim Anfahren hebt sich der Bug, beim Bremsen taucht er ein. In Kurven neigt sich die Wanne nach außen. Der Rückstoß folgt der Richtung des Geschützes. [Drei Fahrten mit Schuss und sechs Bremsmanöver im Vergleich](docs/panzerwannen.md) zeigen, wie unterschiedlich die Panzer der drei Parteien darauf reagieren.

Treffer hinterlassen Dellen und abgeplatzten Lack. Die Seitenschürzen verbiegen sich an der getroffenen Stelle, ein Treffer auf die Turmfront kann die Zieloptik zertrümmern. [Zwölf Bildpaare aller sechs Panzer](docs/panzerschaeden.md) zeigen dieselbe Trefferfolge vor und nach dem Umbau.

Beim Abschuss reißen einzelne Platten und ein Stück der Kette auf der getroffenen Seite ab. Wenn die Munition nachzündet, kann beim Bären und beim Koloss sogar der Turm aus dem Drehkranz fliegen. [Drei animierte Vergleiche und alle sechs Panzerwracks](docs/panzerwracks.md) zeigen den Ablauf vor und nach dem Umbau.

Der [Vorher-nachher-Vergleich mit 96 Soldaten](docs/grafik-schlachtfeld.md) zeigt die Infanterie der drei Parteien, Waldboden und Bewuchs sowie dasselbe Gefecht bei Tag und in der Dämmerung. Dichte Gefechte wirbeln Staub auf und Druckwellen drücken das Gras nieder.

Nach dem Gefecht bleiben Krater, Brandflächen, umgestürzte Bäume und gebrochene Holzzäune bis zum Ende der Partie erhalten, auch nach dem Laden. [Drei animierte Vergleiche und die Schauplätze eine Minute später](docs/schlachtfeldspuren.md) zeigen, wie sich das Gelände verändert.

Panzer fahren durch Einschlagkrater. Die Steigung unter beiden Ketten bestimmt ihr Tempo, die Auflage der Laufrollen bestimmt die Neigung der Wanne. Schützen und Panzerjäger suchen unter Feuer erreichbare Mulden. Deckt der Rand die Schussrichtung ab, sinkt der Schaden durch Gewehr- und MG-Feuer vom Boden um 28 %. [Kraterfahrten und Deckung im Vorher-Nachher-Vergleich](docs/kraterphysik.md).

Der [Belastungstest mit 200 und 400 Soldaten](docs/grosse-gefechte.md) trennt die Bildrate der Übersicht vom laufenden Gefecht. Bei vielen sichtbaren Figuren und niedriger Bildrate reduziert das Spiel vorübergehend die Grafikdetails der Übersicht. Beim Heranzoomen kehrt die vorherige Qualität zurück. Die Bedienoberfläche behält ihre volle Auflösung.

- **Rendering:** Forward+ mit SSAO, SSIL, Glow, ACES-Tonemapping, Volumennebel, 4-stufige Sonnenschatten.
- **Gelände:** prozedural aus Rauschfeldern (Seen, Grate, Täler), Begehbarkeitsraster und Erreichbarkeitsprüfung; Material mit Gras, Erde, Fels, Sand und fraktionsspezifischen Basisböden (Betonplatten, Risse und Öl, festgefahrene Erde).
- **Vegetation:** Wind-animiertes Gras in Kacheln mit Sichtweiten-Ausblendung, Blumen, Büsche, Schilf, Nadel- und Laubbäume, verformte Felsen mit Moos. Gras verschwindet unter Gebäuden.
- **Vegetationszonen:** Wiese, trockene Steppe (hohes strohgelbes Gras), Heide und Moor (niedrig, rötlich, violette Blüten), Waldboden (dunkles Moos) und Fels und Geröll. Die Zonen gehen weich ineinander über, färben den Boden im Shader und steuern Dichte, Wuchshöhe, Farbe, Blumen und Büsche. Das Gras besteht aus dünnen, dicht stehenden Halmen in drei Wuchshöhen.
- **Wasser:** Tiefenfarbe, Lichtbrechung, Uferschaum, Wellen.
- **Tiere:** Hirschherden grasen und fliehen vor Einheiten und Gefechten; Vogelschwärme kreisen und fliegen bei Lärm auf.
- **Material-Shader:** `shaders/hardsurface.gdshader` projiziert Tarnmuster, Blechfugen, Nieten, Rost, Schmutz und Mikro-Normalen im Objektraum; jede Fraktion hat eigene Parameter.
- **Oberflächen:** jede Fraktion hat eine eigene, im Code erzeugte Oberfläche: Westbund Milchglas mit Cyan-Leuchtrand, Rote Allianz gebürstetes Metall mit Nieten und Messing, Schattenfront Holzbretter mit Nägeln und Leinenflicken mit Nähten; eigene Schrift, Emblem, Minikartenrahmen und Wortschatz (Mittel / Volkskasse / Beute usw.).
- **Effekte:** Flammen aus einer prozeduralen Flammentextur (Turbulenz, Funken, Rauch, flackerndes Licht), Explosionen, Leuchtspuren, Laser, Rauchsäulen, Einschlagkrater (Decals).
- **Kleine Details:** Fahrzeuge tragen fraktionstypische Anbauteile (Westbund Leuchtstreifen und Schildemitter, Rote Allianz Reaktivpanzerung, Kanister und Sowjetstern, Schattenfront Schrottplatten, Ersatzreifen und Lumpenfahne), Antenne mit Teamwimpel und Scheinwerfer; Anbauteile werden je Fahrzeug zu einem Netz gebündelt. Rückstoss wirkt nur im Rohr, Ketten wirbeln Staub auf, Schilde blitzen beim Treffer cyan auf, Anlagen haben Blinklichter, Fässer, Gabelstapler und Fahnen (abschaltbar mit `--nofit` / `--nolife`).
- **KI:** Basisbau nach Fraktions-Bauordnung, Wirtschaft, gewichtete Produktion, Angriffswellen, Verteidigung, Generalsfähigkeiten, Superwaffen. Drei Schwierigkeitsstufen.
- **Wegfindung:** A* auf einem 2-m-Raster mit Sichtlinienglättung, Trennkräften und Festsitz-Erkennung.
- **Leistung:** 40 bis 60 FPS in einem Drei-Fraktionen-Gefecht mit rund 140 Einheiten (Entwicklungsrechner).

---

## Eigene Modelle und Blender-Werkzeuge

Das Spiel lädt `.glb`-Dateien aus `models/units/` und `models/buildings/`, wenn sie vorhanden sind; sonst werden die im Code zusammengesetzten Modelle verwendet. Namen: `<fraktion>_<modell>.glb` (z. B. `west_tank.glb`) oder `<modell>.glb`.

**Konventionen im Modell:** Vorwärts = +Z (Blender: −Y), 1 Einheit = 1 m, Ursprung am Boden. Objekte mit den Namen `Turret` (dreht sich), `Muzzle` (Mündung), `Rotor`, `TailRotor`, `Spin` werden vom Spiel angesteuert. Materialien mit „Team“ im Namen erhalten das Tarnmuster der Fraktion.

**Vorhandene Blender-Modelle** (erzeugt per Skript):

| Skript | Ergebnis |
|---|---|
| `tools/blender/make_tank.py` | Kampfpanzer mit drehbarem Turm, gebackene PBR-Texturen |
| `tools/blender/export_falke_game.py` | Westbund-Falke aus `models/source/west_falke.blend` als GLB für Godot |
| `tools/blender/make_soldier.py` | Soldaten (Infanterist, Panzerjäger, Arbeiter) je Fraktion, Rig und Animationen Idle/Walk/Shoot/Die |
| `tools/blender/make_west_hq.py`, `make_red_hq.py`, `make_shadow_hq.py` | Hauptquartiere |
| `tools/blender/make_factories.py <west\|red\|shadow>` | Fabriken |
| `tools/blender/make_barracks.py <west\|red\|shadow>` | Kasernen |
| `tools/blender/make_power.py <west\|red\|shadow>` | Kraftwerke (Fusionsreaktor, Kohlekraftwerk, Generatorenschuppen) |
| `tools/blender/make_supply.py <west\|red\|shadow>` | Nachschubgebäude (Logistikzentrum, Versorgungsdepot, Umschlagplatz) |
| `tools/blender/make_defense.py <west\|red\|shadow>` | Abwehr mit drehbarem Aufbau (Patriot, Gatling-Bunker, Stinger) |
| `tools/blender/make_tech.py <west\|red\|shadow>` | Forschung (Kuppellabor, Propagandazentrum, Schwarzmarkt) |
| `tools/blender/make_airfield.py <west\|red\|shadow>` | Flugfelder |
| `tools/blender/make_super.py <west\|red\|shadow>` | Superwaffen (Orbitalkanone, Atomsilo, Giftraketen-Silo) |
| `tools/blender/make_vehicles.py <modell>` | Lkw, Flak, Artillerie, Raketenwerfer, Scud-Träger, Koloss, Hubschrauber, Jäger (Turm, Rohr, Rotor als eigene Teile) |
| `tools/blender/make_ships.py <modell>` | Korvette, Kreuzer, Kanonenboot, Schlachtkreuzer, Kutter, Fregatte, Raketen-Schnellboot (Rot), Jetski-Räuber (Schatten), Oktober-U-Boot (Rot), Schmuggler-Tauchboot (Schatten), Atlas-Flugzeugträger (West) (gelofteter Rumpf, Turm/Rohr/Radar als eigene Teile; Flaggen, Besatzung, Rauch setzt `ships.gd:dress_custom` zur Laufzeit) |
| `tools/blender/make_docks.py <fraktion>` | Marinewerft, Schiffswerft, Schmugglerhafen (Halle, 9 m Steg mit Pfählen und Fendern, Kran bzw. Radar als drehendes Teil `Spin`) |
| `tools/blender/make_trucks.py <fraktion>` | Nachschub-Lkw je Fraktion: Kofferlaster (West), Armeelaster mit Plane (Rot), Schrott-Pickup (Schatten) |
| `tools/blender/sf_bld.py` | gemeinsame Bausteine der Gebäudeskripte (Materialien, Fenster, bewegliche Teile) |
| `tools/blender/sf_common.py` | Gemeinsame Bausteine: Grundkörper mit Fasen, Booleans, UV, Verschleiß-Shader, Backen von Farbe, Rauheit und Normalen, Export |
| `tools/blender/sf_patterns.py` | Materialmuster der Gebäude beim Backen, je nach Materialname: Backstein, Schalbeton mit Ankerlöchern, Stehfalzdach, Wellblech, Container, Bretter, Plane, Sandsäcke, Paneele mit Nieten, Bitumen, Dachbahn. Dazu Kontaktschatten, Sockelschmutz, Dachstaub und gerundete Kanten in der Normalkarte |
| `tools/blender/sf_detail.py` | Automatischer Detail-Durchgang je Baukörper: Sockel, Attika, Fensterstürze mit Rahmen und Sprossen, Fallrohre, Steigleitern, Rohrleitungen, Lüftungsgitter, Schaltkästen, Leuchten und Dachaufbauten, je nach Fraktion verschieden |
| `tools/blender/sf_raydetail.py` | Detail-Durchgang für Rundbauten (Kapseln, Hangarbögen, Türme, Kuppeln): Strahlen tasten die Oberfläche ab, Gitter, Leuchten, Kameras, Leuchtbänder und Schaltkästen sitzen bündig auf gekrümmten Wänden, Dachgeräte auf Montagerahmen |

**Modelle neu erzeugen**

```
blender -b -P tools/blender/make_barracks.py -- <projektordner> west
```

Die Quelldateien (`.blend`) und Texturen liegen in `models/source/`; der Ordner ist per `.gdignore` vom Godot-Import ausgenommen.

**Gebäudeproben:** `SF_TEX` legt die Texturgröße fest, `SF_SAMPLES` die Backproben. Für schnelle Proben genügen `SF_TEX=1024 SF_SAMPLES=8`. Die Endfassung backt mit 2048 und 16. `SF_NODETAIL=1` schaltet den Detail-Durchgang ab. Die Gebäudetexturen in `models/buildings/` importiert Godot VRAM-komprimiert (S3TC/BC, Normalkarten als BC5). Das sind rund 2,7 statt 21 MB je 2048er Karte. Die automatische Erkennung greift nur im Editor, deshalb steht `compress/mode=2` fest in den `.import`-Dateien.

Alle übrigen Gebäude, Fahrzeuge und Flugzeuge entstehen noch im Code (`scripts/models.gd`, `scripts/arch.gd`, `scripts/arch_detail.gd`).

---

## Projektstruktur

```
project.godot            Godot-Projekt (Autoloads: Defs, Game)
scenes/main.tscn         Einstiegsszene
scripts/
  defs.gd                Alle Werte: Fraktionen, Einheiten, Gebäude, Fähigkeiten
  game.gd                Spielzustand, Wegfindung, Schaden, Nebel des Krieges, Sieg
  main.gd                Aufbau von Welt, Licht und Matches, Testschalter
  terrain.gd             Gelände, Wasser, Begehbarkeit
  vegetation.gd          Gras, Büsche, Bäume, Felsen
  animals.gd             Hirsche und Vögel
  unit.gd                Einheit: Bewegung, Kampf, Fraktionsfähigkeiten, Flug
  building.gd            Gebäude: Bau, Produktion, Abwehr, Superwaffe, Animationen
  weapons.gd, projectile.gd, fx.gd   Waffen, Geschosse, Effekte
  powers.gd              Generalsfähigkeiten und Superwaffen
  ai.gd                  Computergegner
  controller.gd, camera_rts.gd, hud.gd, minimap.gd   Eingabe, Kamera, Oberfläche
  audio.gd, music.gd, options_menu.gd   Stimmen und Geräusche, Musik je Spiellage, Optionen
  models.gd, arch.gd, arch_detail.gd   Modelle im Code, Fraktionsarchitektur, Detailstufe
shaders/                 Gelände, Wasser, Material, Vegetation, Felsen, Nebel
models/                  .glb-Modelle (units, buildings) und Quellen (source)
tools/blender/           Blender-Skripte für die Modelle
audio/, tools/audio/     Stimmen, Funksprüche, Geräusche, Musik (music/) und die Skripte, die sie erzeugen
tools/balance_test.ps1   Balance-Messreihe
docs/story/              Welt und drei Erzählungen
```

---

## Testschalter und Balance-Messung

Die Truppensteuerung lässt sich mit `godot --headless --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --autostart --map=41 --noevents` prüfen.
Der Test schickt vier Infanteristen und vier Panzer durch einen abgewinkelten Durchgang. Mit `--mission=c4 --missionauto` anstelle der Gefechtsargumente fahren sie über die Südbrücke an einem stehenden Panzer vorbei.

Schalter folgen auf `--` hinter dem Godot-Aufruf, z. B. `godot --path . -- --autostart --faction=red --seed=7`.

| Schalter | Wirkung |
|---|---|
| `--autostart` | Überspringt das Menü, startet mit `--faction=west\|red\|shadow` |
| `--speedtest` | Ein Panzer fährt 50 m geradeaus, Ausgabe: Zeit und Regen (Regenbremse: 10,7 s trocken, 17,3 s bei vollem Regen) |
| `--autosell=SEK` | Verkauft nach SEK Sekunden das erste eigene Gebäude (Rückbau-Animation) |
| `--fauna` | Meldet Herden, Vogelschwärme, Fischschwärme und Schwimmvögel der Karte |
| `--nossr` `--nossil` `--nossao` `--novolfog` | Schalten einzelne Bildeffekte ab (Messung) |
| `--fullfx` | Deaktiviert die automatische Grafikreduktion in großen Gefechten und das Abschalten von Spiegelungen und indirektem Licht bei dauerhaft unter 40 FPS |
| `--demo` | KI gegen KI (Zuschauer) |
| `--coastal-control` | Küstenkontrolle im lokalen Duell, z. B. `--demo --map=41 --coastal-control` |
| `--opponent=west\|red\|shadow` | Fraktion des zweiten Spielers bei einem Gegner, mit `--autostart` oder `--demo` |
| `--swap-starts --aiseed=N` | Im lokalen Duell die Startseiten tauschen und den Zufall für Messläufe festsetzen |
| `--classic-opening` | Verwendet im lokalen freien Gefecht die frühere Baureihenfolge und die früheren Produktionsvoraussetzungen für Vergleichsläufe |
| `--enemies=1..7`, `--difficulty=0..2` | Gegneranzahl und Stufe |
| `--seed=N` | Kartenseed |
| `--speed=N` | Zeitraffer |
| `--quit=SEK` | Beendet nach SEK Spielsekunden und gibt Statistik und FPS aus |
| `--shot=PFAD --shotdelay=SEK` | Screenshot nach SEK Sekunden |
| `--battlecam` | Kamera folgt dem Kampfgeschehen |
| `--basecam` | Baut eine Testbasis mit allen Gebäuden |
| `--nooutposts` | Schaltet die neutralen Anlagen ab (Vergleichsmessungen) |
| `--bldshow=west\|red\|shadow` | Stellt alle Gebäude einer Fraktion fertig gebaut auf freie, trockene, ebene Plätze rund um die Basis. `--bldroles=hq,power,…` wählt Rollen aus, `--camdist=`, `--pitch=GRAD` und `--yaw=GRAD` richten die Kamera aus, `--bldfocus=ROLLE` zielt auf ein Gebäude. `--bldhurt=SEK` setzt die Gebäude nach SEK Sekunden reihum auf 60/40/15 % Leben oder zerstört sie (Ruß, Feuer, Einsturz, Trümmer) |
| `--showcase=tank\|inf\|jet\|bomber…` | Stellt Einheiten zum Begutachten auf (`--camdist=` für den Abstand) |
| `--firetest=GRÖSSE` | Einzelnes Feuer vor der Kamera |
| `--animalcam` | Kamera auf eine Hirschherde |
| `--musictest` | Mit `--autostart`: prüft alle 31 Musikstücke, setzt Angreifer neben die eigene Basis und meldet in der Konsole den Wechsel Aufbau → Gefecht → Aufbau samt Pegel des Musik-Busses. Danach feuert es eine Superwaffe ab und löst die drei Arten von Wendepunkten aus. Endet mit „MUSIKTEST bestanden“ (Rückgabewert 0) |
| `--uitest` | Startet ein Gefecht mit Spielfenster und prüft den Basisbau und die Truppensteuerung über simulierte Mausklicks (`--nowarp`: lässt den Mauszeiger unbewegt) |
| `--verbose` | Meldet u.a. jede KI-Generalsfähigkeit und jeden Beutezug der Plänkler mit Zeit und Ziel |
| `--duel="A*n/B*m,…"` | Gefechtsmessung ohne KI auf freiem Feld, z. B. `shadow_bike*6/shadow_tech*4`; mehrere Truppen je Seite mit `+`. Ausgabe je Paarung: Sieger, Dauer, Überlebende, verlorener Wert, Wirkungsgrad, FPS. `--duelcam=ABSTAND --duelyaw=GRAD` lässt die Kamera Seite A folgen, `--duelshot=NAME` speichert Bilder nach 1,5/4/7 s, `--duelselect` wählt dabei Seite A aus (Auswahlringe), `--duelhouse` lässt Seite A im nächsten Haus starten, `--duelup=0:west_up_vest,1:red_up_ammo` gibt Seite A (0) oder B (1) Upgrades |
| `--host[=PORT]`, `--join=ADRESSE[:PORT]` | Mehrspieler ohne Lobby: Host wartet auf einen Gast, dann starten beide. `--netplayers=2..8` Menschen, `--netbots=N` zusätzliche KI-Plätze, `--netai` lässt die KIs alle Seiten spielen (Dauertest), `--netsurrender=SEK` lässt den letzten Menschen aufgeben, `--netscript` setzt echte Spielerbefehle nach festem Ablauf ab, `--netlog` gibt die Prüfsummen aus, `--netdump` schreibt den Zustand jedes Objekts nach `user://netdump_*` |
| `--replay[=DATEI]` | Spielt eine Wiederholung ab (ohne Angabe die neueste), `--replayspeed=1..8`. Endet mit Code 0, wenn der Verlauf dem Original entspricht |
| `--lobby[=host\|join:ADRESSE]` | Öffnet die Mehrspieler-Lobby; `host` eröffnet und startet, sobald ein Gast da ist (`host3` bis `host8` für drei bis acht Menschen), `join:` tritt bei |
| `--iconbake[=ID,ID]` | Rendert die Symbole des Baurasters aus den Spielmodellen neu (alle oder nur die genannten Kennungen) |

**Balance-Messreihe:** `tools/balance_test.ps1` simuliert KI-Gefechte ohne Fenster, rotiert Fraktionen und Startpositionen über mehrere Karten und fasst Überlebensquote, Abschüsse, Verluste und Skriptfehler je Fraktion zusammen:

```
powershell -File tools/balance_test.ps1 -Godot <pfad\zu\godot_console.exe> -Seeds "7,31,55" -Quit 650 -Out ergebnis.txt
```

---

## Stand und bekannte Lücken

**Spielbar:** Gefechte gegen KI und Zuschauermodus mit drei Fraktionen, Basisbau, Rohstoffwirtschaft, Land-, Luft- und Seeeinheiten, Generalsfähigkeiten und Superwaffen. Verfügbar sind 43 Gefechtskarten sowie ein Dialog für eigene Karten. Viele Einheiten und Gebäude haben eigene Blender-Modelle. Die [Modellübersicht](#eigene-modelle-und-blender-werkzeuge) listet die vorhandenen Exporte und die Modellskripte.

**Offen:**

- **Balance:** Der [Fünf-Minuten-Vergleich der Schattenfront](docs/schattenfront-auftakt.md) prüft den ersten Überfall. Der [Mittelspiel-Vergleich](docs/schattenfront-mittelspiel.md) verfolgt Expansion, Fahrzeugbau und Folgeangriffe auf denselben drei Karten bis zur Entscheidung oder bis Minute 15.
- Mira, Funke und Asha tragen im Gefecht und in ihren Kampagneneinsätzen eigene Ausrüstung. Ausgebildet in der Kaserne kann Mira einen Gegner direkt treffen oder ein Fahrzeug für ihren Verband markieren. Funke legt eine Sprengladung oder repariert einen eigenen oder verbündeten Panzer. Asha bewegt eine Besatzung zum Seitenwechsel oder leitet Credits aus einem gegnerischen Nachschubgebäude um. [Die drei Helden im Bild](docs/review/heldenmodelle.jpg)
- **Upgrades:** Im Vergleich über je 24 KI-Partien stieg das Überleben des Westbunds mit Upgrades von 10 auf 15, Rot von 9 auf 11, Schattenfront sank von 11 auf 10. Die Streuung ist groß, abgestimmt wurde daraus noch nichts. Mit acht Fähigkeiten und acht Upgrades blieb die Reihenfolge über je neun Partien gleich: Westbund vorn, Schattenfront hinten ([Messung](docs/upgrade-balance.md)).
- **Truppentransporter:** Wirkung auf die Balance zwischen den Fraktionen noch nicht gemessen.
- **Fraktionen:** In KI-Duellen liegen die Fraktionen nach der [letzten Abstimmung](docs/fraktionen-balance.md) näher beieinander (16, 21 und 13 Siege statt 25, 15 und 12). Offen sind der Vorsprung des Westbunds in Dreierpartien, seine Schwäche gegen Rot auf der Goldbucht und Partien zwischen Menschen.
- **Einnehmen:** Wirkung auf die Balance noch nicht gemessen. Die KI nutzt es selten: ein Gebäude in drei Partien.
- **Häuser:** Wirkung des Besetzens und Zerstörens auf Balance und Kampagne noch nicht gemessen.
- **Kampagne.** 21 Kapitel in drei Feldzügen. Der [Spielbericht](docs/kampagnen-spieltest.md) dokumentiert die automatisierten Durchläufe aller 21 Kapitel mit regulären Spielbefehlen, die Missionszeiten und die Änderungen an den Aufträgen. Den Stand nach dem Ausbau der elf Kapitel und die offenen Vergleichspunkte beschreibt der [Vergleich mit Generäle](docs/vergleich-generals.md).
- **Musik.** Die drei Fraktionen haben eigene Stücke für Aufbau, Gefecht, Superwaffen und Wendepunkte in Missionen. Angriffsankündigungen in der Kampagne und abgefeuerte Superwaffen lösen die Gefechtsmusik aus. Während gesprochenen Missionsfunks sinkt der Musikpegel um 7 dB. Chor und Blechbläser bilden einzelne Sänger und Spieler nach, bleiben aber synthetisch; der Chor singt Silben ohne Text. Abgestimmt sind sie nach Spektrum und Pegel, ein Hörvergleich mit echten Aufnahmen steht aus.
- **Mehrspieler.** Zwei bis acht Plätze im lokalen Netz, feste Teams, KI-Mitspieler und -Gegner, öffentlicher Gefechtschat und Mehrspieler-Wiederholungen. Internetvermittlung ist offen.
- **Spielertest:** Vorbereitet, aber noch nicht durchgeführt. Das Spiel schreibt zu jeder eigenen Partie einen Bericht und fragt unter **Rückmeldung …** nach dem Eindruck. Ablauf, Einladung und Auswertung stehen in [docs/spielertest.md](docs/spielertest.md).
- **Plattformen:** nur unter Windows 11 getestet.

---

*Alle Inhalte (Code, Modelle, Texte) sind Eigenentwicklungen. Das Spiel ist von Echtzeitstrategie-Klassikern inspiriert, verwendet aber keine fremden Namen, Marken oder Assets.*
