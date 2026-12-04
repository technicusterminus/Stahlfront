# Neutrale Anlagen und das Kräfteverhältnis

Wirkung der einnehmbaren Anlagen (Ölpumpen, Feldlazarett, Reparaturhof, Funkturm, `scripts/outposts.gd`) auf KI-Duelle.

## Ergebnis

Über drei KI-Seeds (41, 17, 101), drei Karten, drei Paarungen und beide Startseiten: 54 Partien ohne und 54 mit Anlagen.

| | Westbund | Rote Allianz | Schattenfront | offen nach 15 min | mittlere Dauer |
|---|---:|---:|---:|---:|---:|
| ohne Anlagen | 18 | 10 | 18 | 8 | 10,5 min |
| mit Anlagen | 15 | 14 | 18 | 7 | 10,7 min |

Die Anlagen verschieben das Kräfteverhältnis leicht zugunsten der Roten Allianz. Die Dauer ändert sich kaum. Eine Anpassung der Anlagen war deshalb nicht nötig.

| Paarung | ohne Anlagen | mit Anlagen |
|---|---|---|
| Westbund gegen Rote Allianz | West 7, Rot 6, offen 5 | West 7, Rot 9, offen 2 |
| Westbund gegen Schattenfront | West 11, Schatten 6, offen 1 | West 8, Schatten 8, offen 2 |
| Rote Allianz gegen Schattenfront | Rot 4, Schatten 12, offen 2 | Rot 5, Schatten 10, offen 3 |

| Karte | ohne Anlagen | mit Anlagen |
|---|---|---|
| Weites Land | West 10, Rot 3, Schatten 5 | West 8, Rot 3, Schatten 6, offen 1 |
| Südbrücke | West 2, Rot 3, Schatten 7, offen 6 | West 2, Rot 4, Schatten 8, offen 4 |
| Goldbucht | West 6, Rot 4, Schatten 6, offen 2 | West 5, Rot 7, Schatten 4, offen 2 |

Einschränkungen: Es spielen nur KIs gegeneinander. Die KI schickt nach 75 s bis zu drei untätige Infanteristen zur nächsten fremden Anlage; ein Mensch nutzt die Anlagen anders. Ein Seed allein ist wenig aussagekräftig: Bei Seed 41 allein schienen die Partien mit Anlagen deutlich länger zu dauern, über alle drei Seeds bestätigte sich das nicht. Die Rote Allianz bleibt in beiden Reihen die schwächste Partei, besonders gegen die Schattenfront.

## Wiederholen

Godot 4.7.2, KI-Schwierigkeit Mittel, Gefechtsereignisse aus, achtfache Geschwindigkeit, 15 Minuten oder Entscheidung. Ohne Anlagen mit `--nooutposts`, getauschte Startorte mit `--swap-starts`.

```powershell
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=30 --arena=land --faction=red --opponent=shadow --aiseed=17 --speed=8 --noevents
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=30 --arena=land --faction=red --opponent=shadow --aiseed=17 --speed=8 --noevents --nooutposts
```

Für die Südbrücke und die Goldbucht `--map=41 --arena=bridge` bzw. `--map=41 --arena=coast`.

## Nachtrag: Ladung des roten Nachschub-Lkw

Die Rote Allianz verdiente bei gleich vielen Sammlern rund ein Viertel weniger als die Schattenfront (Verlaufsmessung `--verlauf`). Der Nachschub-Lkw lädt deshalb 345 statt 300. Gemessen mit Anlagen, drei Seeds, drei Karten, beide Startseiten:

| Ladung | Rot gegen Schatten | West gegen Rot |
|---|---|---|
| 300 (vorher) | Rot 5, Schatten 10, offen 3 | West 7, Rot 9, offen 2 |
| 345 (jetzt) | Rot 7, Schatten 9, offen 2 | West 8, Rot 8, offen 2 |
| 360 (verworfen) | Rot 3, Schatten 13, offen 2 | West 8, Rot 7, offen 3 |

Bei 18 Partien je Zeile streuen die Ergebnisse stark; 360 schnitt trotz mehr Ladung schlechter ab. 345 ist eine vorsichtige Korrektur. Die Rote Allianz liegt gegen die Schattenfront weiter knapp zurück.
