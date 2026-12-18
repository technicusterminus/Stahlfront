# Abwehr mobiler Überfälle auf drei Handkarten

## Was die KI anders macht

* **Alarm am eigenen Verladepunkt.** Die rote KI gab selbst bei einem Treffer direkt neben den Wachen deren Posten frei. Jetzt behalten sie Position und Ziel. Ein sichtbarer Angreifer auf einen eigenen Lkw oder ein Lager hat Vorrang vor einem gegnerischen Sammler. Bei einem anderen Alarm wird die Reserve wieder frei.
* **Entfernte Vorkommen.** In den Diagnosepartien war die nächste Verteidigung beim ersten Verlust auf Hohlweg über 50 Meter entfernt. Bei ausreichender Reserve besetzt Rot zwei Ladeplätze und sichert die Anfahrt mit bis zu drei weiteren Soldaten. Zum Abfangen zählt die Zeit bis zum ersten möglichen Schuss. Bereits gebundene Angriffstrupps bleiben im Einsatz.
* **Freie Flanke.** Auf Kreuzpass verlor Rot gegen den Westbund bei Seed 3011 auf der Standardseite fünf Lager zwischen Sekunde 155 und 222. Im Duell auf einer größeren Karte prüft die KI jetzt, ob sie die umkämpfte Mitte umgehen und einen sichereren Bauplatz erreichen kann. Gegen den Westbund bildet sie bei ausgelasteter Kaserne früher Ersatz aus.

## Ergebnisse

Die [90 Einzelpartien](handkarten-balance.csv) enthalten zu jeder Paarung und Karte fünf Hin- und Rückspiele. Die Zahlen stehen für Siege der erstgenannten Partei / Siege der zweiten Partei / offen nach 15 Minuten.

| Duell | Hohlweg | Zwei Furten | Kreuzpass | Gesamt |
|---|---:|---:|---:|---:|
| Westbund gegen Rot | 2 / 8 / 0 | 4 / 4 / 2 | 6 / 4 / 0 | 12 / 16 / 2 |
| Rot gegen Schattenfront | 6 / 4 / 0 | 1 / 9 / 0 | 5 / 3 / 2 | 12 / 16 / 2 |
| Schattenfront gegen Westbund | 5 / 5 / 0 | 3 / 7 / 0 | 5 / 5 / 0 | 13 / 17 / 0 |

Rot erzielt 28 Siege bei 28 Niederlagen und vier offenen Spielen. Westbund und Schattenfront kommen jeweils auf 29 Siege, 29 Niederlagen und zwei offene Spiele. Der erste Startplatz gewinnt 49 Spiele, der zweite 37. Bei 26 von 45 Paaren gewinnt dieselbe Partei beide Spiele. Bei 15 wechselt der Sieger, vier enthalten eine offene Partie. Die Weglängen zu den neun nächsten Vorkommen unterscheiden sich auf Hohlweg um 2,8 %, auf Zwei Furten um 4,2 % und auf Kreuzpass um 3,2 %.

## Vergleich der Entwicklungsstände

Vor den Änderungen gab es zwölf Kontrollspiele gegen die Schattenfront mit 3011 und 4001 auf allen drei Karten und beiden Seiten. Bis Minute fünf verlor Rot 15 Lkw, davon zwölf durch Kradräuber. Mit der fertigen Abwehr waren es in denselben zwölf Fällen vier Lkw, davon zwei durch Kradräuber. Aus neun Siegen wurden acht Siege und ein offenes Spiel.

Die erste vollständige Serie enthielt bereits die Alarmkorrektur und die Abfangtrupps. Die Tabelle vergleicht ihre 60 Spiele mit roter Beteiligung mit dem Endstand. Gezählt sind Verluste bis einschließlich Minute fünf.

| Kennzahl | Erste Serie | Endstand |
|---|---:|---:|
| Rote Lkw durch Gegner | 172 | 114 |
| Davon durch Kradräuber | 31 | 17 |
| Davon durch Sandviper | 116 | 90 |
| Rote Versorgungsdepots | 34 | 1 |
| Siege Rot im gesamten Spiel | 25 | 28 |

Auf Kreuzpass gegen West verschwanden alle 34 frühen Depotverluste. Allein das Flankenlager brachte noch keinen Sieg. Mit früherem Ersatz aus der zweiten Kaserne gewann Rot vier von zehn Spielen. Auf Zwei Furten behandelt Rot getrennte Flussabschnitte wie Engstellen und reserviert bei gesicherter Produktion Stahl für Feuerunterstützung. Gegen West stieg die Zahl der Siege gegenüber der Variante mit Außenwache allein von zwei auf vier.

**Offene Schwächen.** Auf Zwei Furten gegen die Schattenfront fielen die frühen Lkw-Verluste von 15 auf sechs. Dennoch gewann Rot nur einmal. Auch über alle drei Karten verlor Rot gegen die Schattenfront bis zum Spielende mehr Lkw als in der ersten Serie (524 gegenüber 494). Auf Hohlweg gewinnt Rot achtmal gegen West. Die Gesamtbilanz reicht deshalb nicht als Beleg für ausgeglichene Karten.

Insgesamt liefen 246 Duelle einschließlich Kontrollspielen und Zwischenständen. Die 90 Wertungsspiele kombinieren die jeweils letzten Läufe mit der wirksamen Endlogik. Unveränderte Paarungen wie Schattenfront gegen West wurden übernommen. Dieselben fünf Seeds dienten zur Abstimmung und Auswertung. Eine unabhängige Bestätigung mit neuen Seeds steht aus. Die Protokolle enthalten keine Skriptfehler. Der fensterlose Betrieb meldete wiederholt fehlendes Material und bei zwei Programmenden noch belegte Ressourcen. Die Darstellung wurde nicht geprüft.

## Wiederholen

```powershell
./tools/offensive_balance.ps1 -HandMaps -Seeds 3011,4001,5003,6007,7013 -Parallel 7
```

Godot 4.7.2 lief ohne Fenster und Ton mit 30 festen Bildern pro Sekunde und achtfachem Spieltempo. Beide KIs spielten auf mittlerer Stufe. Beim Seitenwechsel blieben KI-Seed und Spielerreihenfolge gleich. Kreuzpass wurde mit zwei gegenüberliegenden Startplätzen gespielt. In der CSV bedeutet `swapped=1` vertauschte Startplätze. Die Verlustspalten zählen bis einschließlich Sekunde 300 gegnerisch verursachte rote Lkw-Verluste, darunter die durch Kradräuber und Sandviper, sowie verlorene rote Versorgungsdepots einschließlich Ersatzbauten. Das Einkommen stammt aus dem ersten Wirtschaftsbericht ab Sekunde 300. Ohne rote Beteiligung bleiben diese Felder leer.

Die Einzelprüfungen in `tools/red_escort_check.gd` testen mit `--opponent=shadow` oder `--opponent=west` die Zielwahl, Waffenruhe, Eilverladung und Freigabe. Mit `--flank` prüfen sie stattdessen den zweiten Bauplatz auf Kreuzpass. Für die Gegenseite jeweils `--swap-starts` ergänzen.
