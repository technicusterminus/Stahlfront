# Panzerfahrten und Infanteriedeckung im Krater

Derselbe Einschlag auf Kreuzsee mit Seed 41. Die linke Seite zeigt [die vorherige Version](https://github.com/technicusterminus/Stahlfront/commit/dd24d8795f1e283b41f371e664455e69114373c0), die rechte die neue Kraterphysik. Die Aufnahmen stammen aus Godot. Die Kamera folgt den Panzern auf gleicher Höhe. Sie starten mit derselben Sollgeschwindigkeit und erreichen den Rand je nach Steigung zu unterschiedlichen Zeitpunkten.

## Westbund · Falke

Beim Herausfahren hebt sich der Bug. Die vorderen Laufrollen erreichen den Rand, während das Heck noch tiefer in der Mulde liegt.

| Vorher | Nachher |
| --- | --- |
| ![Falke auf unveränderter Fahrhöhe](review/krater_west_tank_vorher.webp) | ![Falke durchfährt die Mulde](review/krater_west_tank_nachher.webp) |
| ![Falke bisher](review/krater_west_tank_vorher.png) | ![Falke beim Anstieg](review/krater_west_tank_nachher.png) |

## Rote Allianz · Koloss

Die Nahaufnahme zeigt das Laufwerk. Die weit auseinanderliegenden Ketten tragen den Koloss auf beiden Seiten des Trichters. Die Wanne senkt sich bei einer mittigen Durchfahrt nur wenig.

| Vorher | Nachher |
| --- | --- |
| ![Koloss bisher](review/krater_red_heavy_vorher.webp) | ![Rollen und Ketten folgen dem Rand](review/krater_red_heavy_nachher.webp) |
| ![Koloss auf geraden Ketten](review/krater_red_heavy_vorher.png) | ![Koloss mit einzeln gefederten Rollen](review/krater_red_heavy_nachher.png) |

## Schattenfront · Skorpion

Das schmalere Fahrzeug fährt tiefer in denselben Trichter. Bei seitlich versetzter Einfahrt belastet es die beiden Ketten unterschiedlich.

| Vorher | Nachher |
| --- | --- |
| ![Skorpion bisher](review/krater_shadow_tank_vorher.webp) | ![Skorpion fährt durch den Trichter](review/krater_shadow_tank_nachher.webp) |
| ![Skorpion auf unveränderter Höhe](review/krater_shadow_tank_vorher.png) | ![Skorpion bei der Durchfahrt](review/krater_shadow_tank_nachher.png) |

## Infanterie unter Beschuss

Der erste Treffer löst die Deckungssuche aus. Der Schütze rechts am Rand läuft in die Mulde und geht in die Hocke. Die beiden nächsten Gewehrtreffer kosten je **4,32 statt 6 Lebenspunkte**.

| Vorher | Nachher |
| --- | --- |
| ![Der Schütze bleibt am Kraterrand](review/krater_shadow_inf_vorher.webp) | ![Der Schütze nutzt die Deckung](review/krater_shadow_inf_nachher.webp) |
| ![Ungeschützter Schütze](review/krater_shadow_inf_vorher.png) | ![Schütze hinter dem Rand](review/krater_shadow_inf_nachher.png) |

Schützen und Panzerjäger aller drei Parteien suchen im Umkreis von 4,5 m nach freien, erreichbaren Stellen. Sie beachten den Wachbereich und halten Abstand zu Plätzen, die Kameraden bereits ansteuern. Ein Marschbefehl hat Vorrang.

Für den Schutz muss die Einheit mindestens 20 cm in der Vertiefung stehen. Der Rand muss in Richtung des Schützen mindestens 26 cm über der um den Schusswinkel korrigierten Bodenlinie liegen. Hohe Schusspositionen und Gegner im selben Trichter können den Schutz umgehen. Der bestehende Deckungsbonus von 28 % gilt einmal pro Treffer für Gewehre und MGs von Bodeneinheiten. Gegen Artillerie gibt es keinen Kraterbonus.

## Messfahrt

Alle sechs Modelle starteten mit einer Sollgeschwindigkeit von 3,75 m/s. Die Tabelle zeigt das gemessene Minimum und die größte Absenkung des Fahrzeugmodells bei der **mittigen** Überfahrt. Der zweite Test je Modell fährt schräg und seitlich versetzt durch denselben Krater. Für die Aufnahmen wurde die Spur um 66 cm versetzt.

| Panzer | Absenkung | Niedrigstes Tempo |
| --- | ---: | ---: |
| Falke | 32,0 cm | 2,10 m/s |
| Bastion | 29,8 cm | 2,11 m/s |
| Bär | 37,0 cm | 2,06 m/s |
| Drache | 36,9 cm | 2,03 m/s |
| Koloss | 1,7 cm | 2,94 m/s |
| Skorpion | 44,6 cm | 1,93 m/s |

## Simulation und Spielstände

- Der Boden sinkt im Zentrum um bis zu 58 cm ab und steigt am Rand um bis zu 18 cm an. Die Verformung wird am Wasserspiegel begrenzt. Wiederholte Treffer an derselben Stelle graben keinen endlosen Schacht.
- Vor der nächsten Gruppenbewegung werden die betroffenen Höhenpunkte für C++ und GDScript gemeinsam aktualisiert. Die Ketten folgen der Oberfläche über die einzelnen Laufrollen und ihre begrenzten Federwege. Die Wanne stützt sich auf die Auflagepunkte beider Ketten. Das Verfahren ist eine Näherung im Höhenraster.
- Auch verdeckte Treffer verändern die Fahrfläche. Sichtbare Spuren werden beim Aufklären nachgetragen. Reine Feuerstellen, optische Folgeexplosionen und Lufttreffer erzeugen keine fahrbaren Mulden.
- Die Kraterkarte und laufende Deckungsbefehle bleiben im Spielstand erhalten. Bei älteren Spielständen mit sichtbaren Kraterspuren wird die Fahrfläche daraus abgeleitet. Das Wegenetz bleibt passierbar.

## Reproduzieren

```powershell
./tools/godot_still.ps1 -Skript res://tools/crater_check.gd -Argumente "--seed=41 --verify-motion" -Log "$PWD/.godot/krater-test.log" -Sekunden 300 -Bildrate 20
./tools/godot_still.ps1 -Skript res://tools/crater_views.gd -Argumente "--seed=41 --prefix=krater_" -Log "$PWD/.godot/krater-bilder.log" -Sekunden 300 -Bildrate 20
```

Der erste Lauf prüft zwölf Überfahrten, die Federwege und sechs Deckungsläufe. Der Vergleich mit C++ benötigt die native Erweiterung. Die Videos im zweiten Lauf umfassen jeweils 72 Bilder mit drei Simulationsschritten pro Bild.
