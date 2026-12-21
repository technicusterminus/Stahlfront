# Upgrades im Kräfteverhältnis auf Silberkreuz

Ausgangslage: Auf Silberkreuz überlebte der Westbund mit Abstand am häufigsten. Die Rote KI erforschte fast nur Volksmunition, weil Wolframkern ein Forschungszentrum voraussetzte.

Änderungen: Wolframkern braucht kein Forschungszentrum mehr, Volksmunition kostet 1000 statt 1200, Schutzwesten geben 20 statt 25 % mehr Lebenspunkte.

`tools/measure_balance.sh` mit `--map=2 --verbose`, Seeds 7, 31, 55, 77, 101, 123, 151, 173, jede Fraktion einmal auf Startplatz 0, 900 s, 24 Partien mit je drei KI-Parteien.

| Überlebt | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| vorher | 19 von 24 (79 %) | 8 (33 %) | 8 (33 %) |
| nachher | 13 von 24 (54 %) | 11 (46 %) | 6 (25 %) |

Wolframkern wurde nachher in allen 24 Partien erforscht, vorher nie. Diese ursprüngliche Messreihe aus `3a4b529` erfasst nur Silberkreuz und KI-Partien.

## Gegenprobe auf Stand `7370065`

Je Karte ein Paar aus unverändertem Stand und den drei genannten Upgrade-Änderungen. Drei KI-Parteien, mittlere Schwierigkeit, Gefechtsereignisse aus, Abbruchmessung bei 15:00. Wiederholbar mit `--headless --fixed-fps 30 -- --demo --enemies=2 --map=N --faction=F --aiseed=S --speed=8 --quit=900 --verbose --noevents`.

| Karte | Erster Startplatz und KI-Seed | Überlebt vorher | Überlebt mit Änderungen | Ausscheiden Schattenfront vorher → mit Änderungen |
|---|---|---|---|---|
| Silberkreuz (2) | Westbund, 31 | Westbund | Westbund | 11:05 → 10:08 |
| Goldbucht (41) | Rote Allianz, 41 | Rote Allianz | Westbund | 10:12 → 10:16 |
| Mangrovenküste (42) | Schattenfront, 73 | Rote Allianz und Schattenfront | Rote Allianz | über 15:00 → 7:23 |

Die rote KI schloss Wolframkern in allen drei geänderten Läufen bei 6:20 oder 6:21 ab. Im unveränderten Stand kaufte sie das Upgrade in diesen Läufen nie. Die Ergebnisse stützen keine Übernahme des Pakets. Vor allem der frühere Ausfall der Schattenfront auf zwei Karten spricht gegen die Veröffentlichung dieser drei Werte als gemeinsame Balanceänderung.

## Wolframkern ohne Forschungszentrum als Einzeländerung

Die drei Szenarien wurden mit unveränderten Preisen für Volksmunition und unveränderten Schutzwesten wiederholt. Die rote KI schloss Wolframkern erneut bei 6:20 oder 6:21 ab.

| Karte | Überlebt bei 15:00 | Ausscheiden Schattenfront vorher → Einzeländerung |
|---|---|---|
| Silberkreuz (2) | Westbund | 11:05 → 10:16 |
| Goldbucht (41) | Rote Allianz | 10:12 → 11:22 |
| Mangrovenküste (42) | Rote Allianz | über 15:00 → 11:41 |

Der Siegerwechsel auf Goldbucht trat nur mit dem Gesamtpaket auf. Auf Mangrovenküste reichte die Einzeländerung bereits für das Ausscheiden der Schattenfront vor 15:00. Das Gesamtpaket verkürzte ihre Partie dort weiter auf 7:23. Die Voraussetzung für Wolframkern bleibt auf `main` beim Forschungszentrum. Die beiden anderen Änderungen wurden in dieser Gegenprobe nur gemeinsam mit Wolframkern getestet.

## Acht Fähigkeiten und acht Upgrades je Fraktion

Vergleich von `e64ad3e` (vorher) mit `aa1538d` (nachher): Seeds 7, 31 und 55, jede Fraktion einmal auf dem ersten Startplatz, drei KI-Parteien, 900 s, neun Partien je Stand. Aufruf: `--headless -- --demo --enemies=2 --seed=S --faction=F --speed=6 --quit=900 --verbose`. Während der Läufe mit Seed 7 wechselte der neue Stand noch seine Grundlage; dazu kam nur eine Änderung am Tempo der Berechnung.

| Überlebt (von 9 Partien) | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| vorher | 5 | 3 | 1 |
| nachher | 6 | 3 | 2 |

Alle 18 Partien liefen ohne Skriptfehler. Eine Verschiebung zwischen den Fraktionen ist bei neun Partien nicht erkennbar. Die Reihenfolge ist in beiden Ständen gleich: Westbund vorn, Schattenfront hinten. Das Einnehmen gegnerischer Gebäude ist in dieser Reihe nicht enthalten.

In drei weiteren Partien mit Einnehmen (Seeds 11, 12 und 13, Westbund auf dem ersten Startplatz, 1100 s) überlebte jedes Mal nur der Westbund. Die KI erforschte das Einnehmen in zwei Partien und übernahm insgesamt ein Gebäude. Ein Vergleich ohne Einnehmen fehlt.

## Gesamtpaket auf Stand `0323c61` nachgemessen

Gleicher Aufbau wie die erste Messreihe: `tools/measure_balance.sh` mit `--map=2 --verbose`, Seeds 7, 31, 55, 77, 101, 123, 151, 173, 900 s, 24 Partien je Stand. Vorher ist `0323c61` unverändert, nachher dasselbe mit den drei Upgrade-Änderungen.

| Überlebt | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| vorher | 17 von 24 (71 %) | 18 (75 %) | 12 (50 %) |
| nachher | 21 von 24 (88 %) | 17 (71 %) | 16 (67 %) |

Ohne die Änderungen sind die drei Parteien auf Silberkreuz inzwischen deutlich näher beieinander als in der ersten Messreihe. Die Rote KI erforschte Wolframkern nachher in 19 von 24 Partien, vorher nie. Der Westbund überlebt mit den schwächeren Schutzwesten nicht seltener. Bei 24 Partien liegt das Rauschen bei etwa ±10 Prozentpunkten. Die Messung stützt die Übernahme also auch auf diesem Stand nicht, und das Paket bleibt draußen.

Beide Reihen zeigten rund 1000 Skriptfehler, unabhängig von den Upgrades. Sie stammen aus den Animationen in `battle_motion.gd` (`duplicate` auf einer fehlenden Animation) und `march_palette.gd:22` (`get_track_count` auf einer fehlenden Animation).
