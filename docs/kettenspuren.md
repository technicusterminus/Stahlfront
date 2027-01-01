# Kettenspuren im Schlamm

Die drei Fahrten stammen aus Godot auf Kreuzsee mit Seed 41. Links fährt die [bisherige Version](https://github.com/technicusterminus/Stahlfront/commit/4eba6b46bfcf0d300e77b29f81acfdc579805e55), rechts die neue. Strecke, Tageszeit, Kamera und Regenstärke von 94 % sind gleich. Für beide Aufnahmen sind die Regentropfen vor der Kamera ausgeblendet. Die Standbilder zeigen die Fahrbahn nach einem Sprung der Spieluhr um eine Minute.

## Westbund · Falke

Der Falke sinkt in dieser Fahrt **17,6 cm** ein. Zwischen den Ketten bleibt ein Streifen Gras stehen. Nach einer Minute ist der frische Abrieb verflogen, das Profil bleibt im Boden.

| Vorher | Nachher |
| --- | --- |
| ![Falke auf nassem Gras](review/kette_west_tank_vorher.webp) | ![Falke drückt zwei Spuren in die Wiese](review/kette_west_tank_nachher.webp) |
| ![Alte Fahrbahn nach einer Minute](review/kette_west_tank_vorher.png) | ![Greifstege und aufgeworfene Ränder nach einer Minute](review/kette_west_tank_nachher.png) |

## Rote Allianz · Koloss

Der Koloss sinkt **23,5 cm** ein. In der Seitenansicht lässt sich die Unterkante der Laufrollen mit dem Gras vergleichen. Die breiten Ketten hinterlassen entsprechend breite Abdrücke.

| Vorher | Nachher |
| --- | --- |
| ![Koloss auf Höhe der Grasnarbe](review/kette_red_heavy_vorher.webp) | ![Koloss mit eingesunkenem Laufwerk](review/kette_red_heavy_nachher.webp) |
| ![Alte Fahrbahn nach einer Minute](review/kette_red_heavy_vorher.png) | ![Breite Spuren nach einer Minute](review/kette_red_heavy_nachher.png) |

## Schattenfront · Skorpion

Der Skorpion sinkt **12,3 cm** ein. In der Kurve legt die äußere Kette mehr Strecke zurück. Die Abdrücke beider Seiten folgen der tatsächlichen Bewegung der hinteren Laufrollen.

| Vorher | Nachher |
| --- | --- |
| ![Skorpion vor dem Umbau](review/kette_shadow_tank_vorher.webp) | ![Skorpion in der Kurve](review/kette_shadow_tank_nachher.webp) |
| ![Alte Fahrbahn nach einer Minute](review/kette_shadow_tank_vorher.png) | ![Gebogene Spuren nach einer Minute](review/kette_shadow_tank_nachher.png) |

## Fahrverhalten

Die folgende Messreihe verwendet eine ebene Teststrecke und eine Sollgeschwindigkeit von 4 m/s. Sie prüft nacheinander trockene Erde, volle Nässe, Sumpf ohne Regen und nasse Straße. Die Werte für die Fahrzeugklassen sind Spielparameter. In der Regenphase dieser Messung wird das Fahrwerk unabhängig von der allgemeinen Wetterbremse angesteuert.

| Modell | Volle Nässe | Sumpf | Tempo im Sumpf | Straße |
| --- | ---: | ---: | ---: | ---: |
| Falke | 18 cm | 9,7 cm | 3,72 m/s | 0 cm |
| Bastion | 16,5 cm | 8,9 cm | 3,74 m/s | 0 cm |
| Bär | 18 cm | 9,7 cm | 3,72 m/s | 0 cm |
| Koloss | 24 cm | 13,0 cm | 3,63 m/s | 0 cm |
| Drache | 19,5 cm | 10,6 cm | 3,70 m/s | 0 cm |
| Skorpion | 12,5 cm | 6,8 cm | 3,80 m/s | 0 cm |

- Unter jeder Kette wird der Boden vorne und hinten geprüft. Regen, Ufernähe und Sumpf beeinflussen die Setzung. Schnee, befestigte Straßen und Wasser zählen nicht als Schlamm. Beim Wechsel auf festen Boden richtet sich die Wanne wieder auf.
- Die Wanne und die einzelnen Federn reagieren auf die Einsinktiefe. In feuchtem Gelände steigt der Rollwiderstand. Die reguläre Regenbremse wird dabei angerechnet.
- Das Profil und die seitlichen Erdwülste entstehen als Relief im Geländematerial. Die Abdrücke verändern die Vegetation, lassen das Höhenraster der [Krater](kraterphysik.md) aber unverändert. Spätere Fahrzeuge sinken entsprechend der Bodenfeuchte ein. Wiederholte Überfahrten graben keine immer tieferen Gräben.
- Nur sichtbare, intakte Ketten zeichnen Spuren. Dadurch werden verdeckte Gegner nicht verraten. Die Fahrphysik läuft unabhängig von der Kamera weiter. Auf Straßen bleibt nur kurz sichtbarer Abrieb.
- Der Spielstand enthält die betroffenen Geländeabschnitte und den Bodenkontakt der Panzer. Spielstände aus früheren Versionen starten ohne Kettenspuren.

## Prüfungen wiederholen

```powershell
./tools/godot_still.ps1 -Skript res://tools/rut_views.gd -Argumente "--seed=41 --prefix=spur_" -Log "$PWD/.godot/spur-bilder.log" -Sekunden 300 -Bildrate 20
./tools/godot_still.ps1 -Skript res://tools/rut_check.gd -Argumente "--seed=41 --verify-motion" -Log "$PWD/.godot/spur-test.log" -Sekunden 300 -Bildrate 60
./tools/godot_still.ps1 -Skript res://tools/scar_check.gd -Argumente "--seed=41 --autostart --noevents" -Log "$PWD/.godot/spur-laden.log" -Sekunden 300 -Bildrate 60
```

Der Bewegungsvergleich benötigt die C++-Erweiterung. Der Test prüft auch eine gerissene Kette, einseitig befestigten Untergrund, den Kriegsnebel, den Zeitsprung um eine Stunde sowie 500 Überfahrten derselben Kachelgrenze bei drei Kartengrößen. Der Speichertest lädt eine echte Spieldatei aus dem Testverzeichnis neu und vergleicht die Spuren bytegenau.
