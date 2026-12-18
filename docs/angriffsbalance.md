# Balance der Angriffsstile

Die [Folgeserie mit fünf weiteren Seeds](kartenbalance.md) untersucht die Versorgung, den Flotteneinsatz und die Angriffsplanung auf beiden Startseiten.

In 36 KI-Partien gewinnt die Schattenfront zwölfmal, der Westbund elfmal und die Rote Allianz zehnmal. Drei Spiele bleiben offen. Die Gesamtzahlen liegen eng beieinander, doch die Karten und die beiden KI-Seeds zeigen deutliche Unterschiede.

## Duelle nach Karte

Jede Zelle nennt die Siege der ersten Partei, die Siege der zweiten Partei und die offenen Spiele.

| Duell | Weites Land | Goldbucht | Südbrücke | Gesamt |
|---|---:|---:|---:|---:|
| Westbund gegen Rote Allianz | 3 / 1 / 0 | 0 / 3 / 1 | 3 / 0 / 1 | 6 / 4 / 2 |
| Rote Allianz gegen Schattenfront | 3 / 1 / 0 | 2 / 2 / 0 | 1 / 3 / 0 | 6 / 6 / 0 |
| Schattenfront gegen Westbund | 3 / 1 / 0 | 2 / 2 / 0 | 1 / 2 / 1 | 6 / 5 / 1 |

Auf Goldbucht bleibt der Westbund gegen Rot sieglos, auf der Südbrücke Rot gegen den Westbund. Auf Weites Land gewinnt jede Fraktion gegen einen Gegner dreimal und gegen den anderen einmal. Der erste Kartenstart gewinnt 19 Spiele, der zweite 14. In neun der 18 Hin- und Rückspielpaare gewinnt dieselbe Fraktion beide Spiele. In sechs Paaren wechselt der Sieger. Drei Paare enthalten eine offene Partie.

## Vorher und nachher

Die Werte stehen für Siege, Niederlagen und offene Spiele pro Partei.

| Partei | 1009 bisher | 1009 neu | 2027 neu |
|---|---:|---:|---:|
| Westbund | 8 / 2 / 2 | 7 / 4 / 1 | 4 / 6 / 2 |
| Rote Allianz | 3 / 8 / 1 | 7 / 4 / 1 | 3 / 8 / 1 |
| Schattenfront | 5 / 6 / 1 | 3 / 9 / 0 | 9 / 2 / 1 |

Gegen den Westbund verbessert sich Rot bei Seed 1009 von null Siegen und fünf Niederlagen auf zwei Siege und drei Niederlagen bei jeweils einer offenen Partie. Die Schattenfront verliert bei diesem Seed gegenüber dem Ausgangsstand zwei Siege in der Gesamtbilanz. Sie gewinnt bei Seed 2027 neun ihrer zwölf Spiele. Zwei Seeds reichen nicht aus, um langfristig gleiche Siegchancen abzuleiten.

### Verluste bis einschließlich Sekunde 420

Gezählt werden durch Gegner zerstörte eigene Sammler und Schlüsselgebäude laut Gefechtsprotokoll über jeweils zwölf Partien. Erneute Verluste nach Wiederaufbau zählen mit. Die Zahlen gewichten weder Baukosten noch die Unterschiede zwischen den Wirtschaftssystemen.

| Partei | 1009 bisher | 1009 neu | 2027 neu |
|---|---:|---:|---:|
| Westbund | 157 | 160 | 154 |
| Rote Allianz | 224 | 227 | 221 |
| Schattenfront | 244 | 260 | 165 |

## Warum diese Regeln?

**Westbund.** Zwei einzelne Salven konnten jeweils zu schwach sein, zusammen aber ein Fahrzeug ausschalten. Trotzdem zog es einen dritten Schützen an. Der Trupp addiert jetzt pro Ziel alle sofort verfügbaren Schüsse und die Restschüsse laufender Salven. Rüstung, Schadensboni und Schild gehen in die Abschätzung ein. Ein direkter Angriffsbefehl behält Vorrang. Die normale Zielsuche kann unabhängig denselben Gegner wählen.

**Rote Allianz.** Die Welle rückte beim Nachladen auch dann zum Marschziel vor, wenn ihr Gegner hinter ihr stand. Jetzt prüft sie die Richtung zum Kontakt und geht bei seitlichem oder rückwärtigem Kontakt zum regulären Kampf über. Eine zusätzliche Lagerwache in der ersten Angriffswelle gegen den Westbund brachte in sechs Partien mit Seed 1009 dieselbe Bilanz wie ohne Wache. Bis Sekunde 420 verlor Rot mit Wache 148 Sammler und Schlüsselgebäude durch Feindeinwirkung, ohne Wache 130. Die Wache entfällt.

**Schattenfront.** Auf Weites Land gegen den Westbund mit Seed 1009 von der Standardseite endete ein zusätzlicher Halt bei einer Wache hinter einem Sammler mit einer Niederlage nach 8:41. Ohne diesen Halt gewann die Schattenfront nach 8:32. Ein genereller Vorrang für beladene Sammler führte dort zu einer Niederlage nach 8:24. Darum gilt die Frachtpriorität nur für geplante Durchfahrten mit Folgewegpunkt. Ohne Ausfahrt bleibt das nächste erreichbare Fahrzeug unter den Sammlern das Ziel des Überfalls. Der Kontrollfall endet wieder mit einem Sieg nach 8:32. Die normalen KI-Beutezüge per Direktbefehl verwenden diese Zielwahl nicht.

Die [Bedienung der drei Manöver](angriffsmarsch.md) bleibt gleich. Die Änderungen betreffen weder Einheitenwerte noch Karten oder bestimmte Seeds.

## Versuchsaufbau

Alle drei Paarungen spielen auf Weites Land, Goldbucht und Südbrücke. Pro KI-Seed laufen 18 Partien. Im Rückspiel tauschen die Parteien ihre Startplätze, die Spielerreihenfolge bleibt fest. Die Kartenvorlagen und der Startwert für die Szenenerzeugung bleiben gleich. Die KI verwendet in beiden Spielen eines Paars denselben Seed. Jeder Seed ist damit eine eigene Serie, die Rückspiele sind keine unabhängigen Zufallsstichproben.

- Ausgangspunkt ist [69f46bc](https://github.com/technicusterminus/Stahlfront/commit/69f46bc). Für Seed 1009 gibt es einen direkten Vergleich mit diesem Stand. Seed 2027 prüft die Übertragbarkeit. Für ihn liegt kein Vorher-Lauf vor.
- Godot 4.7.2, mittlere KI, 30 feste Bilder pro Sekunde, achtfache Spielgeschwindigkeit. Die Simulation endet bei Sieg oder nach 15 Spielminuten. Offen bedeutet, dass die Partie das Zeitlimit erreicht hat.
- Die Tabelle enthält die 18 ursprünglichen und die 36 gewerteten Partien. Die Versuche zur Zielwahl und zur Lagerwache sind separat ausgewertet. Die Duelle Westbund gegen Rot bleiben bei Änderungen an der Schattenfront unverändert.

Die vollständige Serie lässt sich im Projektverzeichnis in PowerShell wiederholen. Über `-Godot` lässt sich der Pfad zur ausführbaren Datei angeben. Die einzelnen Protokolle und die Ergebnistabelle `duelle.csv` landen in einem neuen Unterordner von `.godot`.

```powershell
./tools/offensive_balance.ps1 -Seeds 1009,2027 -Parallel 3
```

## Einzelpartien

Die Zeiten sind Spielminuten und Sekunden. Der Start bezieht sich auf die Reihenfolge der genannten Fraktionen.

| Karte | Duell | Start | 1009 bisher | 1009 neu | 2027 neu |
|---|---|---|---|---|---|
| Südbrücke | Rote Allianz gegen Schattenfront | Standard | Schattenfront 10:04 | Schattenfront 10:04 | Schattenfront 9:19 |
| Südbrücke | Rote Allianz gegen Schattenfront | getauscht | Schattenfront 10:10 | Rote Allianz 14:24 | Schattenfront 9:15 |
| Südbrücke | Schattenfront gegen Westbund | Standard | Westbund 12:20 | Westbund 12:20 | Schattenfront 12:20 |
| Südbrücke | Schattenfront gegen Westbund | getauscht | Schattenfront 14:56 | Westbund 11:46 | Offen 15:00 |
| Südbrücke | Westbund gegen Rote Allianz | Standard | Westbund 10:34 | Westbund 10:17 | Westbund 11:16 |
| Südbrücke | Westbund gegen Rote Allianz | getauscht | Westbund 11:08 | Offen 15:00 | Westbund 13:16 |
| Goldbucht | Rote Allianz gegen Schattenfront | Standard | Rote Allianz 11:04 | Rote Allianz 9:32 | Schattenfront 12:03 |
| Goldbucht | Rote Allianz gegen Schattenfront | getauscht | Schattenfront 11:44 | Rote Allianz 10:36 | Schattenfront 9:28 |
| Goldbucht | Schattenfront gegen Westbund | Standard | Westbund 7:24 | Westbund 7:15 | Schattenfront 8:07 |
| Goldbucht | Schattenfront gegen Westbund | getauscht | Schattenfront 7:26 | Schattenfront 7:26 | Westbund 12:33 |
| Goldbucht | Westbund gegen Rote Allianz | Standard | Offen 15:00 | Rote Allianz 9:08 | Rote Allianz 12:05 |
| Goldbucht | Westbund gegen Rote Allianz | getauscht | Westbund 9:02 | Rote Allianz 9:49 | Offen 15:00 |
| Weites Land | Rote Allianz gegen Schattenfront | Standard | Rote Allianz 9:25 | Rote Allianz 9:25 | Rote Allianz 12:08 |
| Weites Land | Rote Allianz gegen Schattenfront | getauscht | Rote Allianz 9:34 | Rote Allianz 9:38 | Schattenfront 8:28 |
| Weites Land | Schattenfront gegen Westbund | Standard | Offen 15:00 | Schattenfront 8:32 | Schattenfront 8:15 |
| Weites Land | Schattenfront gegen Westbund | getauscht | Westbund 8:13 | Westbund 8:13 | Schattenfront 7:09 |
| Weites Land | Westbund gegen Rote Allianz | Standard | Westbund 9:02 | Westbund 9:47 | Westbund 8:11 |
| Weites Land | Westbund gegen Rote Allianz | getauscht | Westbund 8:32 | Westbund 8:43 | Rote Allianz 8:58 |

## Weitere Prüfungen

Vor der Zusammenführung liefen 106 Partien. Zu den 54 tabellierten Spielen kamen 24 weitere Läufe aus der ersten Testserie mit verschiedenen Varianten der Schattenfront, sechs mit Lagerwache, vier zur isolierten Prüfung des Halts und 18 mit allgemeiner Frachtpriorität. Für die Endauswertung wurden alle 24 Begegnungen mit der Schattenfront noch einmal mit der eingeschränkten Frachtpriorität gespielt. Sie sind in den 36 gewerteten Partien enthalten.

Nach der Zusammenführung mit [d22b7e8](https://github.com/technicusterminus/Stahlfront/commit/d22b7e8) liefen sechs weitere Kontrollpartien mit der optimierten Kameradensuche. Westbund gegen Rot auf Goldbucht und Schattenfront gegen Westbund auf der Südbrücke verwendeten Seed 1009, Rot gegen Schattenfront auf Weites Land Seed 2027. Auf beiden Startseiten stimmten Sieger und Spielzeit in allen sechs Fällen mit der Tabelle überein. Diese Wiederholungen zählen nicht erneut für die Bilanz.

Alle neun Funktionsprüfungen bestanden. Sie umfassen Angriffsstile, Wachen, Taktik, Deckung, Truppenbefehle, Gruppenbewegung, Großgefecht, Küstenabwehr und Angriffswellen. Nach dem Laden fuhren 120 von 120 Einheiten weiter. Der Bewegungstest meldete bei 54.645 Schritten keine Abweichungen. Godot lief ohne Fenster und Ton. Der Dummy-Renderer meldete fehlende Materialien, beim Beenden blieben teilweise Ressourcen belegt. Die Darstellung wurde nicht geprüft.
