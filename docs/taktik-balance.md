# Flanke, Höhe und Niederhalten im Kräfteverhältnis

Wirkung der Gefechtsregeln aus `scripts/tactics.gd` auf KI-Duelle. Gleicher Code, einmal mit den Regeln, einmal mit dem Testschalter `--notactics`.

## Ergebnis

Drei KI-Seeds (41, 17, 101), drei Karten, drei Paarungen, beide Startseiten: 54 Partien mit und 54 ohne die Regeln, jeweils mit einnehmbaren Anlagen.

| | Westbund | Rote Allianz | Schattenfront | offen nach 15 min | mittlere Dauer |
|---|---:|---:|---:|---:|---:|
| ohne Regeln | 18 | 14 | 19 | 3 | 10,2 min |
| mit Regeln | 15 | 13 | 19 | 7 | 10,8 min |

| Paarung | ohne Regeln | mit Regeln |
|---|---|---|
| Westbund gegen Rote Allianz | West 9, Rot 6, offen 3 | West 7, Rot 6, offen 5 |
| Westbund gegen Schattenfront | West 9, Schatten 9 | West 8, Schatten 10 |
| Rote Allianz gegen Schattenfront | Rot 8, Schatten 10 | Rot 7, Schatten 9, offen 2 |

| Karte | ohne Regeln | mit Regeln |
|---|---|---|
| Weites Land | West 8, Rot 4, Schatten 6 | West 5, Rot 6, Schatten 6, offen 1 |
| Südbrücke | West 2, Rot 4, Schatten 9, offen 3 | West 3, Rot 2, Schatten 8, offen 5 |
| Goldbucht | West 8, Rot 6, Schatten 4 | West 7, Rot 5, Schatten 5, offen 1 |

Die Regeln verschieben das Kräfteverhältnis zwischen den Parteien nicht messbar; alle Unterschiede liegen im Rauschen von 18 Partien je Paarung. Die Partien dauern etwas länger, und auf der Südbrücke bleiben mehr Gefechte offen. Das passt zu den Regeln: Wer eine Brücke von oben hält, trifft härter, und angreifende Infanterie wird unter Feuer langsamer. Eine Anpassung der Werte war nicht nötig.

In einem einzelnen Gefecht (Westbund gegen Rote Allianz, Weites Land, Seed 41) wurden in 500 Spielsekunden 148 Infanteristen niedergehalten, höchstens 13 gleichzeitig.

Einschränkungen: Nur KIs spielen. Die KI flankiert nicht gezielt und sucht keine Höhen; ein Mensch kann die Regeln bewusst nutzen, sie wirken dort also stärker als hier gemessen.

## Wiederholen

### Automatische Wannendrehung der KI

Die folgenden Paare vergleichen auf Stand `0a074f9` die neue Wannendrehung mit derselben KI ohne diese Reaktion. Flanken-, Höhen- und Niederhalteregeln galten in beiden Varianten. Rot spielte gegen West, Seed 41, mittlere Schwierigkeit, achtfaches Tempo, neutrale Anlagen aktiv, Gefechtsereignisse aus.

| Karte | Start Rot | Ohne Wannendrehung | Mit Wannendrehung |
|---|---|---|---|
| Weites Land | Standard | Rot 11:10 | West 8:58 |
| Weites Land | Getauscht | West 9:34 | Rot 10:12 |
| Südbrücke | Standard | Offen bei 15:00 | Offen bei 15:00 |
| Südbrücke | Getauscht | Offen bei 15:00 | West 13:46 |

Auf Weites Land wechselte in beiden Paaren der Sieger, die Verteilung blieb bei je einem Sieg. Auf der Südbrücke wurde eine zuvor offene Partie zum Westbund-Sieg. Für die Balance über verschiedene Startlagen fehlen weitere Seeds und Paarungen.

`godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=land --faction=red --opponent=west --aiseed=41 --speed=8 --noevents`. Für die Südbrücke `--arena=bridge`, für die getauschte Seite `--swap-starts` und für die Kontrollvariante `--no-ai-facing` verwenden.

### Flanke, Höhe und Niederhalten

Godot 4.7.2, KI-Schwierigkeit Mittel, Gefechtsereignisse aus, achtfache Geschwindigkeit, 15 Minuten oder Entscheidung.

```powershell
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=30 --arena=land --faction=red --opponent=shadow --aiseed=17 --speed=8 --noevents
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=30 --arena=land --faction=red --opponent=shadow --aiseed=17 --speed=8 --noevents --notactics
```

Die Regeln selbst prüft `godot --headless --script res://tools/tactics_check.gd`.
