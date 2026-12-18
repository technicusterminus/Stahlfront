# Drei Angriffsstile

Wähle bewaffnete Einheiten, drücke **A** und klicke auf einen Punkt im Gelände. Der Hinweis am Angriffsmarsch zeigt die passenden Manöver der Auswahl. Die Regeln gelten für Menschen und KI. Normale Marschbefehle und direkte Angriffe bleiben unverändert.

## Westbund – Präzisionsangriff

Gib einem Panzer einen direkten Angriffsbefehl auf ein wichtiges Ziel und schicke die Begleittruppe per Angriffsmarsch nach vorn. Bei der Zielaufnahme prüfen Bodentruppen ohne Mindestreichweite die Angriffsziele eigener Kameraden im Umkreis von zehn Metern. Ein direkt befohlenes Ziel hat Vorrang. Sonst bevorzugen sie unter den bereits angegriffenen Fahrzeugen das mit dem kleinsten verbleibenden Lebensanteil, sofern es beschädigt ist. Ein bei der normalen Suche gewähltes Ziel mit Miras Markierung bleibt erhalten.

Ohne ausdrücklichen Angriffsbefehl müssen beide Schützen das gemeinsame Ziel selbst erfassen und erreichen können. Reicht die Salve des Kameraden rechnerisch bereits für die verbleibenden Lebens- und Schildpunkte, sucht sich der zweite Schütze kein zusätzliches Gruppenziel bei diesem Gegner. Die Schätzung verwendet Grundschaden, Salvenlänge und Rüstung. Beide Schützen können unabhängig dasselbe Ziel wählen. Bereits laufende Salven werden nicht umgelenkt.

## Rote Allianz – Durchbruchswelle

Schicke Volksgrenadiere und Panzerfaust-Trupps zusammen mit Bär, Drache oder Koloss los. Für den Vorstoß braucht jede Einheit vier weitere eigene Grenadiere oder Panzerfaust-Trupps in sieben Metern Umkreis. Die Formation prüft diesen Zusammenhalt etwa einmal pro Sekunde.

Auf dem Weg zum Angriffspunkt halten die Einheiten zum Zielen und Feuern und rücken in den Ladepausen weiter vor. Bei 65 Prozent ihrer Waffenreichweite gehen sie zum normalen Gefecht über. Niedergehaltene Soldaten machen beim Vorstoß nicht mit. Ein einzelner Panzer hält wie bisher zum Schießen an.

## Schattenfront – Mobiler Hinterhalt

Lege den Angriffsmarsch von Kradräubern oder Technicals quer über eine gegnerische Nachschubroute. Hänge mit **Umschalt + Rechtsklick** einen normalen Rückweg an. Während der Fahrt priorisieren die Schützen gegnerische Sammler in Reichweite. Der Fahrer folgt der Route, auch wenn der Sammler abdreht. Mit einem weiteren Wegpunkt feuern sie auch im Vorbeifahren auf andere Ziele. Fehlen sowohl Sammler in Reichweite als auch ein weiterer Wegpunkt, halten sie zum Kampf wie der restliche Verband an.

Bei einem einzelnen Angriffspunkt hält die Eskorte auch dann an, wenn sie zuerst ein bewaffnetes Ziel in Reichweite erfasst. Ein Sammler hinter dieser Front ist also ein Grund, die Route ausdrücklich mit einem zweiten Wegpunkt zu planen. Wer einen bestimmten Gegner verfolgen will, gibt einen direkten Angriffsbefehl. Ein Rückzug wird nur gefahren, wenn er Teil der Route ist.

## Prüfung

Der Manövertest verwendet echte Einheiten in einer Spielszene. Er prüft unter anderem die Ziele von Mira, Tarnung, geschützte Einheiten, die Salvenabschätzung, den Vorstoß mit und ohne Begleiter, den Feuerhalt sowie Überfälle mit und ohne Rückweg. Weitere Prüfungen betreffen Wachen, Taktik, Deckung, Formationen, Laden einer laufenden Gruppenbewegung, Küstenabwehr, Angriffswellen und ein Gefecht mit 400 Einheiten.

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script res://tools/offensive_check.gd
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=shadow --opponent=west --aiseed=101 --speed=8 --duration=900 --verlauf --combat-report --economy-log
```

Für die andere Startseite `--swap-starts` anhängen. Die beiden weiteren Paarungen verwenden `land` mit `west` gegen `red` und `bridge` mit `red` gegen `shadow`. Der Test lief mit Godot 4.7.2 auf mittlerer Schwierigkeit. Die Partien enden bei Sieg oder nach 15 Spielminuten. Die wenigen Duelle prüfen das Zusammenspiel der Manöver und reichen für eine allgemeine Balancebewertung nicht aus.

| Schauplatz | Seed | Standard | Getauscht |
|---|---:|---|---|
| Goldbucht | 101 | Westbund 14:28 | Schattenfront 7:35 |
| Weites Land | 211 | Westbund 11:38 | Rote Allianz 8:41 |
| Südbrücke | 211 | Schattenfront 10:02 | Offen 15:00 |

Gegenüber dem [Stand vor den neuen Angriffen](wachposten.md) verliert die Schattenfront den Standardsieg auf Goldbucht. Auf der Südbrücke erreichte sie getauscht zuvor nach 13:59 den Sieg. Die letzte Änderung am Verhalten der Schattenfront betraf nur die beiden Paarungen mit ihrer Beteiligung. Diese wurden erneut gespielt. Die Tests liefen ohne Fenster und Ton. Der Dummy-Renderer meldete fehlende Materialien, beim Beenden blieben teilweise Ressourcen belegt. Die grafische Darstellung wurde nicht geprüft.
