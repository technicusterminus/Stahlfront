# Vom Waldrand bis ans Wasser

Die linke Spalte zeigt [den Stand vor dem Umbau](https://github.com/technicusterminus/Stahlfront/commit/92465a92ade370f3642efd02c43de75a5f267a0b). Kamera, Karte, Seed und Tageszeit stimmen in jedem Bildpaar überein. Alle Aufnahmen stammen aus Stahlfront unter Godot 4.7.2 mit Vulkan.

## Wälder, Unterholz und Ufer

| Vorher | Nachher |
|---|---|
| ![Wolfsfjord mit Schaum auf dem offenen Wasser](review/landschaft_fjord_vorher.png) | ![Einlaufende Brandung am bewaldeten Fjord](review/landschaft_fjord_nachher.png) |
| ![Schmale Kiefern am Wolfsfjord](review/landschaft_kiefern_vorher.png) | ![Breitere Kronen und Nadelstreu unter den Kiefern](review/landschaft_kiefern_nachher.png) |
| ![Gräser unter den Mangroven im Smaragddelta](review/landschaft_delta_vorher.png) | ![Gefaltete Blätter mit feinen Adern am Stamm](review/landschaft_delta_nachher.png) |
| ![Waldstück auf Zwei Furten](review/landschaft_furt_vorher.png) | ![Farne und Laubstreu zwischen den Stämmen](review/landschaft_furt_nachher.png) |
| ![Wiese an den Grenzkanälen](review/landschaft_steppe_vorher.png) | ![Trockene Gräser am Hang der Grenzkanäle](review/landschaft_steppe_nachher.png) |

Die Böen bewegen die Halme zuerst. Baumkronen folgen mit einer kurzen Verzögerung. Wenn es regnet, biegen sich die Pflanzen stärker, Rinde und Blätter werden dunkler. Die Wasseroberfläche reagiert auf dieselben Böen. Schaum läuft vom tieferen Wasser zum Ufer und löst sich hinter dem Wellenkamm auf.

![Wind und einsetzender Regen im Smaragddelta, 4,2 Sekunden](review/landschaft_wind.webp)

Am Morgen und bei Regen bildet sich an bewaldeten Ufern lokal Bodennebel, sofern die volumetrische Nebeldarstellung aktiv ist. Karteneigene Nebelzonen haben Vorrang. Beim Kartenaufbau folgt der Abfluss dem Gefälle. Wo Wasser zusammenläuft, zeichnen sich dunklere Rinnen ab. Am flacheren Hangfuß sammelt sich Schotter. Diese Spuren ändern weder Höhenfeld noch Wegfindung.

## Einsturz eines Hauptquartiers

| Vorher | Nachher |
|---|---|
| ![Hauptquartier der Roten Allianz im Einsturz](review/landschaft_wand_vorher.png) | ![Zwei ausgebrochene Wandfelder treffen neben der Ruine auf](review/landschaft_wand_nachher.png) |

![Einsturz in 3,6 Sekunden](review/landschaft_wand.webp)

Bei großen Gebäuden können im Nahbereich zwei Wandstücke ausbrechen. Der Westbund verwendet profilierte Bleche, die Rote Allianz bewehrte Platten und die Schattenfront Holz mit Stahlstreben. Jolt berechnet Flug und Aufprall auf dem Gelände. Der Splittereffekt aus Effekseer markiert den ersten Kontakt. Bis zu drei Einsturzstellen können gleichzeitig aktiv sein. Die Wandstücke verschwinden nach fünf Sekunden und behindern den Wiederaufbau nicht.

## Prüfungen

| Karte | Seed | Baumzellen vorher und nachher | Neue Pflanzen | Nebelbänke |
|---|---:|---:|---:|---:|
| Wolfsfjord | 4903 | 1.507 | 3.600 | 8 |
| Smaragddelta | 5505 | 1.648 | 3.600 | 8 |
| Zwei Furten | 7302 | 529 | 2.203 | 6 |
| Grenzkanäle | 4802 | 158 | 465 | 0 |

Die vier Prüfläufe verglichen die Position, Drehung und Skalierung der Bäume mit dem Ausgangsstand. Alle vier Prüfsummen blieben gleich. Unter den 9.868 neuen Pflanzen lagen keine Wurzeln auf Straßen, im Wasser oder auf zu steilen Flächen. Pro Karte gibt es höchstens 3.600 Pflanzen dieser zusätzlichen Schicht. In der Ferne verwendet sie vereinfachte Geometrie.

| Test | Ergebnis |
|---|---|
| `tools/woodland_views.gd` mit `--wood-check` | Platzierung, Kronendecke, Nebel bei Sonne und Regen sowie die Bildvergleiche auf den Karten 48, 52, 57 und 47 |
| `tools/collapse_check.gd` | 50 Einstürze mit 32 Gebäudemodellen, 436 Landungen kleiner Teile, Bauplatz und Wiederaufbau geprüft |
| `tools/collapse_views.gd` mit `--wall-check --only=_hq` bei 20 Bildern pro Sekunde | Alle sechs großen Wandstücke der drei Hauptquartiere landeten und wurden freigegeben |
| `tools/rock_check.gd` | 28 Bodenkontakte beim Steinschlag auf dem trockenen Startplateau |
| `tools/naval_check.gd` mit `--verify-motion` | 14 Schiffstypen, beide Richtungen, Fluss und See. 3.864 Bewegungsvergleiche ohne Abweichung |
| `tools/large_battle_smoke.gd` mit `--live --require-native --verify-motion` | Standardkarte und Zwei Furten mit Seed 41, je 150 Schritte. 109.250 Bewegungsvergleiche ohne Abweichung |

Die Gebäude- und Bewegungstests erzeugen ihre Einheiten selbst und laufen ohne `--autostart`. Die kurzen Gefechte prüfen die Simulation. Die fest vorgegebene Bildrate der Animationen ist kein Leistungstest.
