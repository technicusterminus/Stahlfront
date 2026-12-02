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

### Südbrücke gegen die Rote Allianz

Im freien Gefecht auf der Südbrücke traten beide KIs mit fünf Gefechtsseeds von beiden Startseiten an. Das Gelände blieb gleich (Karte aus Kapitel 4, Geländeseed 5404). Die Tabelle vergleicht `7e837c4` mit der geänderten Expansionsentscheidung, jeweils auf Mittel bei 30 festen Bildern pro Sekunde und achtfacher Spielgeschwindigkeit. „Offen“ bedeutet, dass bei 15:00 beide Parteien noch im Spiel waren.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 17 | Sieg 11:10 → Sieg 9:28 | Sieg 13:03 → Sieg 13:03 |
| 41 | Niederlage 11:27 → Sieg 10:06 | Sieg 10:21 → Sieg 11:36 |
| 73 | offen 15:00 → offen 15:00 | offen 15:00 → offen 15:00 |
| 101 | Niederlage 11:42 → Niederlage 13:03 | Sieg 11:29 → Sieg 11:29 |
| 137 | Sieg 11:12 → Sieg 11:12 | offen 15:00 → offen 15:00 |

Vor der Änderung gab es 5 Siege, 2 Niederlagen und 3 offene Spiele. Danach waren es 6 Siege, 1 Niederlage und 3 offene Spiele. In allen zehn Paaren waren die Truppen- und Wirtschaftswerte bei 5:00 gleich.

**Zwei zusätzliche Seeds.** Nach der Abstimmung liefen vier weitere Duelle mit zuvor unbenutzten Gefechtsseeds. Im Vergleichslauf spielte die Schattenfront mit der KI aus `7e837c4`.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 211 | Sieg 9:13 → Sieg 12:59 | Sieg 10:40 → Sieg 10:40 |
| 307 | offen 15:00 → offen 15:00 | Sieg 11:23 → Sieg 10:57 |

Über alle 14 Paarungen stieg die Zahl der Siege von acht auf neun. Alle acht zuvor gewonnenen Partien blieben Siege. Die einzige Niederlage nach der Änderung gab es bei Seed 101 auf der Standardseite. Bei Seed 211 brauchte die Schattenfront auf der Standardseite für den Sieg 3:46 länger.

**Was bei Seed 41 auf der Standardseite passierte.** Um 5:00 verfügte die Schattenfront über eine Werkstatt, vier Sammler und 81 Kampfeinheiten. Sie zog den zweiten Umschlagplatz rund 147 Welteinheiten vom ersten entfernt vor. Um 6:40 standen im Umkreis von 46 Einheiten um den neuen Platz elf bewaffnete Gegner und keine eigenen Kampftruppen. Zwischen 6:40 und 6:47 verlor sie sechs Pickups, um 6:51 den Umschlagplatz. Bei 8:00 standen 13 eigene Kampfeinheiten 32 gegnerischen gegenüber. Ein Kontrolllauf mit der früheren Fahrzeugauswahl bei gleicher Expansion endete ebenfalls mit einer Niederlage (11:10).

**Geänderte Bauentscheidung.** Die Schattenfront darf einen zweiten Umschlagplatz vorziehen, wenn die bestehende Versorgung höchstens 75 Welteinheiten entfernt ist. Das ist die Reichweite, in der die KI Einheiten als Eskorte zu Hilfe ruft. Weiter entfernte Standorte folgen zunächst der regulären Baufolge. Sobald zwei Stinger-Stellungen fertig sind, kann die KI auch einen Außenposten wieder vorziehen. Während sie mit der Expansion wartet, kann sie am Stammlager einen fünften Pickup für den Nachschub ausbilden. Für den erstmaligen Ausbau müssen nach dem Kauf noch genügend Credits für das nächste geplante Gebäude und zwei Skorpion-Panzer verfügbar sein. Ist die Stelle besetzt, ersetzt die KI Verluste nach den üblichen Regeln für Sammler.

Bei Seed 41 gewann bereits das isolierte Aufschieben der Expansion in 9:51. Mit der veröffentlichten Fassung verlor die Schattenfront zwischen 5:00 und 8:00 noch 3 Pickups (zuvor 14). Bei 8:00 standen 53 eigene Kampfeinheiten 20 gegnerischen gegenüber. Der Sieg folgte bei 10:06.

**Gegenprobe mit dem Westbund.** Die Schattenfront trat mit Seed 41 auf zwei Karten gegen den Westbund an.

| Karte | Startseite | Vorher → nachher |
|---|---|---|
| Südbrücke | Standard | Sieg 8:56 → Sieg 8:56 |
| Südbrücke | getauscht | Sieg 11:14 → Sieg 11:14 |
| Weites Land | Standard | Sieg 12:25 → Sieg 12:25 |
| Weites Land | getauscht | Sieg 7:30 → Sieg 7:26 |

Die Läufe lassen sich mit demselben Aufruf auf beiden Code-Ständen wiederholen. Im Projektverzeichnis startet diese Schleife vierzehn Südbrücken-Partien pro Stand.

```powershell
foreach ($gefechtsseed in 17, 41, 73, 101, 137, 211, 307) {
    foreach ($getauscht in $false, $true) {
        $seite = @()
        if ($getauscht) { $seite += '--swap-starts' }
        godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red "--aiseed=$gefechtsseed" --speed=8 --midgame --verify-opening @seite
    }
}
```

Der frühere Rückschritt lässt sich auf dem neuen Stand separat als automatischer Siegtest ausführen. Für Seed 41 auf der Standardseite muss der Prozess mit Code 0 enden. Eine Niederlage oder ein bei 15:00 noch offenes Duell liefert Code 1.

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red --aiseed=41 --speed=8 --verify-opening --verify-win
```
