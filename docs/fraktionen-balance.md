# Fraktionen ausgleichen

Anlass: Der Westbund gewann die meisten KI-Partien. Beide Fassungen liefen auf demselben Stand `4ba87c1`, einmal mit alten und einmal mit neuen Werten, sonst unverändert.

## Ursachen

- **Einkommen:** Nach zwei Minuten hatte der Westbund bei gleich vielen Sammlern rund 50 % mehr Credits. Sein Lkw lud 360, der Pickup der Schattenfront 265. Bei kurzen Wegen zählt fast nur die Ladung, weil das Beladen die meiste Zeit kostet.
- **Ausbau:** Der Westbund betrieb ab Minute drei etwa sieben Sammler. Rot blieb die ganze Partie bei vier und ließ Credits liegen.
- **Überfälle:** Der Sandviper-Buggy war mit Abstand der häufigste Jäger gegnerischer Sammler.
- **Erste Sekunde:** KI-Gegner setzten Luftschlag und Gift sofort auf die Startbasis. Der Luftschlag trifft Arbeiter am Boden, das Gift keine fliegende Baudrohne.

## Änderungen

| Was | Vorher | Nachher |
|---|---:|---:|
| Westbund: Ladung des Lkw | 360 | 345 |
| Westbund: Preis des Sandviper-Buggys | 600 | 640 |
| Rote Allianz: Preis des Drache-Flammpanzers | 800 | 700 |
| Rote Allianz: Lebenspunkte des Drache-Flammpanzers | 460 | 520 |
| Rote Allianz: Preis des Gatling-Flakpanzers | 850 | 750 |
| Schattenfront: Ladung des Pickups | 265 | 300 |
| Schattenfront: Lebenspunkte des Pickups | 300 | 360 |

Dazu zwei Änderungen an der KI: Rot baut im freien Gefecht ein zweites Versorgungsdepot, sobald es neben Lkw und Panzer bezahlbar ist. Die dreiminütige Sperre für offensive Generalsfähigkeiten auf Leicht und Mittel gilt im freien Gefecht jetzt auch zwischen KI-Gegnern. Ältere KI-Messungen in diesem Ordner sind deshalb nicht direkt mit neuen vergleichbar.

## Ergebnis

54 Duelle je Fassung: drei Karten, beide Startseiten, KI-Seeds 17, 41 und 73, höchstens 15 Minuten.

| Siege | Westbund | Rote Allianz | Schattenfront | offen |
|---|---:|---:|---:|---:|
| vorher | 25 | 15 | 12 | 2 |
| nachher | 16 | 21 | 13 | 4 |

| Paarung | vorher | nachher |
|---|---:|---:|
| Westbund gegen Rote Allianz | 10 : 8 | 4 : 12 |
| Westbund gegen Schattenfront | 15 : 3 | 12 : 4 |
| Rote Allianz gegen Schattenfront | 7 : 9 | 9 : 9 |

27 Dreierpartien je Fassung, gezählt wird, wer nach 15 Minuten noch lebt. Mehrere Parteien können überleben.

| Überlebt | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| vorher | 22 | 17 | 14 |
| nachher | 21 | 14 | 12 |

Skriptfehler: keine in 162 Partien.

## Was offen bleibt

- **Dreierpartien:** Der Westbund überlebt weiterhin am häufigsten. Daran haben die Änderungen nichts messbar verbessert.
- **Kreislauf:** Rot schlägt den Westbund, der Westbund schlägt die Schattenfront. Der Westbund steht gegen Rot jetzt schlechter da als vorher.
- **Goldbucht:** Dort gewinnt Rot alle sechs Duelle gegen den Westbund. Auf den beiden anderen Karten steht es zusammen 6 : 4 für Rot, zwei Partien blieben offen. Das spricht eher für einen Karteneffekt als für falsche Einheitenwerte.
- **Startplatz:** In den Dreierpartien überlebt der dritte Platz deutlich seltener (10 gegen 18 und 19).
- **Streuung:** Bei 18 Partien je Paarung sind Unterschiede von drei bis vier Siegen Zufall. Die Werte wurden auch mit den Seeds 17, 41 und 73 eingestellt, sie sind also keine unabhängige Probe.
- **Menschen:** Alles stammt aus KI-Partien. Wie sich die Fraktionen in der Hand von Spielern verhalten, ist nicht geprüft.

**Vorsicht bei Preisen:** Ab 700 Credits kostet jede Kampfeinheit zusätzlich Stahl. Ein Buggy für 700 statt 680 Credits drehte das Ergebnis der Westbund-Duelle in den Versuchen um.

## Wiederholen

```powershell
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=land --faction=west --opponent=shadow --aiseed=41 --speed=8
godot --headless --audio-driver Dummy --fixed-fps 30 -- --demo --enemies=2 --map=2 --faction=west --aiseed=41 --seed=41 --speed=8 --quit=900 --noevents
```

Duelle: `--arena=land|bridge|coast`, jeweils auch mit `--swap-starts`. Dreierpartien: Karten 2, 30 und 41, jede Fraktion einmal auf dem ersten Platz. Eigene Werte lassen sich ohne Codeänderung ausprobieren, nur ohne Fenster: `--werte=west_tank.cost=850,shadow_harv.cargo=285,west_tank.weapon.dmg=60`.
