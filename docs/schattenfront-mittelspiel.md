# Schattenfront zwischen Minute fünf und fünfzehn

Die zwölf freien KI-Duelle vergleichen `0ac593f` mit der neuen Mittelspiel-KI. Auf jeder Karte spielt die Schattenfront gegen beide anderen Parteien von beiden Startseiten. Schwierigkeit Mittel, Godot 4.7.2, KI-Seed 41, 30 feste Bilder pro Sekunde und achtfache Simulationsgeschwindigkeit sind in beiden Reihen gleich. Jede Partie beginnt mit dem regulären Aufbau. Gemessen wird von 5:00 bis zum tatsächlichen Spielende oder bis 15:00. Eine offene Partie zählt gesondert.

Die KI kann nach dem ersten Kradüberfall ab Minute fünf ein weiteres erreichbares, unbeanspruchtes Nachschubdepot auf der eigenen Kartenhälfte erschließen. Bei laufender Fahrzeugproduktion und genügend Mitteln kann sie eine zweite Werkstatt bauen. Sie lässt bei größeren Angriffswellen eine kleine Bodenreserve für die Versorgung zurück. Zwei gesunde Kräder bleiben für weitere Überfälle verfügbar, wenn es ein Wirtschaftsziel außerhalb der Reichweite gegnerischer Bodenabwehr gibt.

Bei Beschuss eines Sammlers können geeignete Einheiten in der Nähe ihren Vorstoß abbrechen. An einem weiter beschossenen Umschlagplatz wartet die KI mit dem nächsten Sammler, bis die unmittelbare Gefahr nachlässt.

Die Tabelle zeigt jeweils Referenz → Änderung. Bei Umschlagplätzen und Werkstätten zählt das gleichzeitige Maximum fertiggestellter Gebäude im Messfenster. Fahrzeuge sind neu beobachtete Einheiten aus der Schrottwerkstatt nach 5:00. Überfälle zählen ausgesandte Rotten. Kürzere Partien bieten entsprechend weniger Produktionszeit.

| Karte | Gegner | Start | Ergebnis und Spielzeit | Umschlagplätze | Werkstätten | Fahrzeuge | Überfälle |
|---|---|---|---|---:|---:|---:|---:|
| Südbrücke | Rote Allianz | Standard | Sieg 13:50 → Niederlage 11:27 | 2 → 2 | 1 → 1 | 51 → 12 | 2 → 1 |
| Südbrücke | Rote Allianz | getauscht | Sieg 9:21 → Sieg 10:21 | 1 → 2 | 1 → 1 | 18 → 31 | 2 → 2 |
| Südbrücke | Westbund | Standard | Sieg 10:06 → Sieg 8:56 | 2 → 2 | 1 → 2 | 40 → 25 | 3 → 3 |
| Südbrücke | Westbund | getauscht | offen 15:00 → Sieg 11:14 | 2 → 2 | 1 → 2 | 24 → 61 | 6 → 3 |
| Goldbucht | Rote Allianz | Standard | Niederlage 14:18 → Niederlage 8:21 | 2 → 2 | 1 → 1 | 29 → 12 | 2 → 2 |
| Goldbucht | Rote Allianz | getauscht | Sieg 7:03 → Sieg 6:52 | 2 → 2 | 1 → 2 | 15 → 27 | 1 → 1 |
| Goldbucht | Westbund | Standard | Sieg 7:32 → Sieg 7:54 | 2 → 2 | 1 → 2 | 9 → 23 | 1 → 2 |
| Goldbucht | Westbund | getauscht | offen 15:00 → Niederlage 9:36 | 1 → 1 | 1 → 1 | 3 → 4 | 0 → 0 |
| Weites Land | Rote Allianz | Standard | Sieg 7:24 → Sieg 7:49 | 2 → 2 | 1 → 1 | 15 → 24 | 1 → 1 |
| Weites Land | Rote Allianz | getauscht | Sieg 7:52 → Sieg 7:43 | 2 → 2 | 1 → 2 | 14 → 24 | 1 → 2 |
| Weites Land | Westbund | Standard | Niederlage 13:09 → Sieg 12:25 | 2 → 2 | 1 → 2 | 9 → 40 | 1 → 4 |
| Weites Land | Westbund | getauscht | Sieg 7:26 → Sieg 7:30 | 1 → 2 | 1 → 1 | 15 → 12 | 2 → 2 |

### Ergebnis

In der Referenz gewinnt die Schattenfront achtmal, verliert zweimal und zwei Partien laufen bei 15:00 noch. Nach der Änderung gewinnt sie neunmal und verliert dreimal. In sechs der zwölf Partien arbeiten zwei fertige Werkstätten gleichzeitig, zuvor in keiner. Zwei Umschlagplätze erreicht sie in elf statt neun Partien. Auf Weites Land gegen den Westbund dreht sie in Standardaufstellung die Niederlage in einen Sieg und produziert nach Minute fünf 40 statt neun Fahrzeuge. Auf der Südbrücke gegen die Rote Allianz verliert sie in Standardaufstellung einen zuvor gewonnenen Lauf. Auf der Goldbucht endet ihr Standardduell gegen die Rote Allianz früher mit einer Niederlage und das vorher offene Rückspiel gegen den Westbund geht verloren. Der einzelne Seed erlaubt keine Aussage über allgemeine Gewinnquoten.

### Einen Lauf wiederholen

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=30 --opening=land --opponent=west --aiseed=41 --speed=8 --midgame --verify-opening
```

Für die Südbrücke und die Goldbucht `--opening=bridge` bzw. `--opening=coast` mit `--map=41` verwenden. Die Südbrücke nutzt das Kampagnengelände im freien Duell. `--opponent=red` wählt die Rote Allianz, `--swap-starts` tauscht die Startpositionen. `MID_SAMPLE` meldet die Minutenwerte, `MIDGAME` den Endstand einschließlich Siegerstatus, Produktionsmix und Zeiten der Überfälle.
