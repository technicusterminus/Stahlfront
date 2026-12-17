# Goldbucht gegen den Westbund

Die Schattenfront gewinnt auf der Standardseite vier statt einer von fünf Partien, auf der getauschten Seite fünf statt vier. Alle bisherigen Siege bleiben erhalten. Seed 41 bleibt auf der Standardseite eine Niederlage.

| Seed | Standard bisher | Standard neu | Getauscht bisher | Getauscht neu |
|---:|---|---|---|---|
| 41 | Westbund 8:24 | Westbund 13:03 | Schattenfront 7:05 | Schattenfront 7:20 |
| 73 | Westbund 9:43 | Schattenfront 7:52 | Schattenfront 6:56 | Schattenfront 7:43 |
| 101 | Schattenfront 8:00 | Schattenfront 8:00 | Schattenfront 9:36 | Schattenfront 9:36 |
| 127 | Westbund 9:11 | Schattenfront 9:08 | Westbund 14:35 | Schattenfront 7:49 |
| 157 | Westbund 8:13 | Schattenfront 8:19 | Schattenfront 7:22 | Schattenfront 7:49 |

## Warum die Standardseite schwächelte

Vor der Änderung sammelte die Schattenfront die Lagerwache am ersten Umschlagplatz. Das zweite Lager blieb beim Ausrücken ohne eigene Wache. Bei allen vier Niederlagen auf der Standardseite trafen Sentinel-Korvetten vor Minute fünf die Sammler. Beim Gegenstoß des Westbunds gingen dann wiederholt Umschlagplätze verloren.

Im freien Küstenduell gegen den Westbund reserviert die Schattenfront bei zwei fertigen Lagern jetzt ein aufgerundetes Viertel der verfügbaren Gruppe. Die Hälfte der Wache mit der geringsten Entfernung zum zweiten Lager sichert dessen Zufahrt. Der Rest bleibt am ersten. Gezählt werden nur geeignete Bodenwachen, die Mindeststärke der Angriffswelle bleibt erhalten. Die Regel prüft weder Seed noch Startseite.

Bei Seed 73 auf der Standardseite stehen der Schattenfront nach 7:02 noch 39 statt 5 Kampfeinheiten zur Verfügung. Bei Seed 127 verliert sie im gesamten Gefecht nur noch einen Umschlagplatz statt mindestens drei. Der erste Flottenangriff bleibt gefährlich. Bei Seed 157 fällt ein Lager unverändert nach 5:05 durch eine Korvette.

## Varianten und Tests

Ein um bis zu 60 Sekunden vorgezogener Angriff ergab drei Siege aus zehn Partien und kostete den Standardsieg bei Seed 101. Mit einem Drittel Reserve endeten auf der Standardseite zwei Partien siegreich und zwei offen. Ein Viertel ließ der Hauptarmee mehr Einheiten.

Vergleich mit den zehn protokollierten Partien von `ed56ae1`. Godot 4.7.2, mittlere Schwierigkeit, je ein Lauf pro KI-Seed und Startposition bis zum Sieg oder bis Minute 15. Diese Stichprobe diente der Abstimmung und erlaubt keine allgemeine Siegprognose. Für die Gegenrichtung `--swap-starts` ergänzen.

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=shadow --opponent=west --aiseed=101 --speed=8 --duration=900 --verlauf --combat-report --economy-log
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/shadow_counter_check.gd -- --map=41
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/shadow_assault_check.gd -- --map=30
```

Alle zehn Gefechte lieferten ein Ergebnis ohne Skriptfehler. Die beiden gezielten KI-Prüfungen bestanden. Der Dummy-Renderer meldete fehlende Materialien, bei den Standardstarts 101 und 127 außerdem noch belegte Ressourcen beim Beenden. Die Darstellung wurde nicht geprüft.
