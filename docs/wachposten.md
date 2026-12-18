# Wachposten im Gefecht

Wähle bewaffnete Einheiten, drücke **V** und klicke auf das Gelände. Der Vorteil gilt im Stand bis drei Meter um den zugewiesenen Posten. Bei Gruppen zählt der eigene Platz in der Formation. Die Befehlsleiste erklärt die passenden Vorteile für die ausgewählten Einheiten.

| Partei | Einsatz | Wirkung |
|---|---|---|
| Westbund | Geschützte Bodenfahrzeuge an einer Zufahrt aufstellen | Die Schildladung beginnt drei Sekunden nach dem letzten Treffer, im Schildnetz nach 1,5 Sekunden. Das ist jeweils eine Sekunde früher. |
| Rote Allianz | Paarweise ausgebildete Infanterie einen Durchgang sichern lassen | Nach der üblichen Feuerpause von 1,5 Sekunden baut sich der Druck 40 % schneller ab. |
| Schattenfront | Tarnfähige Infanterie neben einer Route in Stellung bringen | Eine Sekunde Stillstand genügt für die Tarnung. Nach einem Schuss kommen weiterhin drei Sekunden Wartezeit hinzu. |

Bei Beschuss ohne Ziel oder nach Zielverlust suchen Wachen beim nächsten Simulationsschritt erneut. Reichweite, Tarnung und Nachladezeiten gelten weiterhin. Ein laufender Marsch hat Vorrang. Die Regeln gelten für Spieler und KI. Für gemeinsame Partien sollten alle dieselbe Spielversion verwenden.

## Gefechtsprüfung

Je Paarung zwei freie KI-Partien auf mittlerer Schwierigkeit, mit und ohne `--swap-starts`. Die Zeiten geben den Sieg in Spielminuten und Sekunden an. Die sechs Partien prüfen das Zusammenspiel der Systeme und erlauben kein Urteil über die gesamte Balance.

| Karte und Paarung | Seed | Standard | Getauscht |
|---|---:|---|---|
| Goldbucht · Schattenfront gegen Westbund | 101 | Schattenfront 8:00 | Schattenfront 9:36 |
| Weites Land · Westbund gegen Rote Allianz | 211 | Westbund 9:40 | Rote Allianz 9:17 |
| Südbrücke · Rote Allianz gegen Schattenfront | 211 | Schattenfront 9:38 | Schattenfront 13:59 |

Der Kontakttest mit 400 Einheiten prüfte Schüsse, Treffer und native Bewegung über 150 Schritte. Die Tests für Taktik, Wachen, Deckung, Truppenbefehle, Gruppenbefehle, Küstenabwehr und Angriffswellen bestanden ebenfalls. Beim Laden setzten 120 von 120 Einheiten den Marsch fort. Der Dummy-Renderer meldete fehlende Materialien und einzelne Tests meldeten beim Beenden noch belegte Ressourcen.

## Sichtberechnung

Die Sichtkreise werden zeilenweise in Achterblöcken in die Sicht- und Erkundungskarten geschrieben. Der letzte Block darf den vorigen überlappen. Kurze Zeilen bleiben beim Einzelzugriff. Der Test prüft die beiden Karten gegen eine unabhängige Berechnung, auch an Kartenrändern und an Radiusgrenzen.

| Einheiten | Referenz bfbcfb2 | Mit Blockzugriff |
|---|---:|---:|
| 200 | 2,82 ms | 1,49 ms |
| 400 | 5,78 ms | 3,09 ms |

Median aus je drei Durchläufen mit sechs Sichtmessungen pro Größe, Godot 4.7.2 ohne Fenster, feste 60 Schritte pro Sekunde, native Suche aktiv. Die Zeiten betreffen das Eintragen der Sichtkreise. Grafik und Bildrate wurden nicht gemessen. Die Prüfsummen für Marsch und Zielsuche blieben gleich. Der alte Test erwartete beim Ducken eine gestauchte Figur im normalen Gang. Der neue Test prüft geduckten Gang mit zwei Geschwindigkeiten, geduckten Stand, Schießen aus der Deckung und den Wechsel zurück zum normalen Schuss und Leerlauf.

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --require-native
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script res://tools/post_check.gd
```
