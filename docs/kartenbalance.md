# Kartenbalance und KI im freien Gefecht

Die Folgeserie zur [Überfallabwehr auf Hohlweg, Zwei Furten und Kreuzpass](handkarten-balance.md) untersucht drei weitere Karten mit denselben fünf Seeds.

Die [90 Einzelpartien](kartenbalance.csv) umfassen drei Karten, jede der drei Paarungen, fünf neue KI-Seeds und beide Startseiten. Die Schattenfront gewinnt 33 Spiele, die Rote Allianz 26 und der Westbund 24. Sieben Partien erreichen das Zeitlimit. Auf Goldbucht teilen sich Westbund und Schattenfront die Siege. Die größte Differenz über alle Karten bleibt zwischen Rot und der Schattenfront.

## Paarungen

Jede Zelle zeigt die Siege der ersten Partei, die Siege der zweiten und die offenen Spiele.

| Duell | Weites Land | Goldbucht | Südbrücke | Gesamt |
|---|---:|---:|---:|---:|
| Westbund gegen Rote Allianz | 6 / 4 / 0 | 2 / 6 / 2 | 2 / 6 / 2 | 10 / 16 / 4 |
| Rote Allianz gegen Schattenfront | 4 / 6 / 0 | 3 / 6 / 1 | 3 / 7 / 0 | 10 / 19 / 1 |
| Schattenfront gegen Westbund | 6 / 3 / 1 | 5 / 5 / 0 | 3 / 6 / 1 | 14 / 14 / 2 |

Der erste Platz der Kartenvorlage gewinnt 36 Spiele, der zweite 47. In 22 von 45 Hin- und Rückspielpaaren gewinnt dieselbe Fraktion beide Spiele. In 16 Paaren wechselt der Sieger, sieben Paare enthalten eine offene Partie. Beim Wechsel der Startseite bleiben Fraktionen, Spielerreihenfolge und Seed gleich. Die kleinen Fallzahlen pro Karte erlauben keine verlässliche Aussage über einen dauerhaften Startvorteil.

## Ergebnisse nach KI-Seed

Die Zellen enthalten Siege, Niederlagen und offene Spiele. Jede Partei spielt zwölfmal pro Seed.

| Seed | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| 3011 | 6 / 6 / 0 | 6 / 6 / 0 | 6 / 6 / 0 |
| 4001 | 5 / 4 / 3 | 5 / 5 / 2 | 5 / 6 / 1 |
| 5003 | 5 / 7 / 0 | 7 / 5 / 0 | 6 / 6 / 0 |
| 6007 | 3 / 8 / 1 | 4 / 7 / 1 | 10 / 2 / 0 |
| 7013 | 5 / 5 / 2 | 4 / 6 / 2 | 6 / 4 / 2 |
| Gesamt | 24 / 30 / 6 | 26 / 29 / 5 | 33 / 24 / 3 |

Seed 6007 fällt mit zehn Siegen der Schattenfront auf. Bei den anderen vier Seeds erreicht sie fünf bis sechs Siege. Die Seeds dienten auch zur Auswahl der Baufolge und der Angriffstaktik. Sie sind keine unabhängige Bestätigung der gewählten Abstimmung auf unbekannten Partien.

## Wirtschaft und Produktion

Bei [23ba8ec](https://github.com/technicusterminus/Stahlfront/commit/23ba8ec) schickte ein geringer Eisenmangel zeitweise sämtliche Sammler zum selben Rohstoff. Der Westbund und die Rote Allianz verteilen bei mindestens 9.000 Credits die Rohstoffaufträge jetzt auf einzelne Fahrer. Bei weniger als 180 Eisen kann ein zweiter Fahrer helfen. Die Auswahl im freien Gefecht verwirft vor der Auslosung Einheiten, für die Rohstoffe oder die Rücklage für das nächste Gebäude fehlen.

Bei Seed 3011 hatten Rot und Westbund vor der Änderung in 7 von 96 Messungen keinen Sammler mit Nachschubauftrag. Danach waren es 0 von 106. Über alle fünf Seeds waren es 0 von 506. Die Auswertung zählt pro Partei die minütlichen Protokolle mit mindestens vier Sammlern und mindestens 9.000 Credits. Sie erfasst die Aufträge, nicht die tatsächliche Ankunft der Ladung. Ein Ergebnis für die ursprüngliche Version liegt nur für 3011 vor.

## Entscheidungen nach Gelände

- **Küste.** Beim Westbund konnte ein Abfangbefehl die gesamte Flottenplanung unterbrechen. Die KI verteilt nahe Schiffe auf gesichtete Angreifer, die Sammler oder Gebäude bedrohen. Pro Ziel teilt sie höchstens zwei Abfänger ein. Verbleibende Schiffe können bei ausreichender Stärke auslaufen.
- **Brücken und Dämme.** Rot zieht bei zwei fertigen Lagern und ausreichendem Budget die Technik vor. Außerhalb eines Basisalarms spart die KI Stahl für das Propagandazentrum und die erste Haubitze. Bei Seed 3011 gab es vorher in keinem der vier Brückenspiele mit Rot Haubitzen, danach in allen vier. In der gesamten Serie verzeichnete der Gefechtsbericht sie in allen 20 Brückenspielen mit Rot.
- **Verstärkung gegen den Westbund.** Eine zweite rote Kaserne setzt eine volle Ausbildungswarteschlange, zwei Lager, ein Panzerwerk, ausreichenden Strom und freie Mittel voraus. Sie wird auf Karten mit Damm nach der ersten Welle gebaut. Auf offenem Gelände bleibt die normale Baufolge erhalten.
- **Mobile Vorhut.** Gegen den Westbund rückt die Schattenfront am Übergang gemeinsam aus, sobald nach Abzug der Wachen mindestens die sechsfache Mindeststärke einer Welle bereitsteht. Kleinere Gruppen können weiterhin eine schnelle Vorhut schicken.

### Gezielte Vergleiche

Jede Variante wurde mit denselben fünf Seeds auf beiden Startseiten getestet. Die folgenden Zahlen gelten aus Sicht der angepassten Partei gegen den Westbund und geben Siege, Niederlagen und offene Spiele an.

| Variante | Weites Land | Südbrücke |
|---|---:|---:|
| Rot mit regulärer Baufolge | **4 / 6 / 0** | 2 / 6 / 2 |
| Rot mit zusätzlicher Kaserne nach dem Ausmarsch | 1 / 9 / 0 | **6 / 2 / 2** |
| Rot mit Ausbau ab einer Minute vor dem Ausmarsch | 7 / 3 / 0 | – |
| Schattenfront mit gestaffelter Vorhut | – | 1 / 9 / 0 |
| Schattenfront mit 20 statt 60 Sekunden bis zum geplanten Nachrücken | – | 2 / 8 / 0 |
| Schattenfront mit gemeinsamem Vorstoß großer Gruppen | – | **3 / 6 / 1** |

Auf Weites Land lag die reguläre Baufolge am nächsten an einer ausgeglichenen Bilanz. Auf der Südbrücke wurden die beiden Schwächen der ersten Testreihe gegen den Westbund gezielt angegangen. Bei Rot wechselte der Vorteil die Seite. Die Differenz von vier Siegen blieb dort bestehen.

## Nachstellen

Die [Angriffsstile](angriffsmarsch.md) liefen in Godot 4.7.2 auf mittlerer Schwierigkeit, mit 30 festen Bildern pro Sekunde und achtfacher Spielgeschwindigkeit bis zum Sieg oder bis Minute 15. Die KI-Seeds ändern die Spielentscheidungen bei festen Kartenvorlagen. Godot lief ohne Fenster und Ton.

```powershell
./tools/offensive_balance.ps1 -Seeds 3011,4001,5003,6007,7013 -Parallel 8
```

Die CSV enthält pro Kombination nur das Ergebnis der gewählten Regeln. Die Spalte `swapped` markiert mit 1 den Platztausch. `red_artillery` addiert überlebende und verlorene Haubitzen. `samples` und `samples_without_supply` zählen die oben beschriebenen Wirtschaftsmessungen. Die letzten beiden Spalten enthalten die Zahl der Einheiten beim ersten Ausmarsch gemäß Wellenprotokoll, bei fehlender Meldung null.

Die 90 Ergebnisse stammen aus der ersten vollständigen Serie mit den Änderungen an Produktion, Flotte und Wirtschaft. Für die beiden betroffenen Brückenpaarungen ersetzen die jeweils zehn Spiele mit den übernommenen Varianten die ursprünglichen Ergebnisse. 18 vorherige Partien mit Seed 3011 und 50 zusätzliche Variantenläufe ergeben zusammen mit der Serie 158 abgeschlossene Partien. Elf durch einen zwischenzeitlichen Skriptfehler blockierte Starts wurden vollständig wiederholt. Der Test bricht jetzt bei fehlender KI direkt ab.

## Prüfung nach der Zusammenführung

Nach der Übernahme der C++-Optimierung und der zusätzlichen Karten aus [be467c6](https://github.com/technicusterminus/Stahlfront/commit/be467c6) wurden acht weitere Kontrollspiele mit neu gebauter Erweiterung durchgeführt. Beide Startseiten lieferten auf der Südbrücke mit Seed 3011 für Rot und Schattenfront gegen den Westbund, auf Goldbucht mit Seed 4001 für Westbund gegen Rot und auf Weites Land mit Seed 6007 für Rot gegen Schattenfront dasselbe Ergebnis und dieselbe Spielzeit wie in der Tabelle. Die drei neu hinzugekommenen Karten waren nicht Teil dieser Serie.

Der Vergleich von C++ und Skript auf Goldbucht mit Seed 41 und 180 zusätzlichen Einheiten ergab nach 600 Takten dieselbe Prüfsumme. Die Tests für Strategie, Vorhut, Küstenabwehr und Großgefechte bestanden auch nach der Zusammenführung. Der fensterlose Renderer meldete in der Testreihe fehlende Materialien. Die Grafik war nicht Gegenstand der Prüfung.
