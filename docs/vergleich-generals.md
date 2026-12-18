# Stahlfront im Vergleich mit Command & Conquer Generäle

Vergleichsmaßstab ist das ursprüngliche PC-Spiel. Das Handbuch von Electronic Arts beschreibt unter anderem die drei Parteien, Kontrollgruppen, Wegpunkte, Formationen, das Speichern im laufenden Einzelspielergefecht, Teams und Wiederholungen. Seine Beschreibung des damaligen Mehrspielers belegt den Funktionsumfang der Originalfassung. [Originalhandbuch](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf)

Im Gesamturteil liegt Generäle für mich noch vorn. Besonders ins Gewicht fallen der inszenierte Übergang aus der Einsatzbesprechung in die erste spielbare Szene und der größere Mehrspielerumfang. Bei der Auswahl von Schauplätzen und Spielbedingungen hat Stahlfront mit 43 Gefechtskarten, steuerbaren Schiffen, Wetter und Tageswechsel einen Vorteil. Die Feldzüge beginnen schneller mit ihren Figuren, die drei Helden haben jeweils zwei aktive Befehle und die KI verfolgt Sichtmeldungen bis zum Gefechtsende. Für die Balance zwischen Menschen und die Verständlichkeit von Ton und Bild in dichten Gefechten fehlen vergleichbare Spielbeobachtungen.

Auf einer 100-Punkte-Skala würde ich Stahlfront auf Stand `16809ca` bei **81 Punkten** einordnen. Für mich tragen vor allem die Küstengefechte und die schnelleren Einstiege in die Figurenaufträge diese Wertung. Beim Original schafft schon die Wahl der Partei andere Entscheidungen, etwa wenn ein amerikanischer Chinook für einen Truppentransport seine Nachschubroute verlässt. GameStar selbst vergab in Heft 03/2003 **91 Punkte für das ursprüngliche C&C Generals** und in Heft 10/2003 **89 Punkte für die überarbeitete deutsche Fassung C&C Generäle**. [GameStars Rückblick auf beide Tests](https://www.gamestar.de/artikel/gamestar-jubilaeum-wir-feiern-15-jahre-gamestar,3004169,seite8.html)

Nachtrag zu Stand `dceff39` und der [Fraktionsabstimmung](fraktionen-balance.md): Seit dieser Wertung kamen Truppentransporter, zerstörbare Häuser, je acht Generalsfähigkeiten, neun Upgrades und das Einnehmen gegnerischer Gebäude dazu. Wie in Generäle produziert ein erbeutetes Werk die Einheiten seiner ursprünglichen Partei, in Stahlfront nur im freien Gefecht und im Mehrspieler. Die zwischenzeitlich genannten 87 Punkte sind zurückgezogen: Sie stützten sich fast nur auf automatische Tests. Im **Umfang** liegt Stahlfront nach meiner Einschätzung nahe an Generäle. Bei **Spielgefühl und Reife** ist der Abstand deutlich: Die Bildrate bricht in sehr großen Gefechten ein, die Fraktionen sind nur zwischen KI-Gegnern abgestimmt und dort noch nicht gleich stark, es fehlen eine Online-Spielersuche und vor allem Partien mit echten Spielern. Eine belastbare Punktzahl gibt es erst danach.

| Priorität | Disziplin | Einordnung und nächster Nachweis |
|---|---|---|
| 1 | Gefechte und Balance | Gegen die Schattenfront verlor der Westbund auf Weites Land vor dem Umbau sechs von sechs KI-Gefechten bei normalem Tempo. Der neue Ausbau bringt ihn früher mit Bodenverbänden ins Gefecht. Für die Balancebewertung zählen außerdem weitere Karten, gegnerische Strategien und Partien zwischen Menschen. |
| 2 | Kampagne und Bedienung | Die drei Feldzüge mit 21 Kapiteln liegen direkt im Hauptmenü. Beide Spiele erlauben mehrere Spielstände mitten im Einsatz. Für die Bewertung von Schwierigkeit und Abwechslung in Stahlfront fehlen Beobachtungen von Erstspielern. [EA-Handbuch, Spielstände](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=25) |
| 3 | Mehrspieler | Feste Teams sind in beiden Spielen möglich. Beide Spiele bieten bis zu acht LAN-Plätze. Stahlfront unterstützt gemeinsame Sicht und gemeinsamen Sieg. Generäle bot in der Originalfassung zusätzlich eine Online-Spielersuche. [EA-Handbuch, Systemanforderungen und Mehrspieler](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=4) |
| 4 | Lesbarkeit, Helden, Filme und Musik | Alle drei Stahlfront-Helden haben zwei aktive Befehle. Black Lotus bietet im ursprünglichen Generäle drei verschiedene Ziele für einen Einsatz. Wie schnell Spieler die Figuren und Gefahren auf normaler Kamerahöhe erkennen und den Funk verstehen, bleibt offen. |
| 5 | Umfang und Grundspiel | 43 Gefechtskarten, Schiffe, Basisbau, Forschung und Generalsfähigkeiten geben Stahlfront viel Spielraum. Für den Vergleich zählt auch, wie häufig besondere Mechaniken in einer gewöhnlichen Partie tatsächlich eine Entscheidung verändern. |

## Was sich im Spiel geändert hat

### Küstenverteidigung des Westbunds

Westbund-Schiffe können gesichtete Kriegsschiffe in der Nähe abfangen, wenn diese eigene Sammler oder Gebäude angreifen. Der vorbereitete Test bestätigte den Angriffsbefehl gegen ein rotes Raketen-Schnellboot und einen Kutter der Schattenfront. Ohne Angriff auf den Sammler blieben die Westbund-Schiffe im Test auf ihrem bisherigen Kurs.

In drei vollständigen Goldbucht-Gegenproben auf Basis von `a2297a6` blieben Sieger, Dauer und Lkw-Verluste vor Minute 8 gleich. Gegen Rot gewann West mit Seed 101 vom Standardstart bei 10:38 ohne frühe Lkw-Verluste. Mit Seed 41 und getauschten Starts gewann Rot bei 9:17, West verlor fünf Lkw. Gegen Schattenfront gewann West mit Seed 41 vom Standardstart bei 7:26 und verlor drei Lkw. Die Partien liefen auf mittlerer Schwierigkeit und ohne Gefechtsereignisse.

### Acht Plätze im freien Gefecht und im LAN

Die erste Lieferung wurde auf Goldbucht und Basaltinsel mit je acht Westbund-Lkw gemessen. Für jeden Platz stand ein fertiges Nachschubzentrum am nächsten Vorkommen, ohne Gegneraktionen. Auf Goldbucht dauerte die Lieferung je nach Startplatz 2,9 bis 6,2 Sekunden, auf Basaltinsel 2,9 bis 6,2 Sekunden. Der am Vulkan verlegte Startplatz benötigte auf Basaltinsel 3,7 Sekunden. Die Messung umfasst die Fahrt vom fertigen Zentrum bis zur ersten Gutschrift, nicht den Bau des Zentrums. Wiederholbar mit `tools/eight_supply_delivery.gd -- --map=41` beziehungsweise `--map=43`.

Die zweite Lieferung traf nach insgesamt 5,3 bis 10,6 Sekunden ein. Die Abstände zwischen erster und zweiter Gutschrift betrugen je nach Platz 2,4 bis 4,8 Sekunden auf Goldbucht und 2,4 bis 4,8 Sekunden auf Basaltinsel. Die Gebäudeausfahrt liegt auf einer festen Seite des Zentrums, sodass die Richtung des Vorkommens die erste Fahrt beeinflussen kann. Die Messung belegt den Einfluss der Ausfahrt allein noch nicht, da Standort und Hindernisse ebenfalls variieren.

Ein Versuch richtete die Ausfahrt der Nachschubzentren zum nächsten verfügbaren Vorkommen. In der vorbereiteten Messung sank die Spanne bis zur ersten Lieferung auf Goldbucht von 2,9–6,2 auf 2,4–4,5 Sekunden. Zwei vollständige KI-Gegenproben auf Goldbucht mit Seed 41, mittlerer Schwierigkeit, achtfachem Tempo und ohne Ereignisse zeigten Rückschritte. Gegen Schattenfront vom Standardstart verlor West bis 8:00 acht statt zwei Lkw und gewann bei 8:00 statt 7:26. Gegen Rot mit getauschten Starts verlor West erneut acht Lkw und Rot gewann bei 8:51 statt 11:44. Die Ausfahrtänderung wurde zurückgenommen. Die Messung belegt die Ergebnisse dieser zwei Partien, sie isoliert die Ursache der veränderten Gefechtsverläufe nicht.

Der Gefechtsbericht unterscheidet die Angriffswellen. Gegen Schattenfront fielen mit geänderter Ausfahrt zwei Lkw bei 4:00 und 5:27 durch Kradräuber, sechs weitere zwischen 5:57 und 6:36 durch RPG-Kämpfer und einen Rebellen. Im Ausgangslauf fielen zwei Lkw bei 1:30 und 5:20. Gegen Rot begann die Verlustserie mit geänderter Ausfahrt bei 6:21 durch Panzerfaust-Trupps, im Ausgangslauf bei 6:27 durch Volksgrenadiere. Der Bericht enthält keine Positionen oder Befehle der Verteidiger und erlaubt deshalb keine Aussage darüber, welche Eskorte den Angriff hätte erreichen können.

Mit `--eskortenlage` erfasst `tools/faction_match.gd` nun vor Lkw-Verlusten die Position und die Aufträge bewaffneter eigener Bodentruppen im Umkreis von 60 Einheiten. Im wiederholten Ausgangsgefecht gegen Rot fielen drei der acht Lkw vor 8:00 ohne solche Truppen im Umkreis. Bei mehreren anderen Verlusten befanden sich bereits angreifende Einheiten nahe am Lkw. Der Kontrolllauf endete wie zuvor mit einem roten Sieg bei 11:44 und acht Lkw-Verlusten vor 8:00. Die halbsekündliche Erfassung zeigt die letzte Stichprobe vor dem Verlust. Sie belegt keine Sichtlinie oder rechtzeitige Erreichbarkeit der Gegner.

Die Westbund-KI prüft entfernte Konvoirouten bereits ab zwei gesichteten Angreifern auf demselben Straßenabschnitt. Der lokale Geleitschutz wird weiterhin berücksichtigt. Im Konvoitest lösen zwei Angreifer am selben Abschnitt die Gefahrenprüfung aus. In der Goldbucht-Gegenprobe gegen Rot mit Seed 41 und getauschten Starts gewann West bei 11:23 statt einer Niederlage bei 11:44. Bis 8:00 fielen weiterhin acht Lkw. Gegen Schattenfront vom Standardstart gewann West bei 7:24 statt 7:26, jeweils mit zwei frühen Lkw-Verlusten. Beide Partien nutzten mittlere Schwierigkeit, achtfaches Tempo und keine Ereignisse. Weitere Seeds und Karten sind für eine allgemeine Balanceaussage nötig.

Vier zusätzliche Paarungen gegen Rot vergleichen die neue Regel mit `--convoy-three`, das die frühere Schwelle im Messwerkzeug wiederherstellt. Auf Goldbucht gewann West mit Seed 73 auf beiden Startseiten in beiden Varianten. Mit Seed 101 und getauschten Starts gewann West ebenfalls in beiden Varianten, verlor mit der neuen Regel aber zwei statt keinen Lkw vor 8:00. Mit Seed 101 vom Standardstart gewann Rot in beiden Varianten bei 7:39, West verlor jeweils acht Lkw. Die Testbedingungen entsprechen der vorherigen Gegenprobe. Diese vier Paare belegen einen Rückschritt bei den frühen Lkw-Verlusten in einer Paarung und keine Änderung des Siegers.

In der näheren Beobachtung von Seed 101 vom Standardstart zerstörte ein rotes Raketen-Schnellboot vier Lkw zwischen 5:52 und 5:57. Die nächsten eigenen Bodentruppen waren dabei mindestens 45 Einheiten entfernt oder in Gebäuden. Anschließend fielen weitere Lkw und Gebäude durch Panzerfaust-Trupps. Ein Versuch, schon ein einzelnes gesichtetes Kriegsschiff bei der Routenprüfung zu berücksichtigen, änderte das Ergebnis von Seed 101 auf eine Niederlage bei 7:43 statt 7:39 bei weiterhin acht frühen Lkw-Verlusten. In der Gegenprobe mit Seed 41 und getauschten Starts verlor West bei 11:12 statt bei 11:23 zu gewinnen. Der Versuch wurde verworfen. Die Beobachtungen zeigen eine frühe Bedrohung durch das Schnellboot, sie belegen nicht allein die Ursache der Niederlage.

Ab fünf Parteien erhält die Karte vier weitere Startplätze. Der Kartentest prüft, ob jede Partei eine Basis und eine eigene Farbe hat und die Basen über Land verbunden sind. Auf 13 Karten, darunter Goldbucht, Mangrovenküste und Basaltinsel, erfüllten alle acht Parteien diese Bedingungen. Der Test wechselt anschließend auf derselben Szene zurück zu einem Duell.

Im LAN starteten zwei lokale Spielinstanzen mit sechs KI-Parteien über die Lobby. Beide empfingen beide Chatnachrichten und meldeten bei Takt 120 und 240 dieselben Prüfsummen. In einem weiteren Lauf belegten acht getrennte Spielinstanzen alle acht Plätze ohne KI-Parteien. Auf jeder Instanz kamen alle acht Nachrichten an und die acht Ausbildungsbefehle erzeugten je einen Bautrupp pro Partei. Alle Instanzen meldeten an zehn Prüfpunkten bis Takt 1200 (20 Spielsekunden) dieselben Zustände. Wiederholbar mit `tools/match_chat_smoke.gd` und `--eight-humans --netlog`, einmal mit `--lobby=host8` und siebenmal mit `--lobby=join:127.0.0.1`. Ein vollständiges Gefecht über mehrere Rechner bleibt offen. Generäle bot zusätzlich eine Online-Spielersuche.

### Aktueller Vergleich nach den Gefechts- und Replay-Änderungen

| Bereich | Einschätzung auf Stand `a510012` | Beleg |
|---|---|---|
| Fahrzeugführung | Stahlfront hat eine eigene Stärke bei der Stellung von Bodenkampffahrzeugen. | Hecktreffer erhöhen den Positionsfaktor um 35 %. Per Kachel oder **F** kann der Spieler die Wannen am Ort drehen. Bei fester Formation richten sich die Panzer parallel aus. Das Originalhandbuch beschreibt **Strg+F** für gemeinsam marschierende Formationen. [EA-Handbuch, Teams and Formations](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=16) |
| Wiederholungen | Stahlfront kann in Mehrspieleraufnahmen zu einer Zielzeit vor- und zurückspringen. Generäle deckt mit Aufnahmen im Einzelspieler mehr Partien ab. | Vor- und Rücksprung ergaben bei 0:12 denselben Zustand in einer lokalen LAN-Aufzeichnung. Das EA-Handbuch beschreibt automatische Wiederholungen nach erfolgreichen Solo- und Mehrspielerpartien. [EA-Handbuch, Replays](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=26) |
| Missionsziele | Zwei Kapitel der Schattenfront haben stärkere Zusammenhänge zwischen Handlung und Spielauftrag. | Kargas dritter Familienwagen wird als Bonusziel ausgewertet. Bei Dorn ermöglicht die Ersatzteillieferung erst die Reparatur, während der die rote Vorhut angreift. Die automatisierten Tests prüfen Abschluss und Unterbrechung der Reparatur. |

Der nächste Vergleich bei Wiederholungen ist das vollständige freie Einzelspielergefecht mit KI. Dafür zählen derselbe Spielzustand nach Vor- und Rücksprung, nachvollziehbare KI-Entscheidungen und ein sauberer Abschluss der Aufnahme. Für eine neue Gesamtwertung fehlen vergleichbare menschliche Durchläufe der aktuellen Kampagne und Mehrspielerbalance.

Neu gestartete freie Einzelspielergefechte werden inzwischen aufgezeichnet. Ein Lauf auf der Goldbucht mit Seed 41 reproduzierte über 4:30 Spielzeit einen Baubefehl des Westbunds, den Aufbau der Roten Allianz und das reguläre erste Gefechtsereignis. In Aufnahme und achtfacher Wiedergabe erschien bei 4:00 dasselbe Söldnerlager am Kartenpunkt (27, 15). Bis zum Aufnahmeende bei Takt 16200 meldete der Lauf keine Prüfsummenabweichung. Wiederholbar mit `tools/solo_record_smoke.gd` und `--long --record-solo --autostart --map=41 --faction=west --opponent=red --aiseed=41 --verbose` im isolierten Testprofil. Anschließend im selben Profil mit `--replay --replayspeed=8 --verbose` abspielen.

Die installierte deutsche Steam-Fassung des Grundspiels führt in `maps.big → maps/mapcache.ini` 23 offizielle Mehrspielerkarten. Zehn haben zwei Startplätze, neun haben vier, eine hat sechs und drei haben acht. Gezählt wurden Einträge mit `isOfficial = yes` und `isMultiplayer = yes`. Stahlfront bietet 43 Gefechtskarten zur Auswahl. Davon entstehen 40 aus zehn Landschaftstypen mit je vier Varianten. Dazu kommen Goldbucht, Mangrovenküste und Basaltinsel. Die Zahlen beschreiben die Auswahl, für die spielerischen Unterschiede zählen die Gefechte auf den jeweiligen Karten.

In Stahlfront zeigen die drei illustrierten Feldzüge schon im Hauptmenü, welche Geschichten zur Wahl stehen. Im Spieltest öffneten die Wahl der Schattenfront und ein Klick auf „Feldzug beginnen“ Ashas erste Einsatzbesprechung. [Stahlfront-Hauptmenü](review/kampagnenstart.jpg)

In der deutschen Steam-Fassung von Generäle führte der getestete Weg vom Hauptmenü über „Einzelspieler“, „IBG“ und „Mittel“ zur ersten Mission in Kobey Village. Die Einsatzbesprechung nutzt bereits die Ladezeit. Die Karte markiert den Ort, drei Bilder stellen Gebäude und Einheiten vor, und drei kurze Zeilen erklären Ausgangslage und Auftrag. Anschließend zeigt eine Schwarzweißszene den Fahrzeugkonvoi auf der Missionskarte und blendet Orts- und Operationsnamen ein. Beim Auffinden einer Kampagne hat Stahlfront für mich einen Vorteil. Beim direkten Vergleich fiel auf, wie früh Generäle Ort, Einheiten und Auftrag miteinander verbindet. [EA-Handbuch, Solo Play](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=13)

Auf Stahlfronts Einsatzkarte erscheinen der eigene Start und benannte Orte auf dem Gelände der geladenen Mission. Auf der Südbrücke liegt der erste Auftrag am Brückenzugang. Der goldene Ring zeigt seine Position, die nummerierten Punkte bezeichnen Brücke und Norddorf. Vor dem ersten Befehl sind die fünf eigenen Einheitentypen mit ihren tatsächlichen Stückzahlen zu sehen. Bei Asha zeigt die Karte die erste Feuerstelle. [Einsatzbesprechung auf der Südbrücke](review/einsatzbesprechung-suedbruecke.jpg)

Der Starttest hat für alle 21 Kampagnenkapitel und vier Tutorials die Geländeansicht, die eigenen Einheiten und die Zieltexte mit der geladenen Mission abgeglichen. Anschließend hat er die weiteren Ziele per Klick geöffnet und die Mission gestartet. Für die Prüfung eines einzelnen Kapitels genügt `godot --headless --fixed-fps 30 --script res://tools/mission_briefing_smoke.gd -- --mission=c4`. Mit `--schmal` prüft derselbe Ablauf auch den kleineren Bildschirm. Die Schwierigkeit nach Missionsbeginn wird in den Gefechtstests weiter unten untersucht.

In Kobey Village übernahm ich nach dem Konvoi-Intro bereits kämpfende Einheiten. In Stahlfront stand dagegen in elf Kapiteln derselbe Nachschubauftrag zwischen der Einführung und der ersten spielbaren Szene. Jetzt beginnt jedes dieser Kapitel direkt bei seinen Figuren. Nach dem Intro sind etwa Jago am Eingang zur Kuppel oder Asha und Lena auf dem Weg zum ersten Beweiskasten ausgewählt.

- Das Missionsfenster zeigt offene Ziele und den Fortschritt beim Aufstellen einer Armee, bei Geldzielen und zeitgebundenen Aufträgen. Ein Klick auf ein markiertes Ziel bringt den Einsatzort oder den aktuell verfolgten Trupp ins Bild. Im ersten Tutorial behielt der ausgewählte Bautrupp beim Klick sowohl Auswahl als auch Befehl. Bereits erledigte Ziele haben einen eigenen aufklappbaren Verlauf. Die Uhr am Lazarett in Westbund-Kapitel 5 läuft ab dem auslösenden Ereignis.
- Die Verteidigung an Brücke, Tunnel oder Lager endet mit dem letzten ausgeschalteten Angreifer. Zwischen den Wellen zeigt das Spiel die Zeit bis zur nächsten Gruppe. Ein Klick auf den Auftrag zeigt den betroffenen Ort und bei einem laufenden Angriff die Gegner. In den Transportmissionen lassen sich die eigenen Wagen direkt über das Missionsfenster auswählen.
- Im LAN erreicht eine Nachricht mit Enter alle menschlichen Teilnehmer. Taktikbefehle und Kameradrehung sind beim Tippen gesperrt. Im Test mit vier Godot-Prozessen konnte jeder Teilnehmer alle vier Nachrichten im Verlauf lesen. Bei Takt 120 meldeten alle dieselbe Prüfsumme.
- Beim tatsächlichen Abschuss einer Superwaffe und bei der Ankündigung der Basisverteidigung setzt die Gefechtsmusik der eigenen Fraktion ein. Gesprochener Missionsfunk senkt die laufende Musik um 7 dB ab. Nach der Stimme kehrt der Musikpegel zurück. Der Audiotest prüft Abschuss, Absenkung und Rückkehr für jede Fraktion. Die Stücke verwenden die bisherigen Aufnahmen.

## Lesbarkeit bei Nacht

![Hauptquartier und Infanterie in R5 um zwei Uhr nachts, vor und nach der Lichtänderung](review/nachtvergleich-r5.jpg)

Bei ausgeschalteter Farbkorrektur blieb die Fassade dunkel. Erst kühles, diffuses Umgebungslicht machte Türen, Dachflächen und Infanterie auf der Schattenseite erkennbar. Es blendet mit der Tageszeit ein. Das Bild zeigt denselben Kameraausschnitt in R5 auf einer AMD Radeon PRO mit Godots Forward+-Renderer. Im mittleren Bildbereich sank der Anteil fast schwarzer Pixel von 32,9 auf 1,6 Prozent. Im OpenGL-Kompatibilitätsrenderer sank er von 92,2 auf 24,5 Prozent. Gemessen wurde jeder vierte Pixel pro Achse zwischen 35 und 65 Prozent der Bildbreite und 30 und 68 Prozent der Bildhöhe, mit einer Schwelle von 8 auf einer Helligkeitsskala von 0 bis 255. Die spielmechanische Sichtweite folgt weiterhin der Tageszeit und dem Regen.

## Tests wiederholen

### Die drei Helden im Gefecht

![Mira mit hellem Brustpanzer und Zielfernrohr, Funke mit Werkstattbrille und zwei Tanks, Asha mit Schultertuch und Tasche](review/heldenmodelle.jpg)

Ein Klick auf das Porträt oder F2 wählt die eigene Figur aus und bringt sie ins Bild. Ein laufender Marschbefehl bleibt erhalten. D und R teilen sich eine Wartezeit. Wer Funke zur Notreparatur ruft, verzichtet für 30 Sekunden auf seine Sprengladung. Ein ungültiger Zielklick lässt die Zielwahl offen. [Ashas beide Befehle im Gefechtsmenü](review/asha-im-gefecht.jpg)

| Figur | D | R | Entscheidung der KI im Feldtest |
|---|---|---|---|
| Mira Tanaka | Ein Kopfschuss schaltete den gegnerischen Infanteristen sofort aus. | Ein verbündeter Treffer am markierten Bodenfahrzeug verursachte 140 statt 100 Schaden. Nach zwölf Sekunden waren es wieder 100. | Allein wählte Mira den Schuss. Mit zwei verbündeten Panzern in Schussweite markierte sie das Ziel. |
| Dmitri „Funke“ Karpow | Seine Ladung zerstörte den gegnerischen Panzer nach fünf Sekunden. | Die Notreparatur gab einem beschädigten verbündeten Panzer 300 Trefferpunkte zurück. | Funke ließ einen intakten Panzer in Ruhe. Am selben Panzer mit 340 fehlenden Trefferpunkten wählte er die Reparatur. |
| Asha Karim | Die gegnerische Besatzung wechselte nach drei Sekunden die Seite. | Nach vier Sekunden am Nachschubgebäude wechselten 173 von 173,5 vorhandenen Credits die Seite. Die Obergrenze beträgt 500. | Am Depot wählte Asha die Umleitung. Als ein gegnerischer Kampfpanzer danebenstand, wählte sie die Besatzung. |

Zum Wiederholen dient `godot --headless --fixed-fps 30 --script res://tools/hero_field_test.gd -- --fraktion=west`, für die anderen Parteien mit `red` und `shadow`. Der Test stellt Kaserne, Nachschubgebäude und Ausbildungsressourcen bereit. Er prüft auch die Abklinganzeige und das Verschwinden des Porträts nach dem Tod. Zwei vor der Modelländerung gespeicherte Einsätze (R4 und S1) ließen sich mit Funkes und Ashas neuer Ausrüstung fortsetzen. In Westbund-Kapitel 6 blieb Mira nach dem Speichern und einem vollständigen Neustart über F2 erreichbar.

Im Verbandsgefecht auf Weites Land trafen Mira und drei Falke-Panzer (3.810 Credits) auf zwei Kolosse (4.000 Credits). Nur mit Kopfschuss verlor der Westbund nach 40,7 Sekunden. Rot behielt 17 % der anfänglichen Gruppen-Trefferpunkte. Mit beiden Befehlen markierte Mira in Sekunde 3 einen Koloss und nutzte in Sekunde 27 den Kopfschuss. Rot gewann nach 42,2 Sekunden mit 7 % der anfänglichen Trefferpunkte. Beide Durchläufe nutzten denselben Start. Zum Wiederholen dient `godot --headless --fixed-fps 30 -- --autostart --map=30 --seed=41 --aiseed=41 --noevents "--duel=west_hero+west_tank*3/red_heavy*2"`. Der Zusatz `--duelprimary` schaltet für den Vergleichslauf nur den D-Befehl frei.

Für den Vergleich mit Black Lotus wurden die Befehle direkt aus der installierten Steam-Fassung des Grundspiels gelesen. Ihre Befehlsgruppe in `INI.big` enthält auf Platz 1 die Gebäudeübernahme, auf Platz 3 die Fahrzeugstörung und auf Platz 5 den Gelddiebstahl. Black Lotus bietet damit eine breitere Auswahl als Asha. Das Originalhandbuch beschreibt dieselben drei Einsatzmöglichkeiten. Ein direkter Spieltest beider Figuren unter Zeitdruck steht aus. [EA-Handbuch, Black Lotus](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=35)

Für den Spielstandtest `--fall=helden` in `tools/save_match_smoke.gd` wird während einer laufenden Umleitung gespeichert. Beim nächsten Programmstart mit `--laden` sind Ashas Depot und Miras Zielmarke noch vorhanden. Nach der restlichen Wartezeit werden genau 500 Credits umgebucht. Mit `--laden --abbrechen` erhält Asha stattdessen einen Stoppbefehl. In diesem Durchlauf behalten beide Seiten ihr Geld.

Im LAN-Test schickte der Gastgeber Miras Zielmarke und Funkes Reparatur. Der Gast gab Ashas Umleitung in Auftrag. Beide Spielinstanzen meldeten 140 Schaden, 300 reparierte Trefferpunkte und Endkonten von 4.500 und 5.500 Credits. Die Prüfsummen stimmten bei Takt 120, 240 und 360 überein. Zum Nachspielen dienen zwei Instanzen mit `--headless --script res://tools/hero_lan_test.gd --`, für den Gastgeber mit `--host=26431 --faction=west --map=30 --seed=41 --netlog` und für den Gast mit `--join=127.0.0.1:26431 --faction=shadow --netlog`.

### Eine unterbrochene Partie fortsetzen

Im Pausemenü legt „Spielstand speichern“ einen eigenen Stand an. Im Haupt- oder Pausemenü zeigt „Spielstand laden“ Kapitel oder Karte, Spielzeit und Datum. Der Test beendet das Spiel nach dem Speichern vollständig. Beim nächsten Start wählt er die Datei im Hauptmenü, gleicht den Zustand unmittelbar nach dem Laden mit der Datei ab und gibt neue Befehle.

| Situation | Beobachtung nach dem Neustart |
|---|---|
| Schattenfront, Kapitel 1 | Asha hatte die erste Feuerstelle bereits erreicht. Von dort ließ sie sich zur zweiten schicken und erfüllte den nächsten Auftrag. |
| Rote Allianz, Kapitel 4 | Funkes erster Auftrag am Viadukt blieb erledigt. Die Mission nahm den nächsten Marschbefehl an. |
| Westbund, Kapitel 4 | Zwei ausgewählte Einheiten behielten ihre gemeinsame Formation. Bei einem fliegenden Geschoss stimmten Position, Schütze und Ziel überein. |
| Freies Gefecht | Bau und Ausbildung endeten regulär. Der vor dem Speichern angeforderte Abwurf lieferte sechs Fallschirmjäger. |
| Freies Gefecht gegen drei KIs | Nach fünf Spielminuten enthielt die Datei 284 Einheiten und Gebäude. Nach dem Neustart stimmten ihre Zustände, die Wirtschaft aller vier Parteien und die laufenden Entscheidungen der drei KIs mit der Datei überein. |
| Erstes Tutorial und Küstenkontrolle | Die Missionsziele im Tutorial sowie Punkte und Besitz der Küstenposten stimmten mit der jeweiligen Datei überein. Die Spieluhr lief in beiden Fällen weiter. |

Im freien Gefecht sichert der Test nach dem Abwurf einen zweiten Stand. Er prüft, dass die erste Datei weiterhin lesbar ist und sich die zweite aus der Pause öffnen lässt. Bei einer beschädigten Kopie zeigt das Spiel eine Fehlermeldung und lässt die aktuelle Partie in der Pause.

Zum Wiederholen die beiden Befehle nacheinander ausführen. Als Fall stehen `s1`, `r4`, `c4`, `t1`, `gefecht`, `kueste` und `vierer` zur Wahl. Die Testdateien liegen im lokalen Importverzeichnis des Projekts. Eine bereits gesprochene Funkzeile erscheint nach dem Laden für ihre verbleibende Zeit als Untertitel. Die Messung prüft Spielzustand und Befehle. Sie bewertet weder die Tonwiedergabe noch kurzlebige Rauch- und Lichteffekte.

```sh
godot --headless --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=s1
godot --headless --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=s1 --laden
```

### Teamgefechte im lokalen Netz

In der Viererpartie spielten Platz 1 und 3 gegen Platz 2 und 4. Zuerst gab Platz 1 auf. Sein Partner behielt die Kontrolle über seine Truppen und gewann später für beide, als auch der letzte Gegner aufgab. In der zweiten Partie gewannen zwei verbündete KIs nach der Aufgabe beider menschlicher Plätze. Im Duell ohne Team reichte die erste Aufgabe zum Einzelsieg. Diese kurzen, vorgegebenen Spielenden prüfen die Siegbedingung. Die Spielstärke der KI wird in den Gefechtstests weiter unten gemessen.

Der Test öffnet die normale Lobby. Er prüft die Zuordnung der Plätze, den Schutz verbündeter Truppen vor der automatischen Zielauswahl und den Zugriff auf fremde Einheiten. Der Westbund schaltet seine Aufklärungsdrohne frei und setzt sie per Klick auf die Minikarte ein. Alle Rechner erhalten den Befehl. Das aufgeklärte Gebiet sieht nur die Seite des Westbunds. Jede Aufnahme enthält die Teamaufstellung, die Aufklärung und die Aufgaben in derselben Reihenfolge.

| Aufstellung | Geprüfte Spielinstanzen | Übereinstimmende Prüfsummen je Instanz | Wiederholung des Eröffners |
|---|---:|---:|---|
| Vier Spielerplätze, zwei Teams | 4 | 4 | Bis Takt 546 identisch |
| Zwei Spielerplätze gegen zwei KIs | 2 | 3 | Bis Takt 424 identisch |
| Zwei Spielerplätze ohne Team | 2 | 2 | Bis Takt 304 identisch |

Die Messung lief mit Godot 4.7.2 auf einem Windows-Rechner. Die Instanzen kommunizierten über die lokale Netzwerkverbindung. Bei der Zerstörung von Einheiten oder Gebäuden meldete der Renderer ohne Bildausgabe fehlende Materialien. Die Darstellung der Zerstörung auf mehreren Rechnern wurde in diesem Test nicht geprüft.

Zum Wiederholen den Eröffner starten und nach der Ausgabe `TEAMLobby bereit` in drei weiteren Terminals je einen Gast starten. Für zwei Menschen gegen zwei KIs an beide Befehle `--bots` anhängen und nur einen Gast starten. Für das Duell entsprechend `--solo` verwenden. Die Testgäste verbinden sich mit der lokalen Adresse desselben Rechners.

```sh
godot --headless --max-fps 60 --script res://tools/team_match_smoke.gd -- --lobby=manuell --netlog --teamhost
godot --headless --max-fps 60 --script res://tools/team_match_smoke.gd -- --lobby=manuell --netlog --teamjoin
```

Jeder Platz gibt mit `TEAMTEST OK` den Pfad seiner Aufnahme aus. Mit `godot --headless -- --replay=PFAD --replayspeed=8` lässt sich die Partie bis zum letzten aufgezeichneten Takt nachrechnen. Stimmen die gespeicherten Prüfsummen beim Abspielen überein, erscheint `REPLAY ENDE Takt … identisch`.

Auf Weites Land prüft `godot --headless --fixed-fps 30 --script res://tools/team_outposts_smoke.gd` die Anlagen mit Infanterie aller drei Fraktionen. Ein Gegner blockiert die Einnahme des Lazaretts. Zieht er ab, können zwei Verbündete sich beim Erobern ablösen. Das Lazarett heilt danach die Infanterie beider Partner. Der Test prüft außerdem, wer ein bereits besetztes Haus betreten darf.

### Wannen ausrichten im LAN

KI-Panzer mit Turm richten in einem laufenden Schusswechsel die Wanne zum aktiven Gegner aus, wenn dessen Direktfeuer sie erreichen kann. Die Turmausrichtung bleibt beim ersten Schritt der Wannendrehung erhalten. Im Gefechtstest stand ein Westbund-Panzer hinter einem roten KI-Panzer. Der Positionsfaktor fiel beim Drehen von 1,35 auf 1,0. Der vom Spieler kontrollierte Panzer behielt seine Wannenrichtung. Der Versuch prüft die Reaktion auf einen aktiven Gegner. Für die Auswirkungen auf vollständige Partien gibt es noch keine Messreihe.

Auf der Goldbucht richtete der Host zwei Panzer in einer festen Formation mit **F** nach hinten aus. Der Zielpunkt lag nur fünf Geländeeinheiten vom Gruppenmittelpunkt entfernt. Der Test drückte die Taste während einer simulierten Wartephase, nachdem das Paket für den aktuellen Takt schon verschickt war. Beide lokalen Spielinstanzen meldeten beide Wannen bei 180 Grad am ursprünglichen Platz. Bei Takt 120 stimmten die Prüfsummen überein.

Den Test `tools/face_lan_smoke.gd` zweimal starten, auf dem Host mit `--host=24731 --faction=west --seed=41 --map=41 --formation --netlog`, auf dem Gast mit `--join=127.0.0.1:24731 --faction=red --formation --netlog`. Beide Prozesse liefen in dieser Prüfung auf demselben Rechner.

### Zeitsprünge in einer LAN-Aufzeichnung

Zwei lokale Instanzen zeichneten ein Westbund-gegen-Rot-Gefecht auf der Goldbucht mit Seed 41 auf. Der Netzwerktest `--netscript` gab Bau-, Ausbildungs- und Sammelpunktbefehle. Mit `tools/replay_forward_smoke.gd -- --recorded` spulte die Wiedergabe auf 0:12 vor, lief bis mindestens 0:34 weiter und sprang zurück auf 0:12. Der Zustand bei Takt 720 war nach beiden Sprüngen identisch. Die beim Weiterlaufen geprüften Originalprüfsummen stimmten ebenfalls. Die Aufnahme war knapp 40 Sekunden lang.

### Filmkamera und Spielersicht

Der erste Auftrag der Schattenfront zeigt, warum die Trennung wichtig ist. Während Asha von einem Westbund-Trupp erzählt, marschieren fünf Infanteristen und ein Fahrzeug auf der anderen Talseite. Vor der Änderung verdeckte der Nebel des Krieges alle sechs Darsteller. Die Filmkamera zeigt jetzt die Patrouille samt Gelände. Der Spieler muss das Tal nach der Szene weiterhin selbst erkunden. Entfernte Schauplätze erscheinen mit einem kurzen Kameraschnitt, damit der Ortswechsel während des passenden Funkspruchs abgeschlossen ist.

Die Bilder zeigen die Einleitungen zu Kapitel 1, 3 und 6 jeder Partei im laufenden Spiel. Der zusätzliche Eingabetest überspringt die Schattenfront-Szene mit der Leertaste und prüft die Rückkehr zur normalen Erkundung und Missionssteuerung.

![Je drei Szenen aus den Kampagnen von Westbund, Roter Allianz und Schattenfront](review/kapitelanfaenge.jpg)

### Kampagnenergebnisse

Nach der Einsatzbesprechung und dem Intro ist der erste Figurenauftrag sofort spielbar. Die Tabelle misst die Zeit bis zu seinem Abschluss und bis zum letzten Pflichtziel. Sie vergleicht die Fassung mit vorgeschaltetem Basisbau (Stand `b94d386`) mit den neuen Einstiegen auf Stand `ac7facf`. Beide Messreihen verwenden den Feldtest mit Seed 41 und vierfacher Simulationsgeschwindigkeit. Angegeben sind Minuten und Sekunden auf der Spieluhr.

| Kapitel und erster Handlungsauftrag | Auftrag zuvor erreicht | Auftrag jetzt erreicht | Letztes Ziel zuvor | Letztes Ziel jetzt |
|---|---:|---:|---:|---:|
| R4 · Funke erreicht das Viadukt | 7:59 | 1:05 | 10:08 | 7:24 |
| R5 · Nastja am ersten Mast | 7:00 | 0:57 | 11:50 | 6:28 |
| R6 · Wolkow an der Hauptbrücke | 8:38 | 1:46 | 11:08 | 9:19 |
| R7 · Funke im ersten Tunnelabschnitt | 6:59 | 0:16 | 9:20 | 6:37 |
| S1 · Asha an der ersten Feuerstelle | 5:37 | 1:02 | 6:58 | 5:19 |
| S2 · Karga an der Horchstelle | 5:40 | 0:46 | 7:42 | 3:18 |
| S3 · Asha an der ersten Spur | 6:16 | 0:35 | 8:07 | 4:18 |
| S4 · Jago am Generator | 7:47 | 2:05 | 10:03 | 5:54 |
| S5 · Asha und Lena am Beweiskasten | 7:08 | 0:52 | 11:25 | 8:07 |
| S6 · Asha am Westtunnel | 7:20 | 0:39 | 10:16 | 7:14 |
| S7 · Jago an der Feuerstelle | 7:02 | 0:12 | 8:07 | 4:57 |

Alle elf Kapitel erreichten die Siegmeldung. Der mittlere Zeitpunkt (Median) für den ersten abgeschlossenen Figurenauftrag sank von 7:02 auf 0:52. Die gesamte Spielzeit wurde in mehreren Kapiteln kürzer. Für die Schwierigkeit und das Tempo beim ersten menschlichen Durchspielen stehen Vergleichswerte aus.

Kargas Evakuierung in S2 verteilt die drei Familienwagen auf getrennte Abholorte. Zwei müssen das Lager erreichen. Mit Seed 41 endete der automatisierte Lauf nach 3:12 Minuten mit einem Sieg. Nach einem gezielt herbeigeführten Wagenverlust erreichten die beiden anderen das Lager bei 1:30 und die Mission endete siegreich bei 3:14. Beim Verlust von zwei Wagen erscheint die Niederlagemeldung für zu wenige verbliebene Wagen. Die Gegenprobe verwendet den unten stehenden Kampagnenaufruf mit `--mission=s2 --lost-wagons=1` beziehungsweise `--lost-wagons=2`.

Im Feldtest der Spielstand-Fassung erreichten alle elf Kapitel mit Seed 41 wieder den Sieg. Beim ersten Durchlauf war Nastja am zweiten Mast kurz vor dem Eintreffen der Sanitäter gefallen. Jetzt trifft die Vorhut bei Nastjas Ankunft ein. Die gegnerische Infanterie rückt sichtbar aus dem Osten an, der gegnerische Panzer folgt mit dem Eintreffen des Entsatzes. Am Bahnhof kann der Spieler die Verfolger anklicken und den Rückweg freikämpfen. Bei Asha und Lena löste ihre Ankunft am zweiten Kasten zuvor den Überfall aus, selbst wenn die Eskorte noch unterwegs war. Jetzt beginnt die Kopie mit vier Begleitern vor Ort, und die heranrückende Patrouille wird markiert.

| Letztes Pflichtziel erreicht | Seed 41 | Seed 73 | Seed 101 |
|---|---:|---:|---:|
| Rote Allianz 5 · Nastja zurück in Kessel-Ost | 6:28 | 6:37 | 6:28 |
| Schattenfront 5 · Asha und Lena zurück bei der Runde | 8:36 | 8:09 | 8:42 |

Alle sechs Durchläufe endeten mit der Siegmeldung. Wiederholbar etwa mit `godot --headless --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=s5 --missionauto --missionexit --speed=4 --seed=73`.

In Aurelia wartet der nächste Angriff, bis Wolkows Begleiter an der Kreuzung eingetroffen sind. Am alten Bahnhof bekommt die Eskorte Zeit, während Asha und Lena ihre Beweise heraustragen. Kargas Wagen starten an der erreichbaren Horchstelle. Vom früher erprobten Aufstellpunkt am Dorfrand fanden sie keinen Weg zum Sammelplatz.

Bei der Schattenfront verlangt der Tunnelauftrag in S6 nach wie vor, dass die markierte Patrouille geschlagen wird, bevor Asha weitergeht. Der gleiche Schutz vor einem verfrühten Zielwechsel gilt an der Kreuzung. Die Zeiten entstehen durch reguläre Spielbefehle, Laufwege und Gefechte.

Bei Gefechten um Vorposten meldet Godots Renderer ohne Bildausgabe vereinzelt fehlendes Material. Das frühere R6-Protokoll enthält dieselbe Meldung. Die Feldtests werten das letzte Pflichtziel, die Siegmeldung und den Rückgabewert aus. Die Darstellung der betroffenen Gebäude im Gefecht bleibt hier ungeprüft.

Dorns Werkstatt (S4) verbindet die Lieferung mit der Reparatur. Jago untersucht zuerst den Generator. Dann bringt der Spieler zwei Ersatzteilwagen zur Werkstatt. Erst ab ihrer Ankunft läuft die 22-sekündige Reparatur, anschließend öffnet sich der Auftrag für die Kavernen. Im automatisierten Durchlauf mit Seed 41 kamen die Wagen bei 3:40 an. Der Generator lief bei 4:02, die Mission endete bei 5:55 mit einem Sieg.

Die Reparatur braucht Jago 22 Sekunden am Generator. Verlässt er den Bereich, springt der Zähler zurück. Der Gegenlauf mit `--mission=s4 --interrupt-repair` versetzte Jago nach Beginn der Reparatur ins Lager. Bei 3:48 war der Rücksprung verifiziert. Der Feldtest führte Jago zur Werkstatt zurück, beendete die Reparatur bei 6:15 und erreichte anschließend die Siegmeldung.

Die rote Vorhut greift jetzt die Werkstatt an, während Jago den Generator repariert. Bei Seed 41 begann der Angriff bei 3:44, die Reparatur endete bei 4:01. Bei Seed 73 waren es 3:43 und 4:00. Beide Feldtests erreichten die Siegmeldung.

### Gefechtsergebnisse

Die folgende Messreihe stammt aus der Fassung vor den einnehmbaren neutralen Anlagen. Sie lässt sich auf Stand `850603b` oder im neueren Spiel mit `--nooutposts` wiederholen. Pro Zelle stehen der Sieger von der Standardseite und der Sieger nach Tausch der Startorte, jeweils mit Spielzeit. Links in der Paarung steht Spielerplatz 0. Alle drei Paarungen spielen auf allen drei Kartentypen. Die Goldbucht läuft nach den normalen Vernichtungsregeln.

| Paarung | Weites Land | Südbrücke | Goldbucht |
|---|---|---|---|
| Westbund gegen Rote Allianz | Rot 7:37 / Rot 9:06 | beide offen bei 15:00 | Rot 9:00 / West 7:49 |
| Westbund gegen Schattenfront | Schatten 7:56 / Schatten 7:35 | Schatten 9:19 / Schatten 9:19 | West 7:56 / West 7:54 |
| Rote Allianz gegen Schattenfront | Schatten 7:37 / Schatten 8:07 | Schatten 10:21 / Rot 12:27 | Schatten 9:08 / Schatten 8:39 |

Bei Seed 41 gewinnen Schattenfront, Rote Allianz und Westbund neun, vier und drei der 18 Partien. Zwei laufen bei Minute 15 noch. Beim Westbund kehrt sich die Paarung gegen die Schattenfront zwischen Land und Küste auf beiden Startseiten um. In der ausführlich protokollierten Landpartie gegen Rot setzte die rote KI ihre Flächenfähigkeit nach neun Sekunden ein. Für Menschen gilt auf Leicht und Mittel eine dreiminütige Schonfrist für offensive KI-Fähigkeiten. Diese Unterscheidung gehört zur Interpretation der KI-Partien.

Die Gegenprobe mit Seeds 17 und 101 umfasste acht weitere Partien Westbund gegen Schattenfront. Auf Weites Land gewann die Schattenfront bei Seed 17 beide Starts (9:45 und 8:00). Bei Seed 101 gewann sie den Standardstart in 7:32 und verlor den Rückkampf in 8:07. Auf der Goldbucht gewann West bei Seed 17 beide Starts (8:00 und 10:06). Bei Seed 101 siegte die Schattenfront in 13:50, der Rückkampf war bei 15:00 offen. Über alle drei Seeds gewinnt West damit auf Land 1 von 6, auf der Küste 4 von 6. Eine pauschale Verstärkung des Westbunds würde auch die günstigere Küstenpaarung verändern.

### Gefechte mit einnehmbaren Anlagen

Auf Stand `3be3f00` wurde das ganze Raster mit Ölpumpen, Feldlazarett, Reparaturhof und Funkturm wiederholt. Die 18 Ergebnisse beziehen sich auf KI-Seed 41. Jede Zelle nennt zuerst den normalen, dann den getauschten Start. „Offen“ bedeutet, dass nach 15 Spielminuten beide Parteien noch im Spiel waren.

| Paarung | Weites Land | Südbrücke | Goldbucht |
|---|---|---|---|
| Westbund gegen Rote Allianz | Rot 7:45 / Rot 11:25 | Rot 12:10 / offen | Rot 7:37 / West 9:49 |
| Westbund gegen Schattenfront | Schatten 9:11 / Schatten 7:30 | offen / offen | West 8:13 / West 9:17 |
| Rote Allianz gegen Schattenfront | Schatten 7:35 / offen | offen / Rot 14:33 | Schatten 7:07 / Rot 8:24 |

Rot gewinnt sechs, Schatten vier, West drei Partien. Fünf bleiben offen. Auf offenem Land verliert der Westbund alle vier Begegnungen. Auf der Goldbucht gewinnt er drei von vier. Für die Balance hat damit die Eröffnung auf offenem Land Vorrang vor einer fraktionsweiten Änderung. Die Tests laufen mit achtfacher Spielgeschwindigkeit. Die Erträge und Befehlsintervalle neutraler Anlagen hängen in dieser Fassung teilweise vom Physiktakt ab. Für die Balance bei normaler Geschwindigkeit braucht es eigene Messungen.

### Westbund im normalen Spieltempo

Die Gegenprobe auf Stand `ed3ece5` verwendet denselben KI-Seed 41 und `--speed=1`. Auf Weites Land verlor West gegen die Schattenfront in 7:46 und 7:24. Auf der Goldbucht verlor West den Standardstart in 9:21 und gewann den getauschten Start in 9:29. Das zeigt bereits am Küstenduell, warum die Ergebnisse einer beschleunigten Partie allein für eine Balanceentscheidung zu wenig sind.

Auf Weites Land hatten beide Westbund-Starts nach zwei Minuten drei fertige Reaktoren für einen Stromverbrauch von 8 bei einer Produktion von 35. In Kaserne und Waffenfabrik standen jeweils zwei Aufträge an. Der Westbund hatte noch 10.390 bzw. 10.615 Credits. Eine Minute später war die Waffenfabrik auf beiden Seiten leer. Beim Standardstart lagen 24.960 Credits, 740 Eisen, 830 Öl und 25 Stahl im Lager. Ein Falke-Kampfpanzer braucht 30 Stahl. Die einzige Schmelze im Nachschubzentrum lieferte einen Stahl pro Spielsekunde. West hatte nach drei Minuten auf beiden Startseiten noch vier Sammler und 28 bewaffnete Einheiten, Schatten 66 bzw. 63. Die reine Zahl der Einheiten berücksichtigt ihre unterschiedlichen Kosten und Fähigkeiten nicht.

Der Westbund baut in Landgefechten den ersten Reaktor für seine Produktionsgebäude. Danach bestimmen die Verbraucher einschließlich laufender Bauaufträge den weiteren Strombedarf. Fehlt Stahl für einen Kampfpanzer, obwohl Eisen, Öl und genügend Geld bereitliegen, bestellt die KI ein zweites Nachschubzentrum. Sind Kaserne und Waffenfabrik ausgelastet und zwei weitere Panzer finanzierbar, kann sie eine zweite Kaserne bauen. Beide Entscheidungen nutzen dieselben Preise, Rohstoffe und Bauzeiten wie ein menschlicher Spieler.

Bei Seed 41 standen auf der Standardseite nach zwei Minuten zwei Kasernen und zwei Nachschubzentren, bei einem Strombedarf von 12 und einer Erzeugung von 15. Nach drei Minuten hatte West 41 bewaffnete Einheiten auf der Standardseite und 39 auf der Gegenseite. Im bisherigen Stand waren es jeweils 28. Allein die bedarfsgerechte Reaktorplanung ließ West auf beiden Seiten verlieren. Mit einer zusätzlichen Kaserne verlor West in 10:19 und 9:37. Erst der kombinierte Ausbau einschließlich der Stahlproduktion führte bei diesem Seed auf beiden Startseiten zum Sieg.

| Karte und KI-Seed | Standardseite vorher | Standardseite mit Ausbau | Getauschte Seite vorher | Getauschte Seite mit Ausbau |
|---|---|---|---|---|
| Weites Land 17 | Schatten 8:26 | West 8:04 | Schatten 8:12 | West 10:15 |
| Weites Land 41 | Schatten 7:46 | West 7:04 | Schatten 7:24 | West 8:00 |
| Weites Land 101 | Schatten 9:02 | West 8:50 | Schatten 7:46 | Schatten 13:04 |
| Goldbucht 41 | Schatten 9:21 | Schatten 9:21 | West 9:29 | West 9:29 |

Auf Weites Land gewinnt der Westbund fünf der sechs Gefechte gegen die Schattenfront. Vorher verlor er alle sechs. Bei Seed 101 von der getauschten Seite gewinnt die Schattenfront auch mit dem Ausbau. Die ausgewiesene Küstenpartie besitzt einen eigenen Flottenaufbau. Eine Vorfassung mit geänderter Küsten-Stromplanung kostete West dort den Sieg von der getauschten Seite. In der veröffentlichten Fassung behält die Flotten-KI ihre Baufolge. Beide Küstenduelle wiederholten das Ergebnis und die Spielzeit der Ausgangsfassung.

Die Gegenprobe gegen die Rote Allianz auf Weites Land lief ebenfalls in normalem Tempo mit Seed 41. West gewann den Standardstart in 7:34, Rot den getauschten Start in 13:31. Das ergibt für diesen Gegner zwei verschiedene Sieger auf derselben Karte. Für eine allgemeine Siegquote ist die Stichprobe zu klein.

Auf der Südbrücke wurden zusätzlich die beiden früheren Rückschritte der Schattenfront gegen Rot im bisherigen Prüfprofil (`--speed=8 --endgame --verify-opening --verify-win`) wiederholt. Seed 73 gewann auf der Standardseite in 9:15, Seed 101 in 25:15. Die [vollständige Messreihe für beide Startseiten](schattenfront-mittelspiel.md#endgefecht-mit-neutralen-anlagen) enthält alle sieben Seeds.

### Nach dem Fall der letzten gegnerischen Basis

Im ursprünglichen Generäle setzt die Spiellogik beim Einrichten der Partie die Siegbedingung `VICTORY_NOBUILDINGS`. In Stahlfronts Vernichtungsgefecht zählt auch ein verbliebener Nachschub-Lkw. Dadurch kann eine Armee nach dem Verlust ihrer Gebäude weiterkämpfen. Ein einzelner Lkw konnte allerdings den Sieg hinauszögern, obwohl ihn ein gegnerischer Bautrupp schon entdeckt hatte. [Spiellogik des EA-Grundspiels](https://github.com/electronicarts/CnC_Generals_Zero_Hour/blob/main/Generals/Code/GameEngine/Source/GameLogic/System/GameLogic.cpp#L1371-L1373)

Im nachgestellten Gefechtsende hatte der Angreifer noch sein Hauptquartier. Sein Panzer konnte den letzten gegnerischen Lkw von seiner Position aus nicht sehen. Auf der Goldbucht (Westbund, Standardstart) und der Südbrücke (Rote Allianz, getauschter Start) kam die Meldung des Bautrupps beim Panzer auf Stand `1e514d1` innerhalb von 45 Spielsekunden nicht an. Beide Gefechte waren am Testlimit offen.

Wenn das letzte feindliche Gebäude gefallen ist, können bereits ausgerückte Angreifer nach Abschluss ihres Auftrags einen unbewachten Nachzügler verfolgen. Eigene Einheiten und Gebäude liefern die Sichtmeldung. Bei sichtbaren bewaffneten Gegnern gilt die Gefechtsplanung der jeweiligen Partei. Im Test bleibt der Lkw zunächst verborgen. Dann sieht der Bautrupp den Lkw mit Begleitschutz. Erst nach dem Ausfall der Eskorte übernimmt der freie Panzer den Lkw als Ziel. Der Westbund gewinnt die Begegnung auf der Goldbucht nach 20,2 Sekunden, die Rote Allianz auf der Südbrücke nach 18,2 Sekunden. Der Infanterist mit Wachbefehl bleibt in beiden Fällen an der eigenen Basis.

Die Begegnung lässt sich mit `godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=coast --faction=west --opponent=red --speed=1 --aiseed=41 --noevents --nachhut` wiederholen. Für die Südbrücke gelten `--arena=bridge --faction=red --opponent=west --swap-starts`. Der Test stellt die Einheiten auf und schaltet den weiteren Basisbau aus. Sicht, Fahrt, Beschuss und Sieg laufen nach den normalen Spielregeln.

Auf den jeweils anderen Startseiten gewann West auf der Südbrücke in 18,2 Sekunden, Rot auf der Goldbucht ebenfalls in 18,2 Sekunden. Die Schattenfront übernahm die Meldung auf Weites Land und erreichte den Sieg in 22,2 Sekunden. In allen fünf Durchläufen blieb die Wache auf ihrem Posten.

Eine erste Versuchsfassung schickte auch die mobile Reserve auf die Suche. Damit gewann die Schattenfront Seed 101 von der Standardseite in 15:41, im direkten Kontrolllauf mit der KI von `1e514d1` in 25:15. Seed 137 von der Gegenseite blieb mit derselben Änderung bei 30:00 offen. Zuvor gewann Rot in 10:32. Beim Zeitlimit sah die Schattenfront alle fünf verbliebenen roten Schnellboote. Rot sah den gegnerischen Gleiter. Die frühzeitige Suche mit der Reserve wurde deshalb verworfen. Diese Zeiten stammen aus dem Prüfprofil mit `--speed=8 --endgame --verify-opening`.

Im freien Küstenduell gegen Rot zeigt sich eine frühere Schwäche des Westbunds. Bei KI-Seed 41 hatten auf beiden Startseiten nach fünf Minuten beide Parteien vier Sammler und sechs fertige Produktionsgebäude. Auf der Standardseite verlor West zwischen 5:52 und 5:56 vier Logistik-Lkw, auf der getauschten Seite zwischen 5:33 und 5:39. Bei 6:00 besaß West auf der Standardseite keinen Sammler mehr und auf der anderen Seite einen. Rot hatte jeweils vier. Rot gewann bei normalem Spieltempo in 7:50 und 9:09. Die Kontrollläufe mit der bisherigen und der neuen KI ergaben auf beiden Seiten dieselben Zeitreihen und Verlustmeldungen. Für die nächsten Küstengefechte hat der Schutz der Zufahrten zum Nachschub Vorrang.

Auf der Südbrücke gewann bei denselben Einstellungen der Westbund auf der Standardseite in 10:37 und von der Gegenseite in 10:23. Die Gefechtsprotokolle auf `1e514d1` und `5b7069f` stimmten auch hier für beide Startseiten überein. In dieser Stichprobe wechseln beide Siege mit der Karte zur jeweils anderen Partei. Für die Paarung Schattenfront gegen Rote Allianz lief eine gesonderte [Südbrücken-Serie über sieben Seeds und beide Startseiten](schattenfront-mittelspiel.md#sichtmeldungen-nach-dem-verlust-der-gegnerischen-basis).

### Nachschub und Überfälle

Beim Nachschub unterscheiden sich die drei Parteien in Generäle stärker. Die installierte Steam-Fassung führt in `INI.big` den Chinook der USA mit Transportplätzen, den chinesischen Nachschub-Lkw und den IBG-Arbeiter mit jeweils eigener Steuerung. Wer den Chinook für einen Truppentransport abzieht, verzichtet während dieses Flugs auf seine Lieferung. Stahlfronts drei Sammler fahren alle über Land. Der Westbund-Lkw fasst 360 Einheiten Nachschub, der rote Lkw inzwischen 345, der schnellere Schattenfront-Pickup 265. [EA-Handbuch, Chinook und Nachschub-Lkw](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf#page=29)

Wenn ein neuer Angriff auf einen eigenen Sammler oder ein Nachschubzentrum beginnt, meldet das Spiel sofort den Namen des Ziels. Die Leertaste springt zum Trefferort. Zuvor konnte ein Treffer auf eine Kampfeinheit die Warnung zwölf Sekunden lang verdrängen. In der Probe wird zuerst ein Panzer getroffen, eine Sekunde später ein Lkw. Vor der Änderung blieb der Kamerasprung beim Panzer. Jetzt verweist er auf den Lkw. Weitere gleichzeitige Treffer lassen den Kamerasprung dort. Nach einer Feuerpause löst auch das angegriffene Nachschubzentrum seine eigene Warnung aus.

Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/supply_alert_smoke.gd -- --autostart --faction=west`.

Auf der Goldbucht führte der Fahrweg der acht verlorenen Westbund-Lkw bei Seed 41 auf beiden Startseiten in einen roten Bodenverband. Alle acht fuhren beim letzten Treffer noch zum Vorkommen. Sechs Abschüsse gingen an Panzerfaust-Trupps, einer an einen Gatling-Flakpanzer und einer an einen Volksgrenadier. Beim ersten Verlust auf der Standardseite standen im Umkreis von 32 Spieleinheiten 17 bewaffnete Gegner und zwei eigene bewaffnete Einheiten.

Die Westbund-KI prüft ausgedehnte Sammelfahrten anhand eigener Sichtmeldungen. Reichen mehrere gegnerische Waffen an die Fahrstrecke und fehlt Begleitschutz, sucht sie auf der eigenen Seite ein erreichbares Vorkommen desselben Rohstoffs. Sie prüft Hin- und Rückfahrt. Fehlt eine Alternative, kann sie den leeren Lkw über einen freien Rückweg zum Nachschubzentrum schicken. Dort wartet er, solange der Verband die Strecke bedroht.

In der nachgestellten Begegnung bewachten drei rote Infanteristen ein entferntes Depot. Erst als eine Westbund-Drohne sie sah, wechselte der Lkw zum anderen Depot. Am Nachschubzentrum kamen auf beiden Startseiten je 360 Credits an, nach 5,0 beziehungsweise 4,1 Sekunden. Die bisherige KI erwirtschaftete in den zwölf beobachteten Sekunden auf beiden Seiten null Credits. Nach Erschöpfung des Ausweichdepots wartete der neue Fahrer am Nachschubzentrum und nahm die ursprüngliche Route nach Beseitigung der Wache wieder auf. Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/convoy_route_smoke.gd -- --map=41` und zusätzlich `--swap-starts` für die Gegenseite.

Im Gefechtsbericht lässt sich für verlorene Sammler und wichtige Gebäude die Einheit ablesen, die den letzten Treffer erzielte. Bei einem Flächenangriff ohne zugeordnete Einheit erscheint der Spielerplatz des Angreifers. Die Zeitleiste berücksichtigt nur die bis zum gewählten Zeitpunkt eingetretenen Verluste. Ältere Spielstände behalten ihre vorhandenen Verlustmeldungen. Die Anzeige lässt sich mit `godot --headless --fixed-fps 30 --script res://tools/battle_review_loss_smoke.gd -- --autostart --faction=west` prüfen.

Die erste Routenplanung führte auf der Goldbucht bei Seed 73 zu einer früheren Niederlage. West hielt zwar Lkw zurück, verlor aber Werft und Schildrelais an Panzerfaust-Trupps. Inzwischen vergleicht die KI den Begleitschutz mit den Gegnern, die denselben Abschnitt der Straße unter Feuer nehmen können. Ein eigener Bautrupp oder eine Drohne kann Sicht melden. Zwei Panzer, die die drei Infanteristen am Vorkommen erreichen, reichen in der Probe für die Weiterfahrt. Drei entlang der Straße verteilte Einzelposten lösen dort ebenfalls keinen Rückzug aus.

Gerät eine eigene Produktionsstätte oder ein Schildrelais unter Beschuss, können außerdem nahe Kampftruppen den gesichteten Angreifer abfangen. In der Probe mit einem auf 175 Trefferpunkte beschädigten Hauptquartier fuhr der einzige Buggy zuvor an einem angreifenden Panzerfaust-Trupp vorbei. Die Zentrale fiel nach 14,4 Sekunden. Mit dem neuen Befehl griff der Buggy nach 1,1 Sekunden ein. Auf beiden Startseiten blieb die Zentrale mit 122 Trefferpunkten stehen. Der Angreifer fiel nach 4,7 beziehungsweise 5,0 Sekunden. Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/production_guard_smoke.gd -- --map=41`.

### Schildnetz für den Westbund-Nachschub

Ein versorgtes Schildrelais schützt im freien Gefecht jetzt auch die eigenen Logistik-Lkw. Der Schild baut sich bis auf 76 Punkte auf. Verlässt der Lkw den Relaisbereich oder fällt der Strom aus, verliert er den Schutz. Im Test `tools/west_supply_shield_smoke.gd` auf beiden Goldbucht-Startseiten überlebte ein voll abgeschirmter Lkw 400 Punkte an eingehendem Schaden mit 56 Trefferpunkten. Der ungeschützte Lkw fiel. Der Feldtest prüft den Schutzmechanismus und keine vollständige Partie.

Die Westbund-KI berücksichtigt beim Bau eines Schildrelais den befahrbaren Weg eines aktiven Sammlers zum Vorkommen. Sie bewertet die Abdeckung entlang des Wegs und hält den Grundriss samt Rand frei von den erfassten Wegpunkten. Im Standorttest erteilte sie auf beiden Goldbucht-Startseiten einen regulären Bauauftrag. Der gewählte Standort deckte alle 16 beziehungsweise 10 Messpunkte der jeweils vorbereiteten Route ab. Die Probe lässt sich mit `tools/west_supply_shield_smoke.gd -- --demo --map=41 --faction=west --opponent=red --ai-relay` wiederholen.

Vier Paare vollständiger Goldbucht-Gefechte verglichen die truck-spezifische Abschirmung samt Standortwahl mit der bisherigen Schildrelais-Funktion. Seed 41, mittlere Schwierigkeit, achtfaches Tempo, Gefechtsereignisse aus. Gezählt wurden Lkw-Verluste vor 8:00 und über das gesamte Gefecht die unterschiedlichen Westbund-Lkw, die bei einer Sekundenerhebung Schildpunkte hatten.

| Gegner | Start West | Lkw mit Schild | Verluste vor 8:00 ohne → mit | Ausgang ohne → mit |
|---|---|---:|---:|---|
| Rot | Standard | 5 | 0 → 1 | West 10:04 → West 8:07 |
| Rot | Getauscht | 4 | 3 → 8 | West 10:29 → Rot 11:01 |
| Schattenfront | Standard | 5 | 14 → 2 | Schattenfront 9:17 → West 8:02 |
| Schattenfront | Getauscht | 8 | 4 → 4 | West 9:40 → West 9:25 |

In der Stichprobe sank die Summe früher Lkw-Verluste von 21 auf 15. Die Verbesserung konzentriert sich auf den Standardstart gegen Schattenfront. Gegen Rot von der Gegenseite häuften sich die Verluste. West gewann in beiden Fassungen drei Partien. Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=west --opponent=red --aiseed=41 --speed=8 --noevents --nachschubschild`. Für die Referenz `--no-convoy-shields` ergänzen. Für die Gegenprobe `--swap-starts` bzw. `--opponent=shadow` verwenden.

Die Gegenprobe gegen Rot vom getauschten Start trennte Standortwahl und Schutz. Bei gleichen Einstellungen und Seed 41 ergab sie:

| Änderung | Lkw-Verluste vor 8:00 | Relaisverluste vor 8:00 | Ausgang |
|---|---:|---:|---|
| Bisherige Platzierung, kein Lkw-Schild | 3 | 0 | West 10:29 |
| Bisherige Platzierung, Lkw-Schild | 1 | 1 | Rot 12:31 |
| Routennaher Standort, kein Lkw-Schild | 6 | 4 | Rot 11:29 |
| Routennaher Standort, Lkw-Schild | 8 | 4 | Rot 11:01 |

Mit beiden Änderungen fielen zwischen 6:30 und 7:04 vier Relais. Das erste zerstörte ein Panzerfaust-Trupp, die drei weiteren Raketen-Schnellboote. Eine Versuchsfassung wartete nach einem Verlust 45 Sekunden mit dem Wiederaufbau. Sie verlor bis 8:00 nur ein Relais und sieben Lkw, aber das Gefecht bereits bei 8:43. Die Wartezeit wurde verworfen. Für die isolierten Vergleichsläufe den Gefechtsaufruf um `--swap-starts --verlauf --fixed-relay-placement` beziehungsweise `--swap-starts --verlauf --no-truck-shield` ergänzen.

Die überarbeitete Standortwahl verwirft Plätze in Reichweite gesichteter Gegner und meidet den Ort eines gerade verlorenen Relais für 45 Sekunden. In der Gegenprobe gegen Rot fielen bis 8:00 zwei statt vier Relais. Beide fielen durch Panzerfaust-Trupps. Die Lkw-Verluste blieben bei acht und Rot gewann bei 11:44 statt 11:01. Gegen Schattenfront vom Standardstart blieben es zwei Lkw-Verluste und West gewann bei 7:26 statt 8:02. Die Rückschrittprobe gegen Rot bleibt damit offen.

### Verladeposten der Roten Allianz

Zwei eigene, nicht niedergehaltene Volksgrenadiere oder Panzerfaust-Trupps mit Wachbefehl direkt am Vorkommen halbieren die Ladezeit eines roten Nachschub-Lkw. Damit kann die Allianz Infanterie einsetzen, um einen Engpass bei kurzen Nachschubrouten zu entlasten. Der Test `tools/red_loading_smoke.gd` ergab von beiden Goldbucht-Startseiten 1,2 statt 2,4 Sekunden für die volle Ladung von 345 Credits. Ein gegnerischer Grenadier ersetzte keine eigene Wache. Unter Niederhalten einer Wache und beim Westbund-Lkw blieb es bei 2,4 Sekunden. Der Test misst den Ladevorgang, nicht die Fahrzeit oder den Effekt auf die Balance.

Im Routenversuch stand derselbe Lkw jeweils 45 Spielsekunden im Einsatz. Beide Wachen standen seitlich vom Fahrweg, die Gegner-KI war aus. Beim kurzen Weg lieferte der Lkw auf beiden Goldbucht-Startseiten 12.420 statt 6.210 Credits. Mit einem Lager nahe der Basis (27,9 bzw. 41,7 Geländeeinheiten Luftlinie) brachte er 2.070 statt 1.725 bzw. 1.380 statt 1.035 Credits. Das entspricht auf beiden längeren Wegen einer zusätzlichen Fahrt. Die Versuche decken die Ausgaben für Wachen und die Wirkung gegnerischer Angriffe nicht ab. Aufruf wie oben mit `--measure-route`, für den Weg zur Basis zusätzlich `--long-route`.

Die rote KI besetzt im freien Gefecht zwei erreichbare Standorte seitlich des Fahrwegs. Bei einem Überfall am Verladepunkt halten die Wachen ihre Position und behalten ihr Ziel. Bei einem Alarm an anderer Stelle werden sie wieder frei. Die Probe mit `tools/red_loading_smoke.gd -- --demo --map=41 --faction=red --opponent=shadow --ai-post` prüft beide Fälle. Die [Gefechte auf drei Handkarten](handkarten-balance.md) untersuchen zusätzlich die Sicherung entfernter Vorkommen.

Vier Paare vollständiger Goldbucht-Gefechte verglichen dieselbe KI mit und ohne Verladeposten. Seed 41, mittlere Schwierigkeit, achtfaches Tempo und keine Gefechtsereignisse. Das Einkommen umfasst sämtliche Einnahmen der Roten Allianz bis Minute acht. Die Ladespalte zählt begonnene beschleunigte Ladungen im gesamten Gefecht.

| Gegner | Start Rot | Beschleunigte Ladungen | Einkommen bei 8:00 ohne → mit | Ausgang ohne → mit |
|---|---|---:|---:|---|
| Schattenfront | Standard | 0 | 49.335 → 49.335 | Rot 8:49 → Rot 8:49 |
| Schattenfront | Getauscht | 6 | 56.234 → 57.694 | Schattenfront 10:29 → offen bei 15:00 |
| Westbund | Standard | 44 | 55.064 → 52.439 | Offen bei 15:00 → offen bei 15:00 |
| Westbund | Getauscht | 125 | 56.119 → 58.524 | West 14:11 → offen bei 15:00 |

Beschleunigte Ladungen sind ein direkter Beleg für die Nutzung. Das Gesamteinkommen kann trotz des Ladebonus sinken, wenn sich das Gefecht anders entwickelt. Für einen allgemeinen Balanceeffekt fehlen weitere Seeds und Karten. Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=red --opponent=west --aiseed=41 --speed=8 --noevents --verladeposten`. Für die Referenz `--no-loading-posts`, für den Rückkampf `--swap-starts` ergänzen und für die andere Paarung `--opponent=shadow` wählen.

### Der Schwarzmarkt als Nachschublager


Die Schattenfront kann ihren Schwarzmarkt als zweite Anlaufstelle für Pickups nutzen. Per Rechtsklick weist der Spieler einem Pickup den fertig gebauten Schwarzmarkt als Lager zu. Der Händler kann dadurch nahe einem Vorkommen zugleich Forschungsgebäude und Abgabestelle sein. Wird er zerstört, sucht der Pickup einen regulären Umschlagplatz. Der Test `tools/shadow_market_smoke.gd` prüft auf beiden Goldbucht-Startseiten die Zuweisung über den normalen Rechtsklick, eine Lieferung von 137 Credits, die Rückkehr zum Umschlagplatz und die Beschränkung auf Schattenfront-Pickups.

Mit `godot --headless --fixed-fps 30 --script res://tools/shadow_market_smoke.gd -- --compare-routes` fährt derselbe Pickup auf der Goldbucht je 45 Spielsekunden zwischen dem Vorkommen und einem der beiden Lager. Für die andere Startseite kommt `--swap-starts` hinzu. Beide Gebäude stehen während beider Messungen. Der Pickup beginnt leer am gleichen Vorkommen. Gemessen wird ausschließlich abgelieferte Fracht bei abgeschalteter Gegner-KI.

| Startseite | Umschlagplatz an der Basis, Luftlinie und Ertrag | Schwarzmarkt am Vorkommen, Luftlinie und Ertrag |
|---|---:|---:|
| Standard | 27,9 · 1.325 Credits | 10,3 · 4.505 Credits |
| Getauscht | 41,7 · 795 Credits | 10,3 · 2.650 Credits |

Die Messung beziffert den Vorteil der kürzeren gewählten Route. Baukosten, Forschungszeit und Angriffe auf das vorgeschobene Lager bestimmen in einer Partie, ob sich diese Platzierung lohnt.

Die Schattenfront-KI kann im freien Gefecht einen vorhandenen Schwarzmarkt für leere Pickups als Abgabestelle wählen. Sie prüft, ob der Weg vom Vorkommen dorthin befahrbar und kürzer ist, und berücksichtigt gesichtete Gegner auf der Route. Auf beiden Goldbucht-Startseiten wählte sie in der Probe zunächst den Schwarzmarkt und wich beim Auftauchen dreier gesichteter Gegner auf den Umschlagplatz aus. Ein bereits beladener Pickup behielt sein Ziel. Für diese Probe beim selben Testskript `--ai-routes` anstelle von `--compare-routes` verwenden.

Vier vollständige KI-Duelle auf der Goldbucht zeigen, wie oft diese Wahl aus einem regulären Basisaufbau entsteht. Gemessen auf Stand `99ad3c1` vor der Einführung von Flankenschaden und Niederhalten. Seed 41, mittlere Schwierigkeit, achtfaches Tempo und keine Gefechtsereignisse. Die Messung fragt die Zuweisung einmal pro Spielsekunde ab.

| Gegner | Start der Schattenfront | Markt fertig | Erste Zuweisung | Max. Pickups | Ausgang vorher | Ausgang mit neuer KI |
|---|---|---:|---:|---:|---|---|
| Rot | Standard | 2:39 | 4:31 | 3 | Schattenfront 8:56 | Schattenfront 9:15 |
| Rot | Getauscht | 2:17 | 3:37 | 2 | Rot 9:32 | Rot 9:04 |
| West | Standard | 2:31 | 5:35 | 1 | Offen bei 15:00 | Schattenfront 8:11 |
| West | Getauscht | 5:11 | Keine | 0 | West 12:37 | West 12:37 |

Wiederholbar mit `godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=coast --faction=shadow --opponent=red --aiseed=41 --speed=8 --noevents --schwarzmarkt`. Für den Rückkampf `--swap-starts` ergänzen, für den Westbund `--opponent=west` setzen. Die vier Referenzläufe verwenden dieselbe Spielszene und dieselben Testbedingungen mit der KI aus `2e39fe5`. Die Fertigstellungszeit des Markts blieb in allen Paaren gleich. Ein zuvor offenes Gefecht wurde zum Sieg, zwei Gefechte gegen Rot behielten ihren Sieger und änderten ihre Dauer in unterschiedliche Richtungen. Für eine Aussage zur Siegquote fehlen weitere Seeds und Karten.

### Vier Küstengefechte mit Routenwahl und Gebäudeschutz

Der Westbund spielt gegen die Rote Allianz auf der Goldbucht, mit mittlerer Schwierigkeit, Gefechtsereignissen und normalem Spieltempo. Dieselben zwei KI-Seeds laufen von beiden Startseiten. Die Verlustzahl umfasst alle Westbund-Lkw bis unmittelbar vor 8:00 oder bis zum früheren Partieende. Auch nachgebaute Fahrzeuge zählen. In der ersten Referenzpartie endete das Gefecht bereits bei 7:50.

| KI-Seed und West-Start | Erster Lkw-Verlust vorher → jetzt | Lkw-Verluste vor 8:00 vorher → jetzt | Ergebnis vorher | Ergebnis jetzt |
|---|---|---|---|---|
| 41, Standard | 5:52 → 7:29 | 6 → 5 | Rot 7:50 | Rot 8:18 |
| 41, Gegenseite | 5:33 → 6:17 | 14 → 9 | Rot 9:09 | Rot 9:51 |
| 73, Standard | 6:11 → 6:11 | 11 → 1 | Offen bei 15:00 | Offen bei 15:00 |
| 73, Gegenseite | 6:02 → 6:02 | 6 → 6 | West 8:52 | West 9:21 |

Die Zahl der verlorenen Lkw sank in dieser Stichprobe von 37 auf 21. Bei Seed 41 hatte West jetzt bei 6:00 auf beiden Seiten vier Sammler, vorher null und einen. Rot gewann weiterhin beide Partien. Bei Seed 73 auf der Standardseite verlor die Versuchsfassung mit reiner Routenwahl in 9:17. Eine abschnittsweise Prüfung der Eskorte allein verlängerte die Partie auf 10:05. Mit zusätzlichem Gebäudeschutz besaß West beim Zeitlimit 30 bewaffnete Einheiten und sechs Produktionsgebäude, Rot eine bewaffnete Einheit und vier Produktionsgebäude. In der Ausgangsfassung standen zu diesem Zeitpunkt 36 bewaffnete Westbund-Einheiten ohne bewaffneten Gegner auf der Karte. Auch diese Partie war offen.

Der Wiederholungslauf mit der veröffentlichten KI (`404c514`) auf der Goldbucht ergab für Seed 41 vom Standardstart dieselben Verlustmeldungen und Minutenwerte wie die Messreihe. Rot gewann in 8:18. Auf der Südbrücke gewann bei denselben Einstellungen West gegen Rot von beiden Seiten, in 10:55 und 10:33. Vor der Änderung waren es 10:37 und 10:23. Auf Weites Land gewann West vom Standardstart gegen die Schattenfront in 9:13.

In diesen Partien fasste der rote Lkw noch 300 Einheiten. Mit 345 Einheiten Ladung (`16809ca`) gewann Rot in einer gesonderten Reihe bei achtfachem Tempo sieben von 18 Partien gegen die Schattenfront, zuvor fünf von 18. Gegen den Westbund gewann jede Partei achtmal, zwei Partien waren nach 15 Spielminuten offen. [Ergebnisse nach Ladung und Gegner](anlagen-balance.md#nachtrag-ladung-des-roten-nachschub-lkw)

Die Referenz-KI ist unter `b0ba503` verfügbar. Zum Wiederholen dient `godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=coast --faction=west --opponent=red --aiseed=41 --speed=1 --verlauf`. Für den zweiten Seed gilt `--aiseed=73`, für die Gegenseite zusätzlich `--swap-starts`. Die gesonderte [Messung über 108 Partien mit und ohne neutrale Anlagen](anlagen-balance.md) verwendet achtfaches Tempo und abgeschaltete Gefechtsereignisse.

### Aufrufe und Bedingungen

Die Feldtests verwenden Godot 4.7.2 und 30 feste Bilder pro Sekunde. Der Kampagnentest startet über die normale Missionsauswahl mit vorgegebener Kapitelkennung. Der Testspieler baut und bezahlt seine Armee, gibt Gruppenbefehle und eskortiert die benannten Figuren. Schaden und Wege werden regulär simuliert. `--missionexit` hält den persönlichen Kampagnenfortschritt aus dem Test heraus. Die historische Tabelle der wesentlich kürzeren Kapitel beschreibt die frühere Fassung. [Früherer Spielbericht](kampagnen-spieltest.md)

```powershell
$kapitel = 'r4','r5','r6','r7','s1','s2','s3','s4','s5','s6','s7'
foreach ($id in $kapitel) {
    godot --headless --fixed-fps 30 --script res://tools/campaign_field_test.gd -- "--mission=$id" --missionauto --missionexit --speed=4
    if ($LASTEXITCODE -ne 0) { throw "Kapitel $id fehlgeschlagen" }
}
```

Für die Gefechte gelten KI-Schwierigkeit Mittel, KI-Seed 41 und 15 Minuten Spielzeit oder eine frühere Entscheidung. Jede Paarung spielt in derselben Reihenfolge einmal mit und einmal ohne `--swap-starts`. Ein offenes Gefecht zum Zeitlimit hat keinen Sieger. Ein Seed erlaubt eine Gegenprobe auf der Karte, aber keine allgemeine Siegwahrscheinlichkeit.

```powershell
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=bridge --faction=west --opponent=red --aiseed=41 --speed=8
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=bridge --faction=west --opponent=red --aiseed=41 --speed=8 --swap-starts
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=30 --arena=land --faction=west --opponent=shadow --aiseed=41 --speed=1 --verlauf
godot --headless --fixed-fps 30 --script res://tools/music_cues_smoke.gd -- --autostart --faction=red
```

Der LAN-Test startet mit `--script res://tools/match_chat_smoke.gd -- --lobby=host4 --netlog` auf dem ersten Rechner und `--script res://tools/match_chat_smoke.gd -- --lobby=join:127.0.0.1 --netlog` in drei weiteren Prozessen auf demselben Rechner. Er prüft Öffnen, Verwerfen, Senden, Empfang und erneutes Öffnen des Verlaufs über die Tastatureingabe.

Ein Rückzugsversuch für leere Lkw nach dem ersten Treffer bestand den isolierten Konvoitest auf beiden Startseiten. Im vollständigen Goldbucht-Gefecht gegen Rot (Seed 41, getauschte Starts) stiegen die Lkw-Verluste vor 8:00 von acht auf neun. Rot gewann bereits bei 10:29 statt 11:44. Die Rückzugsregel wurde verworfen. Vier Lkw fielen in 17 Sekunden gegen Volksgrenadiere, vier weitere in acht Sekunden gegen Panzerfaust-Trupps.

In einem zweiten Versuch konnten nahe Kampftruppen auch gesichtete Angreifer auf frisch getroffene Lkw abfangen. Auf beiden Startseiten griff der Buggy in der Einzelprobe nach 1,1 Sekunden ein und der Lkw überlebte. Gegen Rot in der vollständigen Rückprobe fielen bis 8:00 sieben statt acht Lkw, Rot gewann aber bereits bei 8:26 statt 11:44. Die Regel wurde verworfen.
