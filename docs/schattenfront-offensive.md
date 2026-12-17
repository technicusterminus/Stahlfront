# Die Offensive der Schattenfront im freien Duell

Die spätere [Abstimmung gegen den Westbund](schattenfront-westbund.md) ergänzt die Panzerabwehr und ändert die Küstenstrategie für dieses Duell.

## Was sich ändert

Nach dem ersten Kradüberfall setzt die Schattenfront im Landduell häufiger auf RPG-Kämpfer, Sprengwagen und Artillerie. Die Ausbildung von Infanterie benötigt keinen Stahl. Wenn alle Ausbildungslager mindestens zwei Aufträge haben, die Werkstatt fertig ist und kein Basisalarm anliegt, ist ab 5.000 Credits ein zweites Lager möglich. Das dritte erfordert zwei fertige Umschlagplätze und 9.000 Credits. Laufende Bauaufträge zählen mit. Kosten, Lebenspunkte, Waffen und Einkommen bleiben unverändert.

Ab dem Mittelspiel sucht die KI bei der Wahl des Angriffsziels ein fertiges Nachschublager, das höchstens 45 Meter weiter von der eigenen Basis entfernt liegt als das nächste gegnerische Gebäude. Bei der ersten großen Angriffswelle im Mittelspiel rückt eine schnelle Vorhut aus. Dafür müssen nach Abzug der Reserve noch mindestens drei Mindestgruppen verfügbar sein. Die Vorhut umfasst rund 22 Prozent der verfügbaren Truppe, maximal 20 Einheiten. Sie braucht genügend mobile Bodenkämpfer oder Flugzeuge mit Bodenwaffe und mindestens 65 Prozent Lebenspunkten. Helden bleiben bei der Hauptgruppe.

Die Hauptgruppe darf nach 60 Sekunden folgen. Alarm in der Basis oder beim Nachschub kann sie weitere 25 Sekunden aufhalten. Die normalen Regeln für Mindeststärke, Wiederaufbau und Verteidigung gelten weiterhin. Kleine Gruppen greifen gemeinsam an. Kampagne, Mehrfrontengefechte und das Küstenduell mit früher Werft behalten ihre bisherige Strategie.

## Messung

Godot 4.7.2, mittlere KI, 30 feste Bilder pro Sekunde, achtfache Geschwindigkeit. Jede Reihe enthält dieselben 24 Duelle. Die Schattenfront ist Spieler 0. Die Seeds 41 und 73 werden jeweils mit beiden Startseiten gegen Westbund und Rote Allianz getestet. Eine Partie endet beim Sieg oder nach 900 Spielsekunden. Offene Partien zählen separat.

| Strategie | Siege | Offen | Niederlagen | Schlüsselgebäude | Sammler |
|---|---:|---:|---:|---:|---:|
| Ausgangsstand `6135d10` | 6 | 2 | 16 | 173 | 312 |
| Vorhut, Nachschubziele, mehr Sprengwagen und Artillerie | 7 | 3 | 14 | 155 | 431 |
| Zusätzlich Ausbildungslager und mehr RPG-Kämpfer | 8 | 2 | 14 | 180 | 318 |
| Mit bisheriger Küstenstrategie | 9 | 1 | 14 | 194 | 330 |

Gezählt werden gegnerische Verluste, die das Gefechtsprotokoll der Schattenfront zuschreibt. Zu den Schlüsselgebäuden zählen etwa Zentralen, Produktionsstätten und Nachschublager. Wiederaufgebaute Gebäude können erneut verloren gehen. Lange Partien erlauben mehr Abschüsse. Die Zahlen messen keine Schadenspunkte und die beiden Seeds sind keine unabhängige Bestätigung einer allgemeinen Siegquote.

## Vorher und nachher

| Karte | Gegner | Siege | Offen | Schlüsselgebäude | Sammler |
|---|---|---:|---:|---:|---:|
| Südbrücke | Rote Allianz | 3 → 4 | 0 → 0 | 54 → 44 | 63 → 58 |
| Südbrücke | Westbund | 1 → 0 | 1 → 1 | 36 → 41 | 51 → 53 |
| Weites Land | Rote Allianz | 0 → 1 | 1 → 0 | 20 → 27 | 70 → 66 |
| Weites Land | Westbund | 0 → 2 | 0 → 0 | 22 → 41 | 22 → 47 |
| Goldbucht | Rote Allianz | 2 → 2 | 0 → 0 | 29 → 29 | 74 → 74 |
| Goldbucht | Westbund | 0 → 0 | 0 → 0 | 12 → 12 | 32 → 32 |
| Gesamt | beide | 6 → 9 | 2 → 1 | 173 → 194 | 312 → 330 |

Die Endauswertung verwendet die 16 Land- und Brückenpartien mit ausgebauter Ausbildung und die acht wiederholten Küstenduelle. Auf Goldbucht hatten beide Versuchsvarianten nur einen Sieg erreicht. Die erneuten Küstentests mit der bisherigen Strategie stimmen in Ergebnis, Spielzeit und protokollierten Verlusten mit der Referenz überein. Die KI entscheidet anhand des Spielmodus, ohne Abfragen von Kartennamen, Seeds oder Startseiten.

Die Schattenfront zerstörte in allen 24 Duellen mindestens ein Schlüsselgebäude, zuvor in 21. Die eigenen Verluste an Schlüsselgebäuden durch den Gegner sanken von 262 auf 242. Gegen den Westbund auf der Südbrücke gab es einen Rückschritt. Bei Seed 73 endete der Standardstart am Zeitlimit mit 97 bewaffneten Einheiten gegen null. Auf der getauschten Seite gewann der Westbund bei 13:18. Die Wertung bleibt auch bei einem späteren Sieg auf das einheitliche Zeitlimit begrenzt.

Im verlängerten Kontrolllauf blieb bei 13:00, 14:00 und 15:00 nur eine Aufklärungsdrohne des Westbunds übrig. Bei 15:03 gewann die Schattenfront. Die Gegenprobe mit getauschten Startplätzen bestätigte den Sieg des Westbunds bei 13:18. Gegen Rot wurde der Sieg bei 10:15 ebenfalls reproduziert.

Die Tests liefen stumm ohne Grafikausgabe. Der Dummy-Grafiktreiber meldete fehlende Materialien. Bei drei der 85 Läufe meldete Godot beim Beenden zusätzlich noch belegte Ressourcen. Alle Duelle lieferten Ergebnisse ohne Skriptfehler.

## Alle Paarungen

| Karte | Gegner | Seed | Start | Bisher | Neu |
|---|---|---:|---|---|---|
| Südbrücke | Rote Allianz | 41 | Standard | Schattenfront 11:27 | Schattenfront 10:17 |
| Südbrücke | Rote Allianz | 41 | getauscht | Rote Allianz 10:47 | Schattenfront 14:18 |
| Südbrücke | Rote Allianz | 73 | Standard | Schattenfront 11:04 | Schattenfront 10:15 |
| Südbrücke | Rote Allianz | 73 | getauscht | Schattenfront 9:23 | Schattenfront 8:36 |
| Südbrücke | Westbund | 41 | Standard | Westbund 13:09 | Westbund 10:55 |
| Südbrücke | Westbund | 41 | getauscht | Westbund 8:56 | Westbund 9:00 |
| Südbrücke | Westbund | 73 | Standard | Schattenfront 13:01 | Offen 15:00 |
| Südbrücke | Westbund | 73 | getauscht | Offen 15:00 | Westbund 13:18 |
| Weites Land | Rote Allianz | 41 | Standard | Rote Allianz 7:43 | Rote Allianz 8:04 |
| Weites Land | Rote Allianz | 41 | getauscht | Rote Allianz 7:15 | Rote Allianz 9:30 |
| Weites Land | Rote Allianz | 73 | Standard | Rote Allianz 7:45 | Schattenfront 9:06 |
| Weites Land | Rote Allianz | 73 | getauscht | Offen 15:00 | Rote Allianz 13:35 |
| Weites Land | Westbund | 41 | Standard | Westbund 7:15 | Schattenfront 14:03 |
| Weites Land | Westbund | 41 | getauscht | Westbund 9:08 | Westbund 7:32 |
| Weites Land | Westbund | 73 | Standard | Westbund 10:10 | Schattenfront 9:15 |
| Weites Land | Westbund | 73 | getauscht | Westbund 8:49 | Westbund 7:07 |
| Goldbucht | Rote Allianz | 41 | Standard | Rote Allianz 7:20 | Rote Allianz 7:20 |
| Goldbucht | Rote Allianz | 41 | getauscht | Rote Allianz 9:40 | Rote Allianz 9:40 |
| Goldbucht | Rote Allianz | 73 | Standard | Schattenfront 7:39 | Schattenfront 7:39 |
| Goldbucht | Rote Allianz | 73 | getauscht | Schattenfront 9:13 | Schattenfront 9:13 |
| Goldbucht | Westbund | 41 | Standard | Westbund 7:43 | Westbund 7:43 |
| Goldbucht | Westbund | 41 | getauscht | Westbund 7:05 | Westbund 7:05 |
| Goldbucht | Westbund | 73 | Standard | Westbund 7:28 | Westbund 7:28 |
| Goldbucht | Westbund | 73 | getauscht | Westbund 7:28 | Westbund 7:28 |

## Nachspielen

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=bridge --faction=shadow --opponent=west --aiseed=73 --speed=8 --duration=900 --verlauf --economy-log --endgame
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/shadow_assault_check.gd -- --map=30
```

Die Karten heißen `land`, `coast` und `bridge`. Mit `--swap-starts` tauschen nur die Startplätze. `--endgame` zeigt ab Minute zehn einmal pro Spielminute die letzten fünf oder weniger Objekte pro Seite. Die KI verwendet diese Diagnoseausgabe nicht.
