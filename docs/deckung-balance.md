# Felddeckung im KI-Gefecht

## Was geändert wurde

Bei Dauerfeuer setzte jeder geschützte Treffer die Pause vor der automatischen Verfolgung erneut auf 2,2 Sekunden. Das traf besonders die Roten mit 13 m Gewehrreichweite gegenüber 14 m bei West und Schatten. Jetzt startet die Pause nur bei einem gefundenen Ausweichziel. Nach ihrem Ablauf darf der Soldat wieder aufschließen. Der Schutz bleibt erhalten, solange das Hindernis in Schussrichtung steht.

Im kontrollierten Versuch auf Wolfsfjord steht ein gegnerischer Schütze 14 m entfernt. Nach einem ersten Treffer über 46 % der Lebenspunkte folgen alle 0,5 Sekunden weitere sechs Schadenspunkte. Alle drei Schützen erreichen die geschützte Seite der Kaserne. Der rote Schütze gab zuvor in vier Sekunden keinen Schuss ab und antwortet jetzt nach 2,63 Sekunden. Die beiden anderen feuern schon im ersten Takt. Mit Wachbefehl bleiben alle drei innerhalb von 3,5 m um den Posten.

## Vergleich

Sechs Ausgangslagen, je drei Varianten, normale KI, höchstens 20 Spielminuten. Bei Seed 73 sind die Startplätze vertauscht. Die Kontrollgruppe deaktiviert nur Felddeckung, alle anderen Taktikregeln bleiben aktiv. Die Spalte „Bisher“ verwendet die Logik von `1aba609` mit denselben Messzählern. Angegeben sind Sieger und Spielzeit. Die letzte Spalte zeigt je Seite geschützte Treffer im Verhältnis zu allen für Felddeckung infrage kommenden Treffern nach der Korrektur.

| Karte | Seed | Reihenfolge | Ohne | Bisher | Korrigiert | Geschützt / gesamt |
|---|---:|---|---|---|---|---|
| Südbrücke | 41 | Rot / Schatten | Schatten 9:04 | Schatten 9:04 | Schatten 9:04 | 2/72 · 0/25 |
| Südbrücke | 73 | West / Rot | West 10:38 | Rot 15:49 | Rot 15:49 | 5/772 · 18/522 |
| Goldbucht | 73 | Rot / Schatten | Rot 7:37 | Rot 9:30 | Rot 9:30 | 9/244 · 130/446 |
| Goldbucht | 41 | Schatten / West | West 7:17 | West 7:43 | West 7:43 | 62/267 · 48/225 |
| Weites Land | 73 | Schatten / West | West 10:59 | West 8:49 | West 8:49 | 144/361 · 128/506 |
| Weites Land | 41 | West / Rot | West 8:32 | West 9:49 | West 9:49 | 13/156 · 4/370 |

Die Korrektur änderte in diesen sechs Paarungen weder Sieger noch auf Sekunden gerundete Dauer gegenüber der bisherigen Regel. Die Wirkung auf das Gegenfeuer wurde im isolierten Reichweitentest gemessen. Gegenüber deaktivierter Deckung wechselte ein Sieger, auf der Südbrücke bei Seed 73. Mit Deckung gewann West dreimal, Rot zweimal und Schatten einmal.

Bei der Schattenfront waren 30,6 % der relevanten Treffer geschützt, beim Westbund 11,7 % und bei Rot 2,7 %. Auch Soldaten, die schon hinter einem Hindernis stehen, zählen mit. Die Schattenfront hatte den höchsten Schutzanteil und die wenigsten Siege. Karte, Gegner und Startseite variieren gemeinsam. Die sechs Szenarien erlauben daher keine belastbare Aussage über allgemeine Siegquoten. Die Schadensminderung bleibt für alle bei 28 %. Für eine weitere Abstimmung sind gespiegelte Starts je Karte und Seed sinnvoll.

## Nachspielen

```sh
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=bridge --faction=west --opponent=red --aiseed=73 --swap-starts --speed=8 --duration=1200 --cover-report
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 30 --script res://tools/cover_range.gd -- --map=48 --seed=41
```

Für die Kontrolle beim ersten Befehl `--no-cover` ergänzen. Karten heißen `land`, `bridge` und `coast`. Für den Wachposten beim zweiten Befehl `--guard` ergänzen. `searches` zählt Suchvorgänge, `goals` gefundene Ziele, `protected` geschützte Treffer und `saved` den rechnerischen Schadensabzug vor Begrenzung durch verbleibende Lebenspunkte. Ein gefundenes Ziel garantiert keine Ankunft.

Die beschleunigten KI-Läufe prüfen die Spiellogik. Der Dummy-Grafiktreiber meldete bei Wracks fehlende Materialien. Die gesonderte Wrackprüfung mit Vulkan bestand für alle sechs Varianten. Beim Beenden der Kontrollpartie auf Goldbucht mit Seed 73 meldete Godot noch belegte Ressourcen. Alle 18 Partien lieferten Ergebnisse ohne Skriptfehler.
