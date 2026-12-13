# Spieltest der Roten Allianz und der Schattenfront

## Abstimmung der erweiterten Kapitel

Auf Basis von `6d55391` starteten alle elf Kapitel mit Seed 41 und der jeweils eingestellten Missionsschwierigkeit. Neun Ausgangsläufe endeten mit einem Sieg. In R7 fiel Funke beim zweiten Tunnelabschnitt, in S6 Asha während der Wellen vor dem Westtunnel. Die drei angepassten Kapitel erreichten in den Gegenproben mit Seed 41 und 73 jeweils die Siegmeldung.

| Kapitel | Ausgangslauf mit Seed 41 | Letztes Pflichtziel mit Seed 41 | Gegenprobe mit Seed 73 |
|---|---|---:|---:|
| R4 · Der lange Marsch | Sieg, 7:26 | 6:41 | 6:39 |
| R5 · Die Frequenz | Sieg | 6:23 | |
| R6 · Die Nacht von Aurelia | Sieg | 8:23 | |
| R7 · Der Schlaf | Funke gefallen | 6:36 | 6:30 |
| S1 · Was übrig blieb | Sieg | 5:19 | |
| S2 · Das Pochen | Sieg | 3:21 | |
| S3 · Der Pass | Sieg | 4:37 | |
| S4 · Die Werkstatt | Sieg | 5:20 | |
| S5 · Die Wahrheit unter den Füßen | Sieg | 8:13 | |
| S6 · Die Nacht von Aurelia | Asha gefallen | 6:17 | 6:16 |
| S7 · Das Feuer | Sieg | 6:20 | |

- **R4.** Die zweite bis fünfte Welle rücken dichter zusammen. Die letzte Welle beginnt 32 Sekunden früher. Die Zahl der Angreifer bleibt in jeder Welle gleich.
- **R7.** Der zweite Tunnelabschnitt hat jetzt eine Zielmarkierung für Funkes Deckung. Ein Hinweis kündigt seinen Angreifertrupp acht Sekunden vor dessen Eintreffen an. Die Wartezeit vor der Kontrollkammer sinkt von 74 auf 62 Sekunden.
- **S6.** Die vier Angriffswellen treffen auf eine vorgezogene Verteidigungslinie. Die Eskorte kann den Angriff vor dem Westtunnel abfangen, während Asha am Ausgang bleibt.

Die automatisierten Feldtests verwenden reguläre Spielbefehle, Baukosten, Laufwege und Schadenswerte. Sie überspringen die Filme. Bedienung und Schwierigkeit für menschliche Erstspieler bleiben separat zu prüfen. Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=s6 --missionauto --missionexit --seed=41 --speed=4`.

Die Gegenprobe mit Seed 101 endete ebenfalls in allen drei angepassten Kapiteln mit einem Sieg. Die letzten Pflichtziele waren in R4 bei 6:57, in R7 bei 7:10 und in S6 bei 6:14 erfüllt. Godot lief dabei ohne Fenster und mit dem Dummy-Audiotreiber.

## Früherer Spieltest

Dieser Bericht beschreibt die Fassung vor dem zusätzlichen Basisaufbau in R4–R7 und S1–S7. Die Zeiten und Gefechtsbeobachtungen der erweiterten Kapitel stehen im [aktuellen Vergleich](vergleich-generals.md#kampagnenergebnisse).

Elf Kapitel wurden vom regulären Missionsstart bis zur Siegmeldung gespielt. Die Tabelle nennt die Spielzeit beim letzten Pflichtziel. Danach kann der abschließende Funkdialog noch laufen.

| Kapitel | Erfüllte Ziele | Letztes Ziel | Beobachtung im erfolgreichen Durchlauf |
|---|---:|---:|---|
| R4 · Der lange Marsch | 4 | 4:14 | Die Eskorte besetzte das andere Ufer zuerst. Erst als die Lastwagen nachrückten, wechselte das Ziel zum Bunker. |
| R5 · Die Frequenz | 7 | 6:58 | Die Eskorte rückte zum zweiten Mast vor. Nach der Versorgung brachte Nastja die Aufnahme vom Bahnhof zurück nach Kessel-Ost. |
| R6 · Die Nacht von Aurelia | 6 | 3:06 | Wolkow blieb hinter dem Brückenkopf, bis die erste Gruppe geschlagen war. Danach deckten die Panzer seinen Vorstoß durch das Glasviertel. |
| R7 · Der Schlaf | 6 | 2:24 | Wolkows Panzer sicherte das Prisma, während Funke die Kammer auf derselben Uferseite erreichte und die Leitung trennte. |
| S1 · Was übrig blieb | 6 | 2:43 | Die Jäger fingen die markierte Patrouille ab. Danach begleiteten sie Asha zur dritten Feuerstelle. |
| S2 · Das Pochen | 6 | 2:16 | Kargas Eskorte fing die Späher an der zweiten Horchstelle ab. An der dritten Horchstelle lebten noch acht ihrer zehn Begleiter. |
| S3 · Der Pass | 7 | 1:44 | Asha überstand den Panzerkontakt am Tunnel mit ihrer Eskorte und erreichte den Bunker mit 74 Prozent Lebenspunkten. |
| S4 · Die Werkstatt | 4 | 4:04 | Die Eskorte sicherte den Generator für Jagos Reparatur und wechselte anschließend mit ihm zu den Kavernen. |
| S5 · Die Wahrheit unter den Füßen | 7 | 6:09 | Asha und Lena erreichten jeden Kasten gemeinsam. Als der Rückmarsch begann, lebte noch einer der zehn Begleiter. Beide Frauen brachten die Beweise heim. |
| S6 · Die Nacht von Aurelia | 6 | 2:54 | Die Eskorte hielt den Tunnelausgang. Asha erreichte mit 30 Prozent Lebenspunkten die Kuppel. |
| S7 · Das Feuer | 6 | 1:12 | Die Wache fing den Angriff an der Kuppel ab. Jago, Karga und Asha erreichten das Feuer in der vorgesehenen Reihenfolge. |

## Was die Wiederholungen verändert haben

Alle elf Kapitel sehen skriptgesteuerte Gegnerwellen vor. Die allgemeine Gefechts-KI sollte zu Beginn ruhen. Das Missionssetup lief jedoch vor der Anlage der KI-Knoten. Auf dem Heimweg nach Kessel-Ost standen deshalb unter anderem Westbund-Buggys, die in den Missionswellen gar nicht vorkommen. Jetzt wird das Missionssetup nach der Anlage der KI ausgeführt. Der Regressionstest `tools/campaign_ai_smoke.gd` prüft den Startzustand und das spätere Ein- und Ausschalten durch Missionsereignisse.

- **R4, der Viadukt.** Zuvor meldete das Spiel den Bunker bei 2:31 als erreicht. Alle vier Versorgungswagen standen noch am Start. Am Übergang und am Bunker zählt jetzt die Ankunft mindestens eines der vier Versorgungswagen. Im Gegenversuch blieb das Übergangsziel 75 Spielsekunden lang offen, während die Eskorte allein am anderen Ufer stand. Der Verlust des letzten Wagens beendet die Mission.
- **R5, die Frequenz.** Im ersten Versuch fiel Nastja, nachdem der Hinweis auf den Löschtrupp ihre Eskorte schon vom ersten Mast weggelockt hatte. Der erste Spähtrupp kommt jetzt mit Warnung aus größerer Entfernung. Der Zielpunkt am zweiten Mast liegt auf einem begehbaren Feld. Seine Sicherung bringt drei reguläre Begleiter und eine einmalige Versorgung für Nastja, wenn sie den Mast erreicht. Am Bahnhof trifft die Infanterie vor dem Panzer ein. In einem früheren Durchlauf schaffte es Nastja mit 16 Prozent Lebenspunkten durch die Aufnahme und fiel allein auf dem Heimweg.
- **R6 und R7, Aurelia und der Bunkerschacht.** Vor der Änderung lösten Brücke und Glasviertel ihre Angriffe bei 1:08 und 1:09 aus. Jetzt gehört die Sicherung des Brückenkopfs zum Auftrag. In R7 lag die Kontrollkammer im Wasser. Funke stand nach mehr als fünf Minuten immer noch außerhalb des Zielradius. Die Kammer liegt jetzt am begehbaren Ufer des Schachts. Wie in der Geschichte führt Wolkow in beiden Aurelia-Kapiteln den Koloss-Panzer „Mutter Heimat“ mit den regulären Fahrzeugwerten. In R7 muss er bei der Abschaltung das Prisma besetzen. Die Vorhut vom Hochbahnhof trifft in zwei Staffeln ein. Eine kleine Wache sucht nach Funke, während die übrigen Angreifer die Verteidiger am Prisma binden.
- **S1, die Feuerstellen.** Auf der bisherigen Hochlandkarte konnte die Patrouille die Senke umgehen. Bei einer geänderten Route scheiterte die ursprüngliche Geländeform an ihrer eigenen Erreichbarkeitsprüfung. Das Hochland verwendet jetzt getrennte Seen mit einem durchgehenden Landweg zu den drei Feuern. Die Patrouille folgt einem Wegpunkt durch den Hinterhalt. Die Jäger markieren eine überlebende Einheit. Zwischen Entdeckung und Ende des Gefechts vergingen im letzten Durchlauf sieben Spielsekunden. Das Feuer der Kinder liegt jetzt außerhalb der feindlichen Hauptbasis.
- **S5 und S6, die Beweisbergung und der Tunnel.** Zuvor löste Asha den ersten Beweiskasten aus, während Lena noch am Start stand. Jetzt müssen Asha und Lena an jedem der drei Kästen und bei der Heimkehr gemeinsam eintreffen. Zwei Panzerabwehrschützen ergänzen die Eskorte. Die letzte Panzergruppe erscheint, wenn der Rückmarsch beginnt. In S6 sitzt die Zielmarkierung auf der begehbaren Seite des Tunnelausgangs.

Die sieben benannten Hauptfiguren tragen ihre Namen in der Einheitenauswahl. S2, S3, S4 und S7 ließen sich mit den vorhandenen Gegnerwellen und Zeitvorgaben abschließen.

## Testbedingungen

Godot 4.7.2, Missionsschwierigkeit Mittel, feste 30 Bilder pro Sekunde. Codex wählte die Gruppen und gab im laufenden Headless-Spiel Marsch-, Angriffsmarsch- und Wachbefehle über den regulären Spielercontroller. Zwischen den Entscheidungen pausierte die Simulation. Für die Gegenprobe auf dem endgültigen Spielstand wurden die zuvor gesteuerten Befehlsfolgen erneut ausgeführt und bei abweichender Lage von Hand fortgesetzt. Vor dem ersten Befehl wurde in allen elf Partien der tatsächliche Prozesszustand der Gegner-KI geprüft. Die Spieldaten lieferten Positionen, sichtbare Kontakte, Lebenspunkte und das jeweils eingeblendete Ziel. Alle Gefechte nutzten den normalen Schaden, Nachschub und die normalen Laufwege. Die Start- und Abschlussfilme wurden übersprungen. Der automatisch steuernde Missionsmodus mit verstärkten Helden war bei diesen elf Durchläufen ausgeschaltet. Die Bedienung mit Maus und Kamera sowie die Schwierigkeit für menschliche Erstspieler bleiben separat zu bewerten.
