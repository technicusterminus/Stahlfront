# Schattenfront gegen Westbund

Die [Folgereihe zu Startseiten und Hafenwache](schattenfront-startseiten.md) enthält die neueren Ergebnisse für 26 Duelle einschließlich Seed 101.

## Verhalten

Im freien Duell gegen den Westbund schätzt die Schattenfront für jede verfügbare Raketen- oder Torpedosalve den Schaden am Ziel ab. Bereits zugeteilter Schaden zählt bei der nächsten Zielentscheidung mit. Damit können mehrere Trupps ein angeschlagenes Fahrzeug ausschalten und danach weitere Ziele berücksichtigen. Die Rechnung verwendet Grundschaden, Salvenlänge, Rüstungsklasse, Lebenspunkte und Schild. Sie kann durch Fehlschüsse, Bewegung, Gelände oder Nachladen vom tatsächlichen Schaden abweichen.

RPG-Trupps, Raketenbuggys, Tauchboote und Fregatten berücksichtigen für diese Priorisierung nur bewaffnete Fahrzeuge in eigener Sicht- und Feuerreichweite. Schwer gepanzerte Fahrzeuge und Schiffe haben einen Bonus. See-Einheiten konzentrieren die neue Zielwahl auf Schiffe. Die allgemeine automatische Zielsuche bleibt aktiv. Direkte Angriffs- und Marschbefehle sowie laufende Salven werden nicht überschrieben.

Auf Küstenkarten soll die erste Patrouille aus zwei Tauchbooten und einem Kutter bestehen. Bestellungen in der Warteschlange zählen mit. Die Flotte kann ab Minute drei statt vier auslaufen. Nach Fertigstellung der Werft darf die KI bei ausgelasteter Ausbildung und genügend Credits weitere Lager bauen. Küstenkontrolle, Kampagne und Mehrfrontengefechte behalten ihr Verhalten. Einheitenwerte, Baukosten und Startguthaben bleiben unverändert.

Bei Küstenduellen und auf Karten mit Damm steigt der Produktionsanteil von RPG-Kämpfern und Raketenbuggys, an der Küste auch der von Tauchbooten und Fregatten. Im offenen Gelände behält die KI den bisherigen Truppenmix. Der erste Versuch mit mehr Raketenfahrzeugen und RPG-Kämpfern gewann auf Weites Land nur eine von vier Partien. Mit der neuen Zielwahl und unveränderter Produktionsgewichtung gewann die KI beide Standardstarts. Die getauschte Seite bleibt dort eine Schwäche.

## Vergleich

Godot 4.7.2, mittlere KI, 30 feste Bilder pro Sekunde, achtfache Geschwindigkeit. Die Schattenfront ist Spieler 0. Je Karte und Stand wurden die Seeds 41 und 73 jeweils mit normalen und vertauschten Startplätzen simuliert. Das Zeitlimit beträgt 15 Spielminuten. Die vier zusätzlichen Küstenläufe mit Seed 101 stehen getrennt. Abschüsse sind absolute Zahlen über unterschiedlich lange Gefechte. Die Stichprobe reicht für einen Vergleich dieser Startlagen, nicht für eine allgemeine Siegprognose.

| Karte | Siege der Schattenfront | Zerstörte Falke-Panzer | Zerstörte Korvetten | Eigene Schlüsselgebäude verloren |
|---|---:|---:|---:|---:|
| Goldbucht | 0 → 2 | 8 → 19 | 18 → 22 | 51 → 30 |
| Südbrücke | 0 → 3 | 24 → 31 | 5 → 4 | 57 → 35 |
| Weites Land | 2 → 2 | 19 → 16 | 3 → 3 | 39 → 36 |
| Gesamt | 2 → 7 | 51 → 66 | 26 → 29 | 147 → 101 |

Vorher war ein Duell mit 15 Minuten noch offen. Die übrigen drei Niederlagen nach dem Umbau auf Südbrücke und Weites Land traten alle bei getauschten Startplätzen auf.

Auf Goldbucht zerstörten die Korvetten des Westbunds acht statt zwölf Schlüsselgebäude und Sammler. Die Falke-Panzer verursachten dort 21 statt 19 solcher Verluste. Die eigenen Schiffsverluste sanken von 83 auf 79. Die neue KI gewann bei Seed 73 von beiden Seiten, bei 41 verlor sie beide Partien.

Bei Seed 101 auf Goldbucht gewann der Westbund beide Kontrollpartien und beide neuen Duelle. Die Schattenfront verlor 45 statt 62 Boote und Schiffe und 13 statt 24 Schlüsselgebäude. Sie zerstörte aber nur fünf statt elf Schlüsselgebäude. Über alle 14 Startlagen stieg die Zahl der Siege von zwei auf sieben.

Von den 36 Simulationen entfallen 28 auf die gepaarten Ergebnisse, vier auf die verworfene Variante für Weites Land und vier auf Kontrollläufe inklusive einer Partie gegen Rot. Der Dummy-Grafiktreiber meldete fehlende Materialien, ein Kontrolllauf meldete beim Beenden noch belegte Ressourcen. Alle 36 Gefechte lieferten Ergebnisse ohne Skriptfehler.

## Einzelpartien aus Sicht der Schattenfront

| Karte | Gegner | Seed | Start | Bisher | Neu |
|---|---|---:|---|---|---|
| Südbrücke | Westbund | 41 | Standard | Westbund 10:55 | Schattenfront 13:31 |
| Südbrücke | Westbund | 41 | getauscht | Westbund 9:00 | Westbund 12:05 |
| Südbrücke | Westbund | 73 | Standard | Offen 15:00 | Schattenfront 9:43 |
| Südbrücke | Westbund | 73 | getauscht | Westbund 13:18 | Schattenfront 9:45 |
| Goldbucht | Westbund | 41 | Standard | Westbund 7:43 | Westbund 7:30 |
| Goldbucht | Westbund | 41 | getauscht | Westbund 7:05 | Westbund 7:07 |
| Goldbucht | Westbund | 73 | Standard | Westbund 7:28 | Schattenfront 7:43 |
| Goldbucht | Westbund | 73 | getauscht | Westbund 7:28 | Schattenfront 7:11 |
| Weites Land | Westbund | 41 | Standard | Schattenfront 14:03 | Schattenfront 10:55 |
| Weites Land | Westbund | 41 | getauscht | Westbund 7:32 | Westbund 7:32 |
| Weites Land | Westbund | 73 | Standard | Schattenfront 9:15 | Schattenfront 9:08 |
| Weites Land | Westbund | 73 | getauscht | Westbund 7:07 | Westbund 7:09 |
| Goldbucht | Westbund | 101 | Standard | Westbund 8:19 | Westbund 11:40 |
| Goldbucht | Westbund | 101 | getauscht | Westbund 11:31 | Westbund 9:34 |

## Tests

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=shadow --opponent=west --aiseed=73 --speed=8 --duration=900 --verlauf --combat-report
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/shadow_counter_check.gd -- --map=41
```

`--arena=land` und `--arena=bridge` wählen die anderen Karten. `--swap-starts` tauscht die Startplätze. `--no-west-counter` deaktiviert die neue Strategie im Test. `COMBAT` zählt durch Gegner vernichtete und am Ende verbleibende Kampfeinheiten je Typ. `VERLAUF` liefert die Verluste an Sammlern und Schlüsselgebäuden. Das Protokoll zählt auch wiederaufgebaute und erneut verlorene Gebäude.
