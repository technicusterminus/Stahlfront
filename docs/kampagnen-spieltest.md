# Spieltest der drei Feldzüge

## Aurelia bei Nacht

In allen drei Feldzügen erleben wir dieselbe Stadt aus einem anderen Blickwinkel. In Kapitel 6 fällt das Licht am Brückenkopf oder am Tunnel aus. Der Ausfall erreicht die Viertel je nach Entfernung zeitversetzt. Wenn die Gruppe an der Kuppel eintrifft, leuchten die ersten Fenster wieder. Die Finale beginnen mit dieser schwachen Notbeleuchtung.

| Westbund | Rote Allianz | Schattenfront |
|---|---|---|
| ![Drei Flugzeuge über der Kuppel](review/stadt_c6_bombers.png) | ![Dampf an der Kreuzung](review/stadt_r6_glass.png) | ![Wegweiser im Bodennebel](review/stadt_s6_rise.png) |
| Nach dem Luftkampf fliegt die Staffel in Formation über die Stadt. | An Wolkows Kreuzung öffnen sich die Entlüftungen nacheinander. | Als Asha auftaucht, wandert der Nebel durch die Lichtreihe. |
| ![Elins Lichtschild kurz vor dem vollständigen Aufbau](review/stadt_c7_hold.png) | ![Entlüftung an der Ostmetro](review/stadt_r7_final_east.png) | ![Die Runde lässt Laternen steigen](review/stadt_s7_asha.png) |
| Beim Trennen des Netzes bleibt Brandts Notstrom im Ostviertel erhalten, falls der Schalter aktiv ist. Elins Kontakt lässt den Schild wachsen. | Von der Ostmetro geht es zu den Pumpen und zum Westschacht. Erst mit dem Fortschritt des Bautrupps kehrt das Licht zurück. | Nach den Gesprächen öffnet sich der beleuchtete Weg. Wenn Asha die Runde erreicht, steigen 32 Laternen über der Kuppel auf. |

Die Bilder sind gezielt ausgelöste Szenen aus dem Vulkan-Bildtest. Die Zielliste zeigt dabei den Startzustand der Mission. Der Test setzt die Auslöser direkt und macht den Schauplatz für die Aufnahme sichtbar. Die vollständigen Feldtests spielen die Ziele separat mit regulären Befehlen und normaler Sicht.

### Prüfungen vom 13. Dezember 2026

Alle 21 automatisierten Feldtests mit Seed 41 endeten während der Entwicklung mit einem Sieg. In den sechs Aurelia-Kapiteln löste der reguläre Missionsfortschritt alle 22 Szenen aus. Die Tabelle zeigt die Spielzeit bis zum letzten Ziel in Minuten und Sekunden.

| Kapitel | Westbund | Rote Allianz | Schattenfront |
|---|---:|---:|---:|
| 1 | 10:00 | 8:00 | 5:19 |
| 2 | 6:36 | 4:53 | 4:59 |
| 3 | 8:41 | 7:43 | 5:31 |
| 4 | 4:33 | 6:52 | 5:28 |
| 5 | 6:06 | 6:17 | 6:14 |
| 6 | 5:33 | 8:07 | 6:12 |
| 7 | 21:11 | 22:36 | 21:53 |

Nach der Anpassung des Schildaufbaus gelang der Sieg im Westbund-Finale auch mit Seed 73 und `--route=hold`. Brandt schaltete bei 2:22 den Notstrom ein. Bei 20:12 brach das Hauptnetz zusammen. Elins Schild begann bei 21:37 zu wachsen und war bei 22:18 vollständig.

Godot 4.7.2 lief stumm im Hintergrund. Die Vulkan-Bildtests auf einem unsichtbaren Desktop prüften alle 22 Szenen. Im fensterlosen Betrieb meldete Godots Dummy-Renderer fehlende Materialien und beim Beenden noch belegte Ressourcen und Objekte. Eine manuelle Beurteilung des Kameratempos und der Tonmischung steht aus.

* Der Feldtest nutzt `tools/campaign_core_test.gd` für C1 bis C7 und R1 bis R3 und `tools/campaign_field_test.gd` für die übrigen Kapitel. Die gemeinsamen Parameter sind `--headless --disable-render-loop --audio-driver Dummy --fixed-fps 30` und nach `--` die Parameter `--mission=<id> --missionauto --missionexit --speed=4 --seed=41 --route=mobile`. Die Funkrufe in Kapitel 3 bis 5 erhalten Antwort 1. Die Zeiten messen den Abschluss des letzten Ziels, ohne abschließende Dialoge.
* `tools/aurelia_smoke.gd` prüft mit `--mission=<id> --missionauto --bild` die Kamerafahrten, den manuellen Abbruch, die Rückkehr zum vorherigen Ausschnitt, die Stromversorgung und die Rekonstruktion der Szene. Bei Elin unterbricht der Test den Kontakt kurz vor dem Ziel. Der Schild muss sofort zusammenfallen. Zuletzt wechselt die Uhr auf Mittag und dann auf 23 Uhr. Auch bei gleichbleibender Netzleistung müssen die Straßenlampen ausgehen und wieder aufleuchten.
* `tools/campaign_environment_smoke.gd` prüft mit `--mission=c3 --missionauto` das Passdorf. Die erste Fassung ließ Bewohner an der gesperrten Feuerstelle starten. Jetzt beginnen sie auf begehbarem Boden. Der Test prüft die Flucht, die Rückkehr nach der Ruhepause sowie die Reaktion einer Herde und zweier unterschiedlich weit entfernter Vogelschwärme.
* `tools/save_match_smoke.gd -- --fall=s7` speichert während des Gesprächs am Brunnen. Nach einem zweiten Start mit `--laden` muss der Nebel die gespeicherte Spielzeit übernehmen. Nach elf weiteren Spielsekunden endet das Gespräch und die nächste Lichtreihe geht an.

## Funkentscheidungen in Kapitel 3 bis 5

Ein erreichter Ort oder ein abgeschlossener Auftrag löst den Funkruf aus. Die Kamera bleibt beim Spieler. Wer auf das Fadenkreuz klickt, springt zum Schauplatz. Während der 30 Sekunden Antwortzeit laufen die bisherigen Aufträge weiter. Bei Ablauf gilt die erste Option. Das Pausenmenü hält die Frist an. Die Entscheidung steht anschließend unter „Erledigte Ziele“.

| Westbund · Abwurf am Lazarett | Rote Allianz · Hochwasser | Schattenfront · Offenes Gleis |
|---|---|---|
| ![Abwurf und Funkruf von Dr. Brandt](review/funk_c5.png) | ![Werkstatt am Ufer im Regen](review/funk_r4.png) | ![Lena meldet sich am zweiten Beweiskasten](review/funk_s5.png) |

Die Aufnahmen stammen aus separaten Bildtests mit gezielt ausgelöstem Funkruf. In den vollständigen Durchläufen musste der Testspieler den Auslöser regulär erreichen.

| Kapitel | Auslöser | Antwort 1 | Antwort 2 |
|---|---|---|---|
| C3 · Der Pass | Vier Lkw erreichen den Pass | Reparatur und 25 % mehr Lebenspunkte | Winterketten erhöhen das Tempo um 35 % |
| C4 · Die Brücke über Lysa | Nordufer besetzt | Vier zusätzliche Helfer | Beide Peilpunkte 16 statt 32 Sekunden halten |
| C5 · Zeugen | Falke und Pip am Lazarett | Vier Behandlungen im markierten Bereich | 1.500 Credits für den Ausbau |
| R3 · Der Pass | Tunnel geräumt | Familien und Mischa erhalten 40 % mehr Lebenspunkte | Um 45 % schnellere Evakuierung der Geretteten |
| R4 · Der lange Marsch | Behelfsbrücke fertig | Vier Reparaturschichten am Ufer | Wagen fahren 50 % schneller |
| R5 · Die Frequenz | Nastja am zweiten Mast | Die drei Funkwagen fahren 40 % langsamer | Drei Helfer auf der Fluchtstrecke |
| S3 · Der Pass | Asha findet die zweite Spur | Wache zur ersten Spur locken | Zwei Buggys am Tunnel |
| S4 · Die Werkstatt | Ersatzteilwagen am Treffpunkt | Reparatur und 30 % mehr Lebenspunkte für die Wagen | Generator in 12 statt 22 Sekunden reparieren |
| S5 · Die Wahrheit unter den Füßen | Gruppe am zweiten Kasten | Verfolger zum zweiten Kasten umlenken | Letzte Kopie in 10 statt 20 Sekunden |

### Testaufbau vom 13. Dezember 2026

Alle 18 automatisierten Partien endeten mit einem Sieg. Die beiden Varianten von „Die Frequenz“ erreichten das Abfangziel bei 3:22 und 3:21. Am Lazarett und am Viadukt löste Antwort 1 jeweils alle vier Versorgungsdurchgänge aus. Beide Regeltests und alle drei Speicherproben bestanden. Die Abläufe wurden automatisiert gespielt. Wie sich die 30 Sekunden Entscheidungszeit im Gefecht anfühlen, bleibt im manuellen Spiel zu beurteilen.

Die neuen Funkrufe erscheinen als Text mit Porträt ohne neue Sprachaufnahme. In den Feldtests gab es keine Skriptfehler. Beim fensterlosen Betrieb meldete Godot vereinzelt fehlende Materialien sowie beim Beenden noch belegte Ressourcen und Objekte.

Die Feldtests nutzen Godot 4.7.2 mit `--headless --audio-driver Dummy --disable-render-loop --fixed-fps 30`. C3 bis C5 und R3 laufen mit `tools/campaign_core_test.gd`, R4, R5 und S3 bis S5 mit `tools/campaign_field_test.gd`. Nach `--` folgen `--mission=<id> --missionauto --missionexit --speed=4` und einer der beiden Parametersätze.

* **Antwort 1** mit `--seed=41 --route=mobile --turn=1`
* **Antwort 2** mit `--seed=73 --route=hold --turn=2 --mast-first`

Die Zeitangabe bezeichnet das letzte erfüllte Ziel in Spielminuten und Sekunden. Die Routenwahl greift nur in Kapiteln mit entsprechendem Auftrag. In C3 fährt der zweite Testspieler zuerst zum Mast. Da auch Seed und Route wechseln, lassen sich Zeitunterschiede nicht allein der Funkentscheidung zuschreiben.

| Kapitel | Antwort 1 · Seed 41 | Antwort 2 · Seed 73 |
|---|---:|---:|
| C3 | 8:41 | 4:28 |
| C4 | 4:33 | 4:26 |
| C5 | 6:06 | 7:02 |
| R3 | 7:43 | 8:15 |
| R4 | 6:52 | 6:14 |
| R5 | 6:17 | 6:17 |
| S3 | 5:31 | 7:06 |
| S4 | 5:28 | 5:28 |
| S5 | 6:14 | 6:35 |

Die Feldtests lösen die Antwort über das jeweilige Schaltflächensignal aus. Ein anschließender Klick auf die andere Option darf die Entscheidung nicht ändern. Die Tests prüfen unter anderem die Werte der Wagen, die Zahl der eintreffenden Helfer, die geänderten Zielzeiten und den neuen Treffpunkt der Verfolger.

Bei S4 erfasst der Test den Werkstattangriff unmittelbar beim Eintreffen. Die frühere Abfrage im Abstand von zwei Spielsekunden konnte übersehen, dass Jago beim Beginn des Angriffs noch am Generator stand. Ein zusätzlicher Lauf mit `--interrupt-repair` schickt Jago aus der Werkstatt. Die Reparatur beginnt bei seiner Rückkehr von vorn.

Die Bildprobe `tools/campaign_incident_smoke.gd` nutzt `--mission=<id> --missionauto --bild` mit stummer Audioausgabe auf einem unsichtbaren Desktop. Sie prüft die Lage des Fensters, die Sperre während der Pause und den Fristablauf. Bei C5 und R4 wird eine beschädigte Einheit im Kreis platziert. Zwei Prüfungen zum selben Zeitpunkt dürfen ihre Lebenspunkte nur einmal von 50 auf 85 Prozent erhöhen.

Die Speicherproben mit `tools/save_match_smoke.gd` starten Godot jeweils zweimal. Beim zweiten Start kommt `--laden` hinzu.

* `--fall=r4` speichert vier Sekunden nach Eingang des Funkrufs. Nach dem Laden lässt sich die offene Anfrage beantworten. Auch ein Doppelklick erhöht das Tempo der Wagen nur einmal.
* `--fall=c4 --funk` speichert direkt nach Antwort 2. Die Peilung muss nach dem Laden weiterhin 16 Sekunden dauern.
* `--fall=c4 --altstand` bildet eine frühere Partie ohne das neue Kennzeichen nach. Beim Laden darf kein zusätzlicher Funkruf entstehen.

## Drei Wege durch die Ostmetro

Im bisherigen Finale verteidigten alle drei Parteien den Bahnsteig gegen vier Wellen. Bei einem neuen Start von Kapitel sieben hat jetzt jede Partei eine andere Aufgabe. Ein kurzer Schnitt in der Eröffnungssequenz zeigt den späteren Einsatzort. Die Kamera kehrt danach zu den Figuren zurück.

| Westbund · Das Licht | Rote Allianz · Der Schlaf | Schattenfront · Das Feuer |
|---|---|---|
| ![Sanitätsposten bei der Schule](review/metro_c7.png) | ![Nordpumpe am Metrozugang](review/metro_r7.png) | ![Treffpunkt am Brunnen](review/metro_s7.png) |
| Familien an zwei von drei Orten aufnehmen und alle verbliebenen Wagen sammeln | Zwei Pumpen und den Bahnsteig gleichzeitig besetzen | In kleinen Gruppen am Tor und am Brunnen verhandeln |

### Ergebnisse vom 13. Dezember 2026

Alle sechs automatisierten Durchläufe endeten mit einem Sieg innerhalb der angestrebten 15 bis 25 Spielminuten.

| Kapitel | Mobil · Seed 41 | Defensiv · Seed 73 |
|---|---:|---:|
| C7 · Das Licht | 20:18 | 22:18 |
| R7 · Der Schlaf | 22:36 | 22:15 |
| S7 · Das Feuer | 21:53 | 23:04 |

Beim Westbund fuhr der Testspieler auf dem direkten Weg Schule und Innenhof an. Auf dem Weg über Brandt erreichte er Innenhof und Bäckerei. Die beiden Gruppen der Allianz hatten die Pumpen bei 16:26 und 16:18 versorgt. Karga kam in beiden Durchläufen der Schattenfront bis ans Feuer.

In den abschließenden Prüfungen gab es keine Skriptfehler. Godot 4.7.2 meldete im fensterlosen Betrieb vereinzelt fehlende Materialien und beim Beenden noch belegte Ressourcen. Die Bildtests liefen mit dem Vulkan-Renderer und stummer Audioausgabe auf einem separaten Desktop.

### Was geprüft wurde

* Die Besprechungen aller 21 Kapitel zeigten den persönlichen Text, das Porträt, die Geländekarte und die Startaufstellung. Der Testspieler öffnete die weiteren Ziele, startete die Mission und prüfte die erste Auswahl. Alle drei Finale wurden zusätzlich bei 560 × 480 geprüft.
* Der Bildtest startet das jeweilige Finale im Hintergrund, folgt der Eröffnungssequenz bis zum neuen Kameraschnitt und prüft die Rückkehr zur Spielansicht. Für die anschließende Sichtprüfung der Zielkreise setzt er die vorangegangenen Aufgaben auf erledigt. Die Bilder oben stammen aus den Eröffnungssequenzen. Die neuen Funktexte an der Metro erscheinen als Text mit Porträt. Es wurden keine neuen Sprachaufnahmen erstellt.
* Die Regeltests prüfen alle drei Paare von Sammelstellen, zurückgebliebene und verlorene Wagen, die Aufteilung an den Pumpen sowie den Abbruch und Neustart eines Gesprächs. Sie vergleichen die Aufträge nach dem Laden für beide Routen und prüfen, dass ein älterer Spielstand mit Routenwahl die vier Metro-Wellen behält.
* Im getrennten Speichertest der Schattenfront war das Tor erledigt. Am Brunnen wurden sieben Sekunden Gespräch vorgegeben und anschließend über das Pausemenü gespeichert. Nach dem Neustart war nur der Brunnen aktiv. Elf weitere Spielsekunden später war das Gespräch abgeschlossen.
* Für jedes Finale wurde der entsprechende Chronikeintrag auf dem Siegbildschirm separat aufgerufen und geprüft. Der Westbund nennt die tatsächlichen Sammelstellen. Sie zählen nicht als Bonusziele.
* Die vollständigen Feldtests nutzen reguläre Spielbefehle, Baukosten und Schaden. Sie starten die Kapitel einzeln, ohne übernommene Veteranen und ohne Film. Gemessen wird die Spielzeit bis zum letzten Pflichtziel. Die Ergebnisse zeigen jeweils eine Kombination aus Weg und Seed. Sie sind keine manuelle Schwierigkeitsbewertung.

### Korrekturen aus den Proben

Im ersten Bild des Westbunds verdeckte ein Felsen die Station. Ein zweiter Sammelpunkt lag im Wasser. Die neuen Positionen wurden auf ebenem, begehbarem Boden gesucht. An der Metro müssen auch die zuletzt eintreffenden Wagen zurück sein. Zwei leere Wagen können den Auftrag nicht abschließen, solange ein dritter Wagen unterwegs ist.

Die ersten Allianz-Partien brauchten 25:45 und 25:23 Minuten. Die Soldaten verließen beim Verfolgen ihre Pumpen und verloren den aufgebauten Druck. Mit festen Besatzungen allein dauerte der defensive Weg noch 27:43. Jetzt bleiben bereits geleistete Pumpzeiten erhalten. Die beiden Angriffe setzen früher ein und der zweite fällt kleiner aus. Der Testspieler verteilt die Besatzungen nach ihrer Position. Im Regeltest genügten 20 Sekunden Arbeit vor und 25 Sekunden nach einer Unterbrechung.

Der erste Warteplatz für Karga lag am umkämpften Zugang, ein weiterer neben der ersten Patrouille. Sie beginnt jetzt am westlichen Metrozugang und muss von dort ans Feuer begleitet werden.

### Nachspielen

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/mission_briefing_smoke.gd -- --mission=s7 --schmal
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_metro_smoke.gd -- --mission=r7
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=s7 --speed=4
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=s7 --speed=4 --laden
```

Für die vollständigen Durchläufe gelten die Befehle im folgenden Abschnitt. Die dortigen Messwerte dokumentieren die frühere Version mit vier Wellen.

## Entscheidungen bis Aurelia und Rückkehr der Veteranen

Der Westbund entscheidet nach der Südbrücke, die Allianz nach „Das Signal“ und die Schattenfront nach „Das Pochen“. Die Wirkung reicht jeweils bis zum siebten Kapitel. An den folgenden Treffpunkten kommen auf der mobilen Route zwei Fahrzeuge. Auf der defensiven Route kommen vier Wachleute und die Eskorte sowie übernommene Veteranen erhalten ihre volle Gesundheit zurück.

Alle 20 automatisierten Partien der letzten Abstimmung endeten mit einem Sieg. Die Klammern geben an, wie viele Veteranen das Spiel für das nächste Kapitel ausgewählt hat.

| Kapitel | Treffpunkt | Mobil · Seed 41 | Defensiv · Seed 73 |
|---|---|---:|---:|
| C6 · Die Nacht von Aurelia | Brückenkopf | 5:33 (6) | 5:28 (6) |
| R4 · Der lange Marsch | Viadukt | 6:47 (6) | 6:38 (6) |
| R5 · Die Frequenz | Zweiter Mast | 6:15 (6) | 6:19 (6) |
| R6 · Die Nacht von Aurelia | Hauptbrücke | 8:07 (4) | 8:10 (6) |
| S4 · Die Werkstatt | Dorns Generator | 5:19 (5) | 5:24 (5) |
| S5 · Die Wahrheit unter den Füßen | Zweiter Beweiskasten | 6:14 (5) | 6:44 (4) |
| S6 · Die Nacht von Aurelia | Westtunnel | 6:12 (5) | 6:12 (6) |

### Finale mit Basisaufbau und Kolonne

| Kapitel | Früher · Seed 41 | Mobil · Seed 41 | Defensiv · Seed 73 |
|---|---:|---:|---:|
| C7 · Westbund | 5:21 | 21:44 | 23:31 |
| R7 · Rote Allianz | 6:36 | 22:09 | 23:36 |
| S7 · Schattenfront | 6:20 | 21:53 | 23:18 |

Alle sechs Finale liegen im Zielbereich von 15 bis 25 Spielminuten. In C7 wählte der Testspieler mit Seed 41 den direkten Weg und mit Seed 73 den Weg über Brandt. Da auch der Seed wechselt, lässt sich aus der Differenz kein reiner Zeiteffekt der Entscheidung ableiten.

### Testverfahren

Die Feldtests in Godot 4.7.2 laufen mit normalen Spielbefehlen, Kosten und Schäden. Sie überspringen den Film, setzen die Route direkt und starten ohne Veteranen aus einem persönlichen Profil. Die Auswahl der Überlebenden wird beim Sieg protokolliert. Die Uhr läuft ab Spielbeginn bis zum letzten Pflichtziel. Ein langsamerer oder schnellerer menschlicher Durchlauf ist möglich.

Die Tests liefen ohne Fenster und Ton. Die Protokolle der 20 Siege enthalten keine Skriptfehler. Godot meldete im fensterlosen Betrieb fehlende Materialien und beim Beenden noch belegte Ressourcen. Bild, Ton und das Spielgefühl mit einer eingespielten Veteranentruppe bleiben für einen manuellen Durchgang offen.

Die Regeltests prüfen die beiden Entscheidungen in jedem betroffenen Kapitel, die Reihenfolge der Ziele nach dem Laden und alle 18 Übergänge mit einer regulären Einheit als Testfall. Im gesonderten Profiltest wurde ein Rebell mit Rang Elite und 520 Erfahrungspunkten nach einem Programmneustart ausgewählt. Für die Auswahl der besten sechs wurden Einheiten gezielt befördert, der Rebell ging kontrolliert verloren. Ein simulierter Sieg in S3 übergab die sechs Überlebenden und die Entscheidung an S4. Der Speichertest in C5 lud nach einem Neustart genau einen Veteranen mit unverändertem Rang und Erfahrungsstand. Eine gespeicherte Partie behält ihren Auftrag auch nach einer anderen Wahl im Kampagnenmenü.

In den ersten Läufen gingen bei C7 und S7 an der Zufahrt je zwei Wagen verloren. Der Testspieler fängt die Angreifer nun vor der Kolonne ab. Die Wagen sind widerstandsfähiger und die Anzeige zeigt die Angriffsrichtung. Bei der Allianz dauerte die Fahrt von der Ostmetro zum Westschacht auf der mobilen Route 155 Spielsekunden. Die ersten beiden Durchläufe endeten bei 25:23 und 26:34. Deshalb fahren die Bautrupps der Allianz schneller und an der Ostmetro folgen die vier Wellen in kürzeren Abständen aufeinander.

Nach der Übernahme des Regeneffekts aus `9c84c5d` verwendet dieser einen eigenen Zufallsgenerator. Im Kontrolllauf von C6 mit Seed 41 blieben der Missionsseed 712921387, die Zeiten aller sechs Ziele, die sechs Veteranen und der Sieg bei 5:33 erhalten.

### Nachspielen

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_core_test.gd -- --mission=c7 --missionauto --missionexit --seed=41 --speed=4 --route=mobile --direct
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=r7 --missionauto --missionexit --seed=73 --speed=4 --route=hold
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=s7 --missionauto --missionexit --seed=41 --speed=4 --route=mobile
godot --headless --audio-driver Dummy --script res://tools/campaign_order_rules.gd
godot --headless --audio-driver Dummy --script res://tools/campaign_core_rules.gd
```

Die Aufrufe für den separaten Profiltest und das Speichern und Laden stehen im folgenden Abschnitt. Die anschließenden Tabellen dokumentieren frühere Entwicklungsstände.

## Entscheidungen und Basisaufbau in drei Feldzügen

Nach C4, R2 und S2 wird jeweils eine Entscheidung für das folgende Kapitel gespeichert. Auf dem mobilen Weg produziert der Spieler mindestens zwei Fahrzeuge und räumt erst die Wache, dann den Posten. Auf dem Verteidigungsweg baut er zwei Stellungen und wehrt die Angreifer ab. Beide Wege benötigen Nachschub und Ausbildung, beim Westbund und der Roten Allianz auch Strom. Das Hauptquartier muss überleben.

In zwölf automatischen Partien mit Godot 4.7.2 erreichten alle Kombinationen aus Kapitel, Weg und Seed die Siegmeldung. Die Zeit endet beim letzten Pflichtziel. Die Spalte „Vorher“ bezieht sich auf Seed 41 vor dieser Erweiterung.

| Entscheidung → Einsatz | Vorher | Mobil 41 | Mobil 73 | Stellung 41 | Stellung 73 |
|---|---:|---:|---:|---:|---:|
| Südbrücke → C5 · Zeugen | 4:34 | 6:03 | 6:07 | 7:01 | 7:02 |
| Das Signal → R3 · Der Pass | 4:11 | 7:43 | 7:55 | 8:33 | 8:37 |
| Das Pochen → S3 · Der Pass | 4:37 | 5:30 | 5:56 | 7:20 | 7:41 |

Im Westbund beginnt der Bau vor dem Aufbruch der Eskorte. Im ersten Versuch traf der neue Posten Pip schon bei 0:11. Jetzt erscheint der Posten erst nach der Rettung und dem Angriff der Garde. In einer weiteren Partie ging das Hauptquartier verloren, während die ausgebildete Reserve keine Befehle erhielt. Die Anzeige weist jetzt auf den Angriff hin und der Testspieler setzt die Reserve zur Verteidigung ein. Bei der Allianz folgt der Bauauftrag auf die Rettung im Passdorf, bei der Schattenfront auf das Lesen der zweiten Spur. Wer früher baut, bekommt fertige Gebäude und die bisherige Produktion angerechnet.

Die Feldtests nutzten normale Befehle und Baukosten. Sie prüften die beiden Gebäude am gegnerischen Posten, die Produktion und den Start der Wellen. Die Wege wurden für die Partien direkt gewählt. Separate Tests prüften die Schaltflächen und das Speichern aller drei Entscheidungen, einen Altstand bis zur Einsatzbesprechung der Schattenfront sowie das Speichern und Laden von C5 nach der Produktion von zwei Fahrzeugen in getrennten Programmstarts. Eine spätere Wahl verändert nur neu gestartete Einsätze. Die Tests liefen ohne Fenster und Ton. Die optische Darstellung und die Schwierigkeit beim ersten manuellen Durchspielen sind offen. Der Dummy-Renderer meldete fehlende Materialien, beim Beenden blieben teils Ressourcen geladen.

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_core_test.gd -- --mission=c5 --missionauto --missionexit --seed=41 --speed=4 --route=mobile
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_core_test.gd -- --mission=r3 --missionauto --missionexit --seed=73 --speed=4 --route=hold
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=s3 --missionauto --missionexit --seed=73 --speed=4 --route=mobile
godot --headless --audio-driver Dummy --script res://tools/campaign_order_rules.gd
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=c5 --speed=4
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/save_match_smoke.gd -- --fall=c5 --speed=4 --laden
```

Für den Altstandtest verwendet `tools/campaign_progress_smoke.gd` ein isoliertes Profil. Unter Windows müssen `APPDATA` und `STAHLFRONT_TEST_APPDATA` nur für die Testprozesse auf dasselbe leere Testverzeichnis zeigen. Den ersten Start mit `-- --write-bonus`, den zweiten mit `-- --orders` ausführen.

## Fünf kurze Kapitel mit neuen Aufträgen

Im letzten Durchlauf auf Stand `24d0d89` endeten fünf Kapitel mit Seed 41 vor Minute vier. Gemessen ist die Spielzeit vom Missionsbeginn bis zum letzten Pflichtziel, ohne Filme und abschließende Funksprüche. Zusammen stieg sie mit Seed 41 von 12:20 auf 30:34. Alle zehn unten aufgeführten neuen Partien erreichten die Siegmeldung.

| Kapitel | Vorher 41 | Neu 41 | Neu 73 | Neue Entscheidung |
|---|---:|---:|---:|---|
| C2 · Der Falke fliegt | 1:05 | 6:37 | 6:28 | Direkt heimfliegen oder die Kaverne fotografieren und zwei Begleitfahrzeuge für den Funkwagen erhalten. Am Empfänger muss die Gruppe den Kopiervorgang decken und das Band zurückbringen. |
| C3 · Der Pass | 1:32 | 8:26 | 4:58 | Erst Medizin liefern und die Dorfwache mitnehmen oder zuerst die Kennung der Drohne sichern. Nur die am Mast beladenen Lkw zählen bei der Rückkehr. |
| C4 · Die Brücke über Lysa | 2:43 | 5:11 | 4:39 | Zwei Gruppen halten die Peilpunkte gleichzeitig. Wer Lena ziehen lässt, bekommt Hilfe am Westufer. Nach dem Suchtrupp folgt die Suche nach dem Sender im Süddorf. |
| C7 · Das Licht | 3:39 | 5:21 | 6:14 | Elin sichert die Namenslisten und übergibt sie den Sanitätern. Brandt kann vor der Netztrennung den Notstrom einschalten und Hilfe aus der Metro holen. |
| S2 · Das Pochen | 3:21 | 4:59 | 4:55 | Für den dritten Familienwagen kommen zwei Buggys. Nach der zweiten Messung kann die Eskorte den Störsender ausschalten, während Karga zurückbleibt. Nach der dritten geht es heim zur Runde. |

In C2 und C7 verzichtete Seed 41 mit `--direct` auf die freiwillige Unterstützung, Seed 73 holte sie. Im ersten Versuch ohne Hilfe fiel Elin nach der letzten Welle. Bei der Übergabe versorgen die Sanitäter sie jetzt einmalig und stellen eine Eskorte. An der Brücke löste die erste Position des Senders das letzte Ziel bereits beim Sieg über den Suchtrupp aus. Im Süddorf lagen nun 49 und 48 Sekunden dazwischen.

In C3 fuhr die Kolonne zuerst zum Dorf (41) beziehungsweise zum Mast (73, `--mast-first`). Beim ersten Aufteilen mit Seed 101 blieben nach Verlusten zu wenige Lkw auf der Dorfroute. Der Testspieler räumt jetzt nach dem Auslesen die Sperre und kann die Gruppen wieder zusammenführen. Mit `--split` waren bei der Abfahrt aus dem Dorf noch fünf Lkw unterwegs, davon zwei mit Aufzeichnungen. Sieg bei 4:12. Die Routen wurden mit unterschiedlichen Seeds gespielt, daher sind die Zeiten kein direkter Vergleich der Strategien. In S2 gelang mit Seed 73 auch die Rückkehr nach dem gezielt ausgelösten Verlust eines Wagens bei 5:41 (`--lost-wagons=1`).

Die automatischen Feldtests liefen ohne Fenster und Ton mit Godot 4.7.2. Die vier Westbund-Kapitel verwenden auch für `--missionplay` reguläre Befehle. Kameraführung, Sprachausgabe und Schwierigkeit für Erstspieler bleiben ungeprüft. Der Dummy-Renderer meldete in S2 fehlende Materialien. Bei einzelnen Läufen blieben beim Beenden Objekte geladen.

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_core_test.gd -- --mission=c3 --missionauto --missionexit --seed=101 --speed=4 --split
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=s2 --missionauto --missionexit --seed=73 --speed=4 --lost-wagons=1
godot --headless --audio-driver Dummy --script res://tools/campaign_core_rules.gd
```

Die folgenden Abschnitte dokumentieren die früheren Durchläufe.

## Westbund und die ersten drei Kapitel der Roten Allianz

Der erste Durchlauf auf Basis von `ffc445e` mit Seed 41 endete an der Südbrücke mit dem Verlust der Bodentruppen, in Aurelia mit Miras Tod und am dritten Messpunkt mit Nastjas Tod. Am Pass der Roten Allianz galt die Rettung bei 2:41 schon im Augenblick der Tunnelräumung als abgeschlossen. In einem weiteren Test des Lazaretts mit Seed 73 meldete das Spiel trotz Falkes Tod einen Sieg.

Die Zeiten geben das letzte Pflichtziel der erfolgreichen Partien nach der Abstimmung an. Alle zehn Kapitel erreichten die Siegmeldung mit Seed 41, acht davon zusätzlich mit Seed 73. Ein Strich kennzeichnet eine nicht wiederholte Kombination. Die Testbefehle wurden bei der Fehlersuche ebenfalls weiterentwickelt. So nutzte die Gruppe an der Südbrücke im zweiten Versuch auch die Luftstaffel. Aus den Zeiten allein lässt sich daher keine Änderung der Gewinnwahrscheinlichkeit ableiten.

| Kapitel | Seed 41 | Seed 73 | Was sich beim Spielen ändert |
|---|---:|---:|---|
| C1 · Port Meridian | 10:00 | – | Der letzte Angriff beginnt auf der Zufahrt zur Basis. Bei 9:19 war die am weitesten entfernte gegnerische Kampfeinheit 109 Spieleinheiten von der Basis entfernt. Vorher waren es 478. |
| C2 · Der Falke fliegt | 1:05 | 1:07 | Auf dem Heimflug kann die Staffel die Kaverne fotografieren. Mit Seed 73 gelang die Aufnahme bei 0:44. |
| C3 · Der Pass | 1:32 | 1:30 | Die markierte Drohne erscheint bei Annäherung an den Pass aus allen Richtungen. Im ersten Test kam das Sperrfeuer vor der Drohne. |
| C4 · Die Brücke über Lysa | 2:43 | 2:49 | Nur Bodentruppen besetzen das Ufer. Nach dem Brückengefecht trifft Verstärkung ein. Die 17 Angreifer kommen 18 und 46 Sekunden nach dem Übergang. Lena entkam in beiden Partien. |
| C5 · Zeugen | 4:34 | 4:43 | Falke und Pip müssen gemeinsam das Lazarett erreichen. Sie gehen in Deckung und müssen beide die Verteidigung überleben. |
| C6 · Die Nacht von Aurelia | 5:34 | 5:35 | Mira entwaffnet Aldane nach drei Sekunden am Ziel. Die Garde greift erst 14 Sekunden danach an. Die Verstärkung gibt Mira und Brandt Deckung. |
| C7 · Das Licht | 3:39 | 3:39 | Drei Warnungen nennen die Angriffsrichtungen. Für den Lichtschild muss Elin 40 Sekunden an der Kuppel bleiben. |
| R1 · Die Halle in Kessel-Ost | 8:00 | – | Die letzte Welle erreicht die Basis vor Ablauf der Uhr. Bei 7:47 waren noch zwei Gegner im Umkreis von 73 Spieleinheiten übrig. |
| R2 · Das Signal | 4:53 | 4:49 | Nastja muss für jede Messung am Mast bleiben. Die Bahnwache verstärkt ihre Eskorte. Erst nach dem Abfangen der markierten Verfolger beginnt der Heimweg. |
| R3 · Der Pass | 4:11 | 4:16 | Funke muss während der Räumung am Tunnel bleiben. Die Eskorte sichert erst den Tunnelausgang und räumt dann die Straßensperre. Funke, Mischa und mindestens neun Gerettete müssen das Passdorf erreichen. |

Die Missionsanzeige kann zusammengehörige Figuren auf Knopfdruck auswählen. Der Feldtest prüft die Auswahl und gibt reguläre Befehle für Marsch, Gefecht, Bau und Ausbildung. Die Figuren behalten ihre normalen Missionswerte. In R3 umfasst die Auswahl nach der Räumung alle 14 Personen. Mit Seed 41 lagen zwischen der Räumung und der Ankunft im Passdorf 105 Spielsekunden. Das Verfahren überspringt die Filme, spielt ohne Ton und lässt den Kampagnenfortschritt unangetastet. Es prüft weder die Kameraführung noch die Schwierigkeit für Menschen beim ersten Spielen.

Im Kontrolllauf von S2 funktionierten die gemeinsame Auswahl und die Rückführung der drei Familienwagen mit dem bestehenden Feldtest. Das letzte Pflichtziel war bei 3:21 erreicht. In einigen Läufen meldete der Godot-Dummy-Renderer fehlende Materialien. Beim Beenden blieben teils Ressourcen geladen. Die Meldungen sind offen.

Beispiel für Godot 4.7.2 mit dem im Test verwendeten Zeittakt

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/campaign_core_test.gd -- --mission=r3 --missionauto --missionexit --seed=41 --speed=4
godot --headless --audio-driver Dummy --script res://tools/campaign_core_rules.gd
```

Für den direkten Heimflug in C2 gilt zusätzlich `--direct`. Der zweite Aufruf prüft einzelne Sieg- und Niederlagebedingungen mit Testfiguren. Dazu gehören der Überflug der Brücke, die Pause zwischen den Wellen, die Ankunft nur eines Zeugen sowie die Mindestzahlen der Lkw und Geretteten.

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
