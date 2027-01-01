# Große Gefechte mit 200 und 400 Einheiten

## Sichtfelder und KI-Sichtkontakte

Die Simulation berechnet für jede Zeile eines Sichtkreises den linken und rechten Rand. Damit entfallen die Prüfungen der vier Ecken des umschließenden Quadrats. Die KI liest Position und Sichtweite jedes Beobachters einmal pro Abfrage ein. Für mögliche Kontakte nach der rechteckigen Vorauswahl gelten die bisherige Entfernung und Tarnprüfung.

Godot 4.7.2, 400 Einheiten, Standardkarte, Seed 41. Median aus sechs Messungen pro Variante im selben Prozess, jeweils in Millisekunden.

| Teilaufgabe | Referenz | Neu |
| --- | ---: | ---: |
| Sicht und Erkundung für alle 400 Einheiten markieren | 36,19 | 11,92 |
| KI-Sichtkontakte der Schattenfront bestimmen | 2,81 | 2,34 |

Der Test vergleicht beide Karten byteweise, zusätzlich für sieben Radien an drei Positionen, sowie die vollständige Reihenfolge der erkannten Einheiten. Die Referenz für die Kreise verwendet die bisherige quadratische Schleife mit lokalen Array-Verweisen. Das Markieren umfasst weder die Texturübertragung noch die Darstellung. In einer Partie zählen nur verbündete Sichtfelder. Aus diesen Teilzeiten lässt sich keine Bildrate ableiten.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41 --only400
```

### Wegfindung und Formation

Die Wegglättung übernimmt zusammenhängende A*-Schritte derselben Richtung direkt. Alle drei Raster lassen diagonale Schritte nur bei zwei freien Seitenzellen zu. Ab der ersten Richtungsänderung prüft die Glättung wieder die Sichtlinie. Bei einer blockierten Ecke müssen Infanterie und schwere Fahrzeuge einen Umweg nehmen. Die Tests prüfen außerdem unerreichbare Ziele und temporäre Ausweichkosten.

In beiden Läufen erreichten acht von acht Einheiten ihre Aufstellung auf freien Zellen. Der Bewegungsvergleich meldete 13.048 Schritte an der Engstelle und 13.483 auf der Südbrücke ohne Abweichung. Beim zusätzlichen Lauf mit 400 Einheiten und `--mixed --verify-motion` waren es 32.122 Schritte ohne Abweichung. Die 400er-Infanterieprobe vor und nach dem Umbau hatte dieselbe Prüfsumme 441962923 und jeweils 2.376 Zieltreffer. Die Marschzeit schwankte zwischen 20,47 und 23,11 ms je Schritt bei unterschiedlicher Hintergrundlast.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --autostart --map=41 --noevents --verify-motion
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --mission=c4 --missionauto --verify-motion
```

## Nachbarsuche für den Gruppenbonus

Für den Gruppenbonus der Roten Allianz reicht die vierte passende Nachbareinheit. Die Suche überspringt Rasterzellen ohne eigene Einheiten und endet beim vierten Treffer. Die Bewegungsberechnung liest die Objektkennungen nur, wenn sie für die Marschpriorität oder für die Trennung beinahe deckungsgleicher Einheiten benötigt werden.

Der Marschtest prüft die neue Abfrage gegen die bisherige vollständige Umgebungssuche. Die Varianten wechseln sich achtmal ab. Nach zwei Aufwärmdurchläufen ergeben sich folgende Mediane für einen Durchgang mit Seed 41.

| Einheiten | Abfragen | Vollständige Suche | Früher Abbruch |
| --- | ---: | ---: | ---: |
| 200 | 100 | 12,077 ms | 2,012 ms |
| 400 | 200 | 25,656 ms | 6,731 ms |

Das ist ein isolierter Vergleich. Im separaten 400er-Gefecht mit Profilierung dauerte die Simulation von 150 Schritten vorher 5,704 s und danach 6,297 s. Beide Läufe endeten mit Prüfsumme 1933317251. Bei gleichzeitig laufenden KI-Partien und schwankender Last lässt sich daraus kein Geschwindigkeitsgewinn für das gesamte Spiel belegen.

## Simulation, Aufstellung und Basisalarm

Der Infanteriepfad verwendet den beim Modellaufbau ermittelten AnimationPlayer. Der Bewegungstest prüft nach der Zeitmessung bei allen drei Parteien die Laufgeschwindigkeit, das Ducken sowie den Wechsel von Walk zu Shoot und Idle. Die Simulation prüft mögliche Kontakte über quadrierte Entfernungen mit Rundungsreserve, bevor sie Daten zur Einzelbewegung an C++ übergibt.

Im Profil mit 400 Starteinheiten, Seed 41, 150 Schritten und einem logischen Prozessor brauchte der Ausgangsstand bei zwei Läufen 7,10 und 3,20 s, die letzte Fassung 2,95 s. Davon entfielen 658 und 313 ms beziehungsweise 238 ms auf die Animation. Wegen der stark schwankenden Rechnerlast lässt sich aus diesen Einzelmessungen kein zuverlässiger prozentualer Gewinn ableiten. Alle drei Läufe endeten mit Prüfsumme 1933317251. Ein weiterer Lauf ohne Profilierung während eines zusätzlichen KI-Gefechts benötigte 5,70 s und endete mit derselben Prüfsumme. Das Headless-Profil misst keine gerenderten Bilder.

Weitere Prüfungen lassen sich mit folgenden Befehlen wiederholen.

```text
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41 --verify-motion --require-group --require-contacts
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --seed=41 --autostart --map=41 --noevents --group-orders --verify-motion
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --seed=41 --mission=c4 --missionauto --group-orders --verify-motion
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/base_defense_smoke.gd -- --seed=41
```

Der Engstellentest prüft die seitliche Reihenfolge freier Formationen und das separate Ausweichraster schwerer Fahrzeuge. Auf der Südbrücke und im versetzten Durchgang folgt die gemischte Gruppe anschließend einer festen Aufstellung mit Wegpunkten.

Im freien Gefecht bleiben bei einem Alarm nahe der Basis bis zu drei verfügbare Einheiten mit kurzer Anfahrt für die Verteidigung reserviert. Im Test treten alle drei Parteien jeweils gegen beide Gegner an. Bei zehn verfügbaren Soldaten und mittlerem Schwierigkeitsgrad bleiben drei zur Abwehr und sieben starten die fällige Welle. Nach Ablauf des achtsekündigen Alarmfensters gibt die KI die Reserve frei. Sind im Umkreis von 55 Metern weniger als drei für Bodenziele geeignete Einheiten verfügbar, prüft die KI zuerst die eigene Kaserne. Läuft dort ein Auftrag oder kann die KI Infanterie bestellen, setzt sie neue Werftaufträge während des Engpasses aus. Die Tests prüfen die Bestellung, den Schutz laufender Aufträge und die anschließende Freigabe bei allen drei Parteien.

Der kontrollierte Test nutzt KI-Seed 41. Zusätzliche freie Dreiergefechte mit Karten-Seed 41 und ohne festen KI-Seed prüfen das Zusammenspiel über 375 Sekunden. Sie liefern keine vergleichbaren Siegquoten. Für reproduzierbare KI-Entscheidungen im freien Gefecht zusätzlich `--aiseed=41` angeben.

## Befehle an große Gruppen

Marsch- und Angriffsbefehle rechnen höchstens acht Wege je Takt, damit das Spiel beim Befehl nicht stehen bleibt. Die C++-Erweiterung glättet die Wege (`native/smooth.h`) und liefert dieselben Punkte wie GDScript. Ein Marschbefehl an 200 Einheiten brauchte im Befehlstakt vorher rund 400 bis 700 ms, gestaffelt rund 25 ms und mit der C++-Glättung rund 10 ms. Gemessen ohne Grafik bei gleichzeitig laufenden Testpartien. Nach dem Aktualisieren `native/build.cmd` neu ausführen.

```text
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/command_latency_check.gd -- --autostart --map=41 --noevents --seed=41
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/group_orders_check.gd -- --autostart --map=41 --noevents --seed=41 --aiseed=41
godot --headless --audio-driver Dummy --script res://tools/path_smooth_check.gd -- --autostart --map=41 --noevents --seed=41
```

## Einheitentakt in C++ (18.12.2026)

Status, Befehl, Bewegung und Lage einer Fußeinheit rechnet `native/tick.h` in einem Aufruf statt in mehreren GDScript-Funktionen. C++ liest und rechnet zuerst und schreibt erst am Ende. Seltene Fälle wie neuer Weg oder Sonderfähigkeit gehen vorher unverändert an GDScript. Schuss und Zielsuche unterbrechen den Takt seit dem 31.12.2026 nur noch kurz (Abschnitt „Spitzen unter Feuer“). Fahrzeuge, Flugzeuge und Schiffe laufen weiter in GDScript, ebenso Partien mit weniger als 80 Einheiten.

Gefecht mit 400 Fußeinheiten, Seed 41, 150 Takte, ohne Grafik, Stand `546ff6a`, viermal im Wechsel. Andere Prozesse, darunter mehrere Godot-Läufe, belegten die CPU zu 76 bis 100 %. Alle Läufe endeten mit Prüfsumme 2694010228.

| Dauer für 150 Takte in ms | Läufe | Median | je Takt |
| --- | --- | ---: | ---: |
| GDScript (`--script-tick`) | 6860 / 5753 / 5628 / 4204 | 5690 | 37,9 |
| C++ | 4621 / 4622 / 3933 / 3737 | 4277 | 28,5 |

Das sind rund 25 % weniger. **Das Ziel von 16 ms je Takt ist damit nicht erreicht.** Auf einem freien Rechner wurde dieser Stand nicht gemessen. 47.489 Einheitentakte liefen in C++. Der Rest verteilt sich auf viele Posten: der C++-Takt selbst, die verbleibenden GDScript-Takte, Raster und Gruppenrechnung sowie die Arbeit außerhalb der Physik.

### Raster, Fernmodelle und gemeinsamer Takt (28.12.2026)

- **Raster und Umgebungssuche** (`native/grid.h`): C++ baut das Raster aller Einheiten und beantwortet daraus die Suchen in der Umgebung.
- **Fernmodelle** (`native/crowd.h`): Alle weit entfernten Fußfiguren bewegen sich in einem Aufruf je Bild.
- **Gemeinsamer Takt** (`native/run.h`, `scripts/troops.gd`): Ab 80 Einheiten rechnet ein Aufruf alle Einheiten und Gebäude, in der Reihenfolge der Engine. Vorher wechselte jede Einheit einzeln nach GDScript und zurück. Nach der Übernahme ist `is_physics_processing()` bei diesen Knoten falsch. Wer eine einzelne Einheit anhalten will, nimmt `process_mode`.
- **Mitfahrende** verwerfen das Raster nicht mehr. Vorher fiel mit jedem besetzten Transporter fast die ganze Truppe auf GDScript zurück.
- **Umsortieren** wirkt ab dem nächsten Takt. Nach `move_child` rechnet Godot in alter Reihenfolge weiter, bis irgendwo ein neuer Knoten dazukommt. Beim Aussteigen aus einem Transporter hing die Reihenfolge damit vom Zufall ab, im Mehrspieler womöglich auf jedem Rechner anders. Einheiten deshalb nur mit `reorder()` aus `scripts/troops.gd` umstellen.
- **Haltungen aus der Ferne:** Soldaten werfen sich wieder hin, ducken sich, humpeln und verarzten sich. In C++ fehlte das zwischenzeitlich.

Gefecht mit 400 Fußeinheiten, Seed 41, 150 Schritte, ohne Grafik und Ton, Stand `420c7d5`, sechs Paare im Wechsel. „Vorher“ schaltet die drei neuen Teile ab. Alle zwölf Läufe endeten mit Prüfsumme 150923478.

| Zeit je Schritt | vorher | jetzt |
| --- | ---: | ---: |
| Median | 11,5 ms | 9,1 ms |
| langsamste 5 % (typischer Lauf) | ab 22,0 ms | ab 18,4 ms |

Im Median der Paare sind das 22 % weniger. **Der mittlere Schritt liegt damit unter 16 ms, die langsamsten 5 % noch nicht** (Fortsetzung im Abschnitt „Spitzen unter Feuer“). Die Zeit für das Zeichnen kommt hinzu und ist hier nicht enthalten.

Mit Grafik, verborgen gestartet und mit höchstens zwei Schritten je Bild wie im Einzelspiel (`--steps=2`), drei Paare im Wechsel:

| Bilder je Sekunde | Läufe | Median |
| --- | --- | ---: |
| vorher | 12,4 / 14,4 / 17,8 | 14,4 |
| jetzt | 18,7 / 13,6 / 20,9 | 18,7 |

Die Werte streuen stark, im zweiten Paar war der neue Stand sogar langsamer. Ohne `--steps=2` holt der Test bis zu acht Schritte je Bild nach und zeigt deshalb nur 6 bis 8 Bilder/s. Das Einzelspiel tut das nicht.

Woraus die Bildzeit im Gefecht besteht, steht im Abschnitt „Woraus ein Bild besteht“.

Die Geschwindigkeit des Testrechners schwankt bis zum Faktor 2,5. Werte aus verschiedenen Sitzungen, auch die 28,5 ms oben, sind deshalb nicht vergleichbar. `tools/large_battle_smoke.gd` misst nach jedem Schritt eine feste Vergleichslast und gibt in der Zeile `SCHRITT` das Verhältnis dazu aus. Zum Vergleichen immer im Wechsel messen:

```powershell
godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/large_battle_smoke.gd -- --seed=41 --live --script-index --script-crowd --script-run
```

Jeder Schalter stellt einen Teil auf GDScript zurück: `--script-index` das Raster, `--script-crowd` die Fernmodelle, `--script-run` den gemeinsamen Takt.

### Spitzen unter Feuer (31.12.2026)

Mit derselben Saat rechnet jeder Lauf dasselbe. Die langsamsten Schritte waren deshalb immer dieselben: Dort fielen rund 140 statt 30 Einheiten für den ganzen Takt auf GDScript zurück, weil sie schossen, ein Ziel suchten oder alle zugleich ihre Heilungsquellen prüften.

- **Schuss, Zielsuche, Heilungsprüfung:** C++ rechnet den Status und schreibt ihn, ruft nur diesen einen Teil in GDScript auf (`_do_burst`, `_seek`, `_check_aura`), liest danach alles neu und rechnet Befehl, Bewegung und Haltung weiter. Muss GDScript nach dem Schuss doch übernehmen, läuft nur noch `_tick_rest`, sonst zählte der Status doppelt.
- **Schussfreigabe und Anhalten:** `_fire` setzt nur Werte an der eigenen Einheit. C++ ruft es am Ende des Takts auf und löscht auch den Weg selbst.
- **Zielabsprache des Westbunds** prüft die Reichweite erst, wenn das Ziel überhaupt in Frage kommt.
- **Musik und Waffengeräusche** werden vor dem ersten Schuss geladen. Im Profil kosteten sie genau zu Gefechtsbeginn rund 3 ms für das Musikstück und rund 2 ms für zwei Schussgeräusche.

Gefecht mit 400 Fußeinheiten, Seed 41, 150 Schritte, ohne Grafik und Ton, Stand `b60c51d` gegen `afd1b1f`, zehn Paare im Wechsel. Andere Programme belegten die CPU zu rund 30 %. Alle zwanzig Läufe endeten mit Prüfsumme 150923478. Die Zeiten sind über die Vergleichslast auf 0,257 ms umgerechnet, den Wert der Messung vom 28.12.

| Zeit je Schritt, Median der Läufe | vorher | jetzt |
| --- | ---: | ---: |
| Median | 9,6 ms | 8,2 ms |
| langsamste 5 % | ab 20,9 ms | ab 16,8 ms |
| langsamste 5 %, Spanne der Läufe | 16,5 bis 22,8 ms | 12,7 bis 18,5 ms |

In acht von zehn Paaren waren die langsamsten Schritte schneller, im Median um 19 %. **Das Ziel, 95 % der Schritte unter 16 ms, ist damit knapp verfehlt.** Nimmt man je Schritt den schnellsten der zehn Läufe, bleibt etwa das übrig, was das Spiel selbst kostet: Dann beginnen die langsamsten 5 % bei 10,8 statt 13,9 ms. Über 16 ms liegen so noch drei der 150 Schritte: der erste (29 ms), in dem alle 400 Figuren zugleich starten, sowie Schritt 31 (21 ms) und Schritt 64 (knapp über 16 ms) mit den größten Salven.

In den Spitzen laufen Befehl und Bewegung noch bei etwa 13 Einheiten in GDScript statt bei rund 140, meist weil sie einen neuen Weg brauchen. Der Rest sind die Schüsse selbst (rund 0,1 ms je Schuss in GDScript), verteilt auf viele kleine Posten.

Mit Grafik, verborgen gestartet (`--steps=2`), vier Paare im Wechsel:

| Bilder je Sekunde | Läufe | Median |
| --- | --- | ---: |
| vorher | 17,5 / 13,0 / 15,3 / 15,7 | 15,5 |
| jetzt | 16,3 / 13,3 / 18,3 / 19,6 | 17,3 |

Die Werte streuen stark, im ersten Paar war der neue Stand langsamer. Vermutlich belegten andere Programme dabei die Grafikkarte mit, denn derselbe Stand erreichte am Abend bei freier Karte 28 Bilder/s (nächster Abschnitt).

`--schritte` gibt im Großgefecht jeden Schritt einzeln aus. Weil Schritt n in jedem Lauf dasselbe rechnet, zeigt der Vergleich mehrerer Läufe, welche Spitzen vom Spiel kommen und welche von anderen Programmen.

`tools/tick_compare.gd` enthält dafür jetzt Gebäude, die unter Beschuss einstürzen, Beförderungen durch Abschüsse und Heilungsgebäude, die mitten im Lauf fertig werden. Die Zeile `ENDE` nennt, wie oft die neuen Wege liefen. Steht ein Weg auf 0, beweist der Vergleich für ihn nichts. „Abgewiesene Aufrufe“ muss 0 sein: Weist Godot einen Aufruf aus C++ ab, übernimmt GDScript still, das Ergebnis bleibt richtig und nur der Zeitgewinn fehlt. Genau das war bei `_seek` zunächst der Fall.

Sechs Partien mit je 200 Takten liefen ohne Abweichung: die Saaten 41, 43 und 44, eine KI-Partie (`--autostart --map=41 --aiseed=41 --truppen=180`) und die Missionen `c3` und `s3` (`--missionauto --truppen=180`). Zur Gegenprobe wurden acht Fehler absichtlich eingebaut. Jeder fiel auf, drei davon aber nur in der KI-Partie oder den Missionen. Deshalb immer alle sechs Partien vergleichen.

### Woraus ein Bild besteht (31.12.2026)

`tools/battle_frame_probe.gd` bucht im Gefecht mit 400 Fußeinheiten jedes Bild lückenlos auf Abschnitte. Mittelwerte je Bild, Median aus acht Paaren im Wechsel, Seed 41, 150 Schritte, höchstens zwei Schritte je Bild, Kamera 82 m entfernt, Entlastung der Übersicht von Anfang an aktiv:

| Zeit je Bild | vorher (`039cd25`) | jetzt (`803348f`) |
| --- | ---: | ---: |
| Rechenschritte | 18,5 ms | 17,8 ms |
| Zeichnen (CPU, samt Warten auf die Grafikkarte) | 9,4 ms | 6,8 ms |
| `_process` aller Knoten | 3,8 ms | 3,9 ms |
| Zeitgeber und Tweens | 1,0 ms | 0,4 ms |
| **Ganzes Bild** | **32,6 ms** | **28,9 ms** |
| Bilder je Sekunde | 28,4 (16,5 bis 30,9) | 32,1 (12,9 bis 35,4) |
| langsamste 5 % der Bilder | ab 52 ms | ab 49 ms |
| Spieltempo | 87 % | 91 % |

In sieben von acht Paaren war der neue Stand schneller. Im langsameren Paar war der Rechner stärker belegt, vermutlich durch ein anderes Spiel. Die Grafikkarte rechnet gleichzeitig und braucht rund 20 ms je Bild. **Gebremst wird das Bild also von der CPU, zu gut 60 % von den Rechenschritten.**

**Geändert: ferne Explosionen teilen sich Partikelsysteme** (`scripts/burst_pool.gd`). Jede Explosion legte fünf bis neun eigene Systeme an, am Ende des Testgefechts waren 267 zugleich vorhanden. Jetzt sind es 63, davon 55 unveränderte Raketenschweife. Ab 42 m Kameraabstand nutzen alle Stöße gleicher Art ein gemeinsames. Material, Teilchenzahl, Dauer und zeitlicher Ablauf bleiben, im Bildvergleich ist kein Unterschied zu sehen. Auch das abrupte Ende des Rauchs nach rund 4 s ist wie bisher. Nahe Explosionen und Effekte, die nach dem Auslösen gedreht werden, behalten eigene Systeme. Prüfen: `tools/burst_pool_smoke.gd`.

Was die Grafikkarte beschäftigt, jeder Anteil im selben Lauf alle fünf Bilder ab- und angeschaltet, zwei Läufe je Anteil:

| Abgeschaltet | Grafikkarte |
| --- | ---: |
| halbe Auflösung | −5,0 ms |
| Einheiten | −4,5 ms |
| Leuchten (Glow) | −3,5 ms |
| Sonnenschatten | −3,4 ms, dazu −1,7 ms beim Zeichnen auf der CPU |
| Nebel, SSAO, Lichter, Partikel | im Rauschen (−2,0 bis +2,4 ms) |

Kein einzelner Anteil sticht heraus. Auch die oberen Werte sind nur auf etwa 2,5 ms genau.

```powershell
./tools/godot_still.ps1 -Skript res://tools/battle_frame_probe.gd -Argumente "--seed=41 --live --steps=2 --ohne=schatten"
```

Ohne `--ohne` misst der Lauf nur die Abschnitte. `--einzelpartikel` stellt die alten Partikel her. Vor dem Messen prüfen, ob ein anderes Programm die Grafikkarte belegt: Mit einem zweiten Spiel daneben dauerte dasselbe Bild doppelt bis dreimal so lange.

### Kürzerer Rechenschritt (1.1.2027)

Ein gewöhnlicher Schritt des Gefechts mit 400 Fußeinheiten besteht aus vielen kleinen Posten, keiner davon über 0,5 ms. Verkürzt wurden:

- **Seltene Zustände** (Haus, Transport, Betäubung, Bergung, Deckung, Haltung, Schild, Waffe) las C++ für jede Einheit in jedem Takt neu. Jetzt setzen die Setter in `scripts/unit.gd` das Zeichen `tick_odd`, und C++ liest nur dann neu.
- **Mehr Takte ganz in C++:** Wegpunkte hakt C++ selbst ab, samt Sichtprüfung auf den übernächsten. Für die Rückkehr auf den Marschweg (`_rejoin`) und den Hordenbonus (`_check_horde`) ruft es nur noch diesen Teil in GDScript auf.
- **Ferne Figuren:** Beim Wechsel der Bewegung sprang der ausgeblendete AnimationPlayer an die neue Stelle und rechnete dafür das ganze Skelett einmal durch. Jetzt merkt sich `infantry_detail.gd` nur die Stelle. Haltung und Bildzeile aller 317 Fernfiguren blieben im Vergleich gleich, auch nach dem Umschalten auf die Nahansicht.
- **Kopfzeile:** Zwei Farben werden nur noch bei einer Änderung gesetzt statt in jedem Bild.

Gefecht mit 400 Fußeinheiten, Seed 41, 150 Schritte, am Netz, Stand `74fda29` gegen `bea2994`. Beide Stände warteten fertig geladen, bis Grafikkarte und Prozessor fast frei waren, und liefen dann direkt nacheinander, unsichtbar und stumm. Mediane aus fünf Paaren ohne und sechs Paaren mit Grafik, in Klammern die Spanne der Läufe. Alle endeten mit Prüfsumme 150923478.

| | vorher | jetzt |
| --- | ---: | ---: |
| **Ohne Grafik:** Schritt im Median | 6,6 ms (6,3 bis 7,5) | 4,7 ms (4,5 bis 5,3) |
| langsamste 5 % der Schritte | ab 15,8 ms (13,4 bis 17,7) | ab 11,6 ms (10,3 bis 13,8) |
| **Mit Grafik:** Bilder je Sekunde | 31,6 (29,4 bis 33,0) | 35,6 (33,4 bis 38,5) |
| ganzes Bild | 31,6 ms | 28,1 ms |
| davon Rechenschritte | 19,9 ms | 15,8 ms |
| langsamste 5 % der Bilder | ab 49 ms | ab 41 ms |
| Spieltempo | 94 % | 98 % |

Der neue Stand war in jedem Paar schneller, im Median um 27 % beim mittleren Schritt und um 13 % beim Bild. **Das Ziel, 95 % der Schritte unter 16 ms, ist auf ruhigem Rechner erreicht:** In jedem neuen Lauf waren es 96 bis 98 %. Über 16 ms bleiben in allen Läufen nur die ersten beiden Schritte, in denen alle Figuren zugleich starten (24 und 19 ms), und Schritt 31 (16,2 ms). Ein sechstes Paar ohne Grafik zählt nicht mit, weil beim alten Stand ein anderes Programm störte.

Neben anderen Programmen ist alles langsamer, der Gewinn aber ähnlich: In acht Paaren mit mehr Nebenlast stieg die Bildrate von 23,5 auf 26,8, die langsamsten 5 % der Schritte begannen ohne Grafik bei 17,8 statt 20,6 ms. Auf Akku sank der Median von 15,2 auf 12,1 ms. Die Vergleichslast taugt nicht zum Umrechnen zwischen solchen Zuständen, nur zum Aussortieren gestörter Läufe.

Physik und Navigation der Engine kosten hier nichts Messbares, ebenso die ausgeblendeten Skelette der Fernfiguren. Dort ist nichts zu holen.

`tools/tick_compare.gd` hat dafür den Schalter `--marsch`: eng gesetzte Wegpunkte und seltene Zustände, die einzeln und ohne Befehl im selben Takt wechseln. Ohne ihn blieben ein Fehler am vorletzten Wegpunkt und eine vergessene Deckung unbemerkt. Zur Gegenprobe wurden sieben Regeln verfälscht und acht der vierzehn Setter abgeschaltet, jeder Fehler fiel auf. Zusätzlich las eine Prüffassung der DLL in sechs Partien die gemerkten Werte jedes Mal nach: rund 85.000 Takte, keine Abweichung.

### Ducken im Krater auch in C++ (1.1.2027)

Soldaten unter Beschuss ducken sich in einem Krater, auch wenn sie nicht niedergehalten sind. Diese Regel stand zunächst nur in `scripts/unit.gd`. In großen Gefechten blieben ferne Soldaten deshalb teils aufrecht, bis sich ihre Haltung aus einem anderen Grund änderte. Auf Treffer, Schaden und Bewegung hatte das keinen Einfluss. C++ bekommt jetzt die Höhen vor den Einschlägen (`craters.original`) und den Schalter der Felddeckung und rechnet die Kratertiefe selbst.

`tools/tick_compare.gd` hat dafür den Schalter `--krater`: Einschläge unter Soldaten, die leicht unter Beschuss stehen. Ohne die Regel in C++ wich so in drei Partien über je 200 Takte fast jeder Takt ab, mit ihr keiner. Zur Gegenprobe wurden fünf Teile der Regel verfälscht (Regel fehlt, Deckung, Beschuss, Mindesttiefe, Standort), jeder Fehler fiel in beiden Probepartien auf.

### Wenn sich eine Regel ändert

Die Regeln stehen doppelt, in `scripts/unit.gd` und in `native/tick.h`. Betroffene Funktionen tragen den Hinweis „Regel steht auch in native/tick.h“. Bei einer Änderung:

1. `native/tick.h` nachziehen und mit `native/build.cmd` neu bauen.
2. Den Namen `stahlfront_tick_v6` in `native/search.cpp` und `scripts/game.gd` hochzählen. Ältere DLLs fallen dann auf GDScript zurück, statt nach alten Regeln zu rechnen. Ändern `_do_burst`, `_seek`, `_rejoin`, `_check_horde` oder `_tick_rest` Namen oder Parameter, ebenso `stahlfront_run_v6`. Kommt eine Einstellung für den ganzen Takt dazu, muss sie an zwei Stellen übergeben werden: `stahlfront_tick_begin_v2` und `stahlfront_index_v2` (der übliche Weg ab 80 Einheiten).
3. Merkt sich C++ einen weiteren Wert je Einheit (`Calm` in `native/tick.h`), braucht die Variable in `scripts/unit.gd` einen Setter, der `tick_odd` setzt.
4. `tools/tick_compare.gd` zweimal starten, einmal davon mit `--script-tick --script-run`, und beides noch einmal mit `--marsch` und mit `--krater`. Die Zeilen `TAKT` müssen gleich sein. Ohne `--script-run` nutzen beide Läufe die Reihenfolge aus `scripts/troops.gd`, und ein Fehler darin fällt nicht auf.

```powershell
godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/tick_compare.gd -- --seed=41 --takte=300 --jeder
```

Der Vergleich prüft in jedem Takt die Skriptvariablen jeder Einheit, ausgenommen reine Darstellung und Zwischenspeicher. Mit `--raster` vergleicht er zusätzlich Raster und Suchen. Gemischte Gefechte mit neuen, gefallenen, umsortierten, ein- und aussteigenden Einheiten, eine KI-Partie und die Missionen `c3` und `s3` liefen ohne Abweichung. Zur Gegenprobe wurden zwölf Regeln absichtlich verfälscht (Saaten 41, 43 und 44). Jede fiel in mindestens einem der drei Läufe auf, deshalb immer mehrere Saaten prüfen. Die bisherige Prüfsumme des Großgefechts allein genügt dafür nicht: Sie blieb auch bei zwei echten Fehlern gleich.

## Weniger Arbeit je Bild (18.12.2026)

Gefecht mit 400 Einheiten, Seed 41, 150 Takte, mit Grafik, Stand `69f46bc` gegen `6a0d98d` im Wechsel. Alle vier Läufe endeten mit Prüfsumme 2694010228. Andere Prozesse belegten die CPU vor jedem Lauf zu 87 bis 96 %, die Grafikkarte zu 13 bis 83 %. Die Werte zeigen deshalb das Verhältnis, nicht die Bildrate auf einem freien Rechner.

| | vorher (2 Läufe) | nachher (2 Läufe) |
| --- | ---: | ---: |
| Dauer für 150 Takte | 9,71 / 11,37 s | 8,62 / 7,49 s |
| Bilder je Sekunde | 7,7 / 6,6 | 8,7 / 10,0 |
| Bildzeit im Median | 125 / 139 ms | 105 / 96 ms |

- **Wildtiere** kosteten rund 4,5 ms je Takt, auch ohne Einheiten. Gruppen außerhalb des Bildes rechnen jetzt gesammelt alle 0,3 s, im Nebel entfällt die Haltung.
- **Ausgeblendete Skelette** hinter dem Fernmodell liefen weiter, bei 400 Figuren rund 2,5 ms je Bild.
- **Fußanimation** läuft einmal je Bild statt je Takt und geht aus der Ferne nur bei Änderungen an den AnimationPlayer.
- **Fernmodell** mit gröberen Stufen (`ImporterMesh.generate_lods`): in der Übersicht 4,8 statt 8,0 Mio. Dreiecke, im Bildvergleich kein sichtbarer Unterschied.
- **Erste Explosion** hielt das Spiel ohne Grafik 156 ms an, nach dem Vorwärmen beim Laden 3 ms.
- **Viele Effekte:** Ab 70 Partikelsystemen entfallen jenseits von 55 m Funken, Glut und Erdklumpen. Höchstens zehn Blitzlichter zugleich.

Das Ziel von 16 ms je Takt war damit nicht erreicht. Den größten Rest bildeten Befehle und Bewegung je Einheit in GDScript. Sie laufen inzwischen für Fußeinheiten in C++ (Abschnitt oben).

`tools/battle_cost_probe.gd` schaltet Anteile bei ruhenden Truppen reihum ab. Für das laufende Gefecht gilt `tools/battle_frame_probe.gd`: Die Zeilen von `--kampf` enthalten eigene Messarbeit und Höchstwerte statt der Werte je Bild.

```powershell
./tools/godot_still.ps1 -Skript res://tools/battle_cost_probe.gd -Argumente "--seed=41"
```

## Spieltempo bei Überlast

Im Einzelspiel mit normalem Tempo holt Godot höchstens zwei Takte je Bild nach (`scripts/lockstep.gd`). Braucht die Simulation länger, läuft die Spielzeit langsamer, statt dass die Bildrate auf wenige Bilder einbricht. Netzwerkpartien, Wiederholungen und `--speed` holen weiter bis zu acht Takte auf. Im Gefecht mit 400 Einheiten stieg die Bildrate im Median aus drei Läufen von 4,8 auf 8,9 Bilder pro Sekunde. Die Läufe schwankten stark (3,2 bis 12,8), weil nebenher Testpartien liefen. Die Spielzeit lief dabei auf etwa 30 bis 45 Prozent. 30 Bilder pro Sekunde sind damit nicht erreicht.

```powershell
./tools/godot_still.ps1 -Skript res://tools/large_battle_smoke.gd -Argumente "--bild --seed=41 --live --steps=2"
```

## Befehle und Zielwahl

Der unten beschriebene Test mit `--live --profile-steps --require-group` erfasst zusätzlich die automatische Zielsuche in `_scan` und die Prüfung vorhandener Ziele in `_valid_target`. Beide Zeiten sind im Befehlswert enthalten. Die Prüfung liest Team und Neutralität bei jedem Aufruf neu. Gebäude nutzen dieselbe Gegnerauswahl wie Einheiten innerhalb derselben Suchanfrage.

| Messung in ms für 150 Schritte | vorher (2 Läufe) | nachher (3 Läufe) |
| --- | --- | --- |
| Befehle | 1025 / 1009 | 921 / 967 / 880 |
| Zielprüfung | 234 / 234 | 215 / 229 / 202 |
| Zielsuche | 108 / 102 | 104 / 108 / 96 |
| Gesamtzeit | 5678 / 5679 | 5709 / 5930 / 5484 |

Der Befehlsaufwand sank im Mittel um 9,3 %. Die Gesamtzeit schwankte, im zweiten Lauf nach der Änderung liefen weitere Tests auf anderen logischen Prozessoren. Ein Vorteil für die Gesamtsimulation ist daraus nicht abzuleiten. Alle fünf Durchläufe endeten mit Prüfsumme 1933317251. Ohne `--live` prüft der Test zusätzlich die Gebäudewahl bei Teamwechsel und Neutralität.

## Kontakte in der Gruppenbewegung (v3)

C++ berechnet jetzt auch die Verdrängung bei normalen Bodenkontakten. Eine Bitmaske hält fest, welche Nachbarn zum Ergebnis beitragen. Godot prüft deren tatsächliche Position und die Regeln für Vorfahrt und Ausweichen. Weichen sie ab oder kommt ein unerwarteter Kontakt hinzu, wird die Bewegung einzeln berechnet. Nach dem Update unter Windows x64 einmal `native\build.cmd` ausführen. Ältere DLLs verwenden weiter die Einzelbewegung.

### Messung mit 400 Einheiten zu Beginn

Godot 4.7.2, ein logischer Prozessor, ohne Grafik und Ton, Seed 41. Zwei Läufe je Variante in der Reihenfolge aus, an, an, aus. Gemessen wurden 150 Simulationsschritte mit Zielwahl, Feuer und Verlusten. Alle Läufe endeten mit 320 Einheiten und Prüfsumme 1933317251.

| Zeit für 150 Schritte | Kontakte einzeln | Kontakte in der Gruppe |
| --- | ---: | ---: |
| Raster, Gruppenvorbereitung und Bewegung im Mittel | 1,996 s | 1,717 s |
| Gesamtdauer je Lauf | 6,438 / 6,781 s | 6,181 / 6,149 s |
| Übernommene Gruppenschritte | 29.294 | 41.931 |

Die Gesamtdauer enthält die Messinstrumentierung und schwankt mit der Rechnerlast. Die Messung erfasst 2,5 Sekunden Spielzeit und liefert keine Bildrate.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41 --live --profile-steps --require-group
```

- Für die Gegenprobe `--single-contacts` ergänzen. Die Einzelbewegung ist bereits in der Bewegungszeit enthalten.
- Zur Kontrolle gegen GDScript `--profile-steps` durch `--verify-motion --require-contacts` ersetzen. Mit `--mixed` kommen Fahrzeuge hinzu.
- Für den isolierten Vergleich bei Anmarsch und Kontakt `--live --profile-steps` durch `--compare-contacts` ersetzen. Der Test vergleicht den Verlauf über zwölf Schritte einschließlich Rasteraufbau.

## Bodenfahrzeuge und Infanterie in gemischten Verbänden

Die zweite Fassung der nativen Gruppenbewegung bezieht ab 80 Einheiten auch Bodenfahrzeuge ein. C++ berechnet für sie Geschwindigkeit, Fahrtrichtung, Bodenhöhe und Neigung voraus. Godot übernimmt einen vorberechneten Schritt nur bei unverändertem Auftrag und exakt übereinstimmender Lenkbewegung. Schiffe und Fluggeräte bleiben bei der Einzelbewegung.

Für jede Einheit merkt sich der Gruppenaufruf bis zu acht mögliche Nachbarn in der bisherigen Rasterreihenfolge. Beim Bewegen zählen deren aktuelle Positionen. Bei mehr Nachbarn, besonders großen Radien oder einem ungültigen Raster greift die bisherige Suche. So können bereits bewegte Einheiten den Weg freigeben oder versperren. Die neue Schnittstelle verlangt einen erneuten Build mit `native\build.cmd`. Bei einer älteren DLL bleibt die native Einzelbewegung verfügbar.

### Messung mit einem Viertel Fahrzeugen

| Zustand | Einheiten | C++ einzeln | C++ gemeinsam | Zeitersparnis |
|---|---:|---:|---:|---:|
| Anmarsch | 200 | 14,43 ms | 11,17 ms | 23 % |
| Kontakt | 200 | 11,10 ms | 9,75 ms | 12 % |
| Anmarsch | 400 | 36,84 ms | 33,57 ms | 9 % |
| Kontakt | 400 | 32,31 ms | 25,70 ms | 20 % |

Der Test vergleicht die beiden Rechenwege am selben Zustand, jeweils nach fünf und 90 Marschschritten. Gemessen wurde der Median aus drei Läufen mit jeweils zwölf Schritten, ohne Grafik und auf einem logischen Prozessor. Die Zahlen enthalten den Rasteraufbau und die Bewegung. Andere Hintergrundprozesse beeinflussen die Messungen. Die Werte ergeben keine Bildrate für das gesamte Spiel.

- `tools/large_battle_smoke.gd -- --seed=41 --mixed --compare-group --require-group` prüft die Zwischenzustände und misst die Zeiten der Tabelle. Die Ausgangsabstände sind für die größeren Fahrzeuge um den Faktor 1,85 erweitert.
- `--seed=41 --mixed --packed --verify-motion --require-group` stellt Fahrzeuge und Infanterie besonders eng zusammen. Bei 53.810 verglichenen Einzelschritten gab es keine Abweichungen. Die Simulation verwendete 44.484 vorbereitete Nachbarlisten.
- `tools/troop_orders_smoke.gd` mit `--group-orders --verify-motion` ergänzt die Engstellen- und Brückentests um eine ruhende Reserve außerhalb der Strecke. So wird die Gruppenberechnung für die acht marschierenden Einheiten aktiviert und ihre Nutzung geprüft.

Durch die Engstelle und über die Südbrücke kamen jeweils alle acht Einheiten an. Die Tests verglichen 13.048 und 13.483 Schritte ohne Abweichung. Beim ersten Kontakt mit 300 Infanteristen und 100 Fahrzeugen (`--mixed --live --verify-motion --require-group`) stimmten alle 55.131 verglichenen Schritte überein, darunter 3.363 gemeinsam vorberechnete Fahrzeugschritte. Beim Vergleich mit 400 Infanteristen blieben die Prüfsumme 1933317251 und 320 Überlebende erhalten. Die Gruppenberechnung übernahm 29.294 der 54.729 Schritte.

## Frühere Messreihe mit reiner Infanterie (3acfce8)

Ab 80 Einheiten bereitet die native Erweiterung für jeden Simulationsschritt eine gemeinsame Berechnung vor. Sie sortiert die Positionen nach der X-Koordinate und prüft, ob eine andere Einheit nahe genug für einen Kontakt sein könnte. Dabei berücksichtigt sie, wie weit die anderen Einheiten seit dem Aufbau des Feinrasters rücken dürfen. Fahrzeuge, Schiffe und Fluggeräte werden weiter einzeln bewegt.

Für Infanterie auf freiem Weg berechnet C++ den nächsten Schritt aus Wegpunkt und Tempo. Die Spielsimulation prüft in ihrer bisherigen Reihenfolge, ob Ausgangsposition, Bewegungswunsch und Zeitschritt noch stimmen. Ändert sich die Belegung einer Landzelle, verwirft das Spiel alle übrigen vorbereiteten Schritte. Bei möglichen Berührungen greift die Einzelberechnung auf die aktuellen Nachbarpositionen zu.

Die native Erweiterung nach dem Aktualisieren mit `native\build.cmd` neu bauen. Eine ältere DLL mit Einzelbewegung funktioniert weiterhin. Die folgenden Parameter ergänzen den Test `tools/large_battle_smoke.gd` mit `--seed=41`.

| Parameter | Prüfung |
|---|---|
| `--compare-group --require-group` | Zwölf Bewegungsschritte aus demselben Marschzustand, abwechselnd einzeln und gemeinsam. Für beide Varianten zählen Rasteraufbau, Datenübergabe und Bewegung. Jede Zwischenposition, Blickrichtung, Bewegungsanforderung und Geschwindigkeit geht in die Prüfsumme ein. |
| `--verify-motion --require-group` | Beim Marsch mit regulären Befehlen das vorberechnete Ergebnis pro Einheit gegen den Skriptschritt prüfen. |
| `--live --verify-motion --require-group` | Dasselbe im laufenden Gefecht mit 400 Startfiguren. |
| `--single-motion` | Nur die gemeinsame Berechnung abschalten. Die bisherige native Einzelbewegung bleibt aktiv. |

### Messergebnis mit Seed 41

| Zustand | Figuren | C++ einzeln | C++ gemeinsam |
|---|---:|---:|---:|
| Anmarsch | 200 | 7,20 ms | 5,51 ms |
| Anmarsch | 400 | 16,62 ms | 12,72 ms |
| Kontakt | 200 | 10,23 ms | 10,17 ms |
| Kontakt | 400 | 19,27 ms | 17,16 ms |

Der Vergleich nimmt nach fünf und nach 90 Marschschritten jeweils denselben Ausgangszustand für beide Varianten. Für den isolierten Test wird der Bewegungswunsch ohne neue Befehle fortgeschrieben. Angegeben ist der Median aus drei Läufen je Variante nach je einem Aufwärmlauf, jeweils als mittlere Zeit pro Schritt über zwölf Schritte. Godot lief ohne Grafik auf einem logischen Prozessor unter hoher Hintergrundlast. Im dichten Verband schwankten die Zeiten stärker. Bei 200 Figuren war dort kein eindeutiger Vorteil messbar. Die Zahlen umfassen den Aufbau des Rasters und sind deshalb mit der älteren Tabelle unten nur eingeschränkt vergleichbar.

Im Marschtest mit regulären Befehlen übernahm die Gruppenberechnung 41.242 von 53.951 nativen Einzelschritten. Im Gefecht übernahm sie mit 150 Aufrufen 24.602 von 54.729. Beide Vergleiche mit dem Skript ergaben null Abweichungen. Bei möglichen Kontakten und neuen Befehlen nutzte das Spiel weiterhin die Einzelberechnung. Die Messung erlaubt keine Aussage über die Bildrate mit Grafik.

## Bewegungsberechnung unter Windows x64

Die optionale [C++-Erweiterung](../README.md#grafik-und-technik) berechnet den nächsten Bewegungsschritt, die Abstände zu anderen Einheiten, das Ausweichen an gesperrten Zellen, die Bodenhöhe, den Hangfaktor für Fußtruppen und die Neigung von Bodenfahrzeugen. Godot bestimmt weiter die Route, die Reihenfolge der Nachbarn, die Fahrzeuglenkung samt Hangfaktor und den Flug von Starrflüglern. Bei blockierter Ausgangszelle oder wenn schwere Fahrzeuge Hindernisse beseitigen könnten, übernimmt der Skriptpfad den Schritt. Dadurch bleiben Geländeveränderungen und die Suche nach einer freien Zelle beim Spiel.

| Figuren | Skript | C++ | Zeitersparnis |
|---:|---:|---:|---:|
| 200 | 5,65 ms | 4,27 ms | 24 % |
| 400 | 10,18 ms | 8,86 ms | 13 % |

Der Test mit Seed 41 setzt für jede Variante den gleichen Marschzustand wieder ein. Nach einem Aufwärmlauf je Variante folgen drei Messungen je zwölf Schritte in wechselnder Reihenfolge. Angegeben ist der Median der mittleren Zeit pro Schritt über alle Figuren. Gemessen wird nur die Bewegung einschließlich Datenübergabe und Kontaktabfrage. Rasteraufbau, Befehle, Zielwahl, Prüfsummen und Grafik liegen außerhalb des Zeitfensters. Parallel liefen Funktionstests. Die Werte sind rechnerabhängig.

### Gegenprobe

Mit `--verify-motion` berechnet die Erweiterung den Schritt zuerst, dann führt das Skript ihn aus. Verglichen werden Position, Tempo, Blickrichtung, Bewegungswunsch und bei Bodenfahrzeugen die Geländeneigung. Schritte mit reinem Skriptrückfall werden nicht mitgezählt. Die folgenden fünf Prüfungen ergaben keine Abweichung.

| Test | Verglichene Einzelschritte |
|---|---:|
| Marsch mit 200 und 400 Figuren | 53.951 |
| Erster Kontakt mit 400 Figuren | 54.729 |
| Engstelle | 13.048 |
| Südbrücke | 13.483 |
| Transport und Spielstand | 13.611 |

Im ersten Engstellentest fehlten die künstlichen Mauern im C++-Raster. Jetzt nutzen Testaufbau, Gebäude und gefällte Bäume die gemeinsame Aktualisierung der begehbaren Landzellen. Alle acht Einheiten erreichten auf beiden Teststrecken ihre Zielaufstellung.

Nach der Zusammenführung mit der Gebäudeeinnahme auf Basis von 4a5449a brauchte das Gefecht mit Vulkan für 150 Schritte 5,39 s. Das entspricht 3,53 FPS bei 19 Bildern. Es blieben 320 Einheiten und die Prüfsumme 1933317251. Das Einzelresultat belegt keine stabile Verbesserung der Bildrate. 30 FPS bleiben offen.

Für den Zeitvergleich beim unten beschriebenen Test ohne Grafik `--compare-motion` ergänzen. Für die Gegenprobe separat `--verify-motion` verwenden. `--require-motion` prüft im laufenden Gefecht, ob native Schritte ausgeführt wurden.

## Erste C++-Komponente für die Simulation

Unter Windows x64 kann die Zielsuche ab 80 Einheiten eine native Vorauswahl verwenden. Der [lokale Build](../README.md#grafik-und-technik) ist optional. Godot behält die Entscheidung über gültige Ziele und die Reihenfolge bei Gleichstand. C++ bewertet einen Positionsstand aus dem Feinraster und gibt bis zu acht Kandidaten sowie eine Schranke für die übrigen zurück. Bei einem zu knappen Abstand, ungültigem Raster oder fehlender Erweiterung entscheidet die komplette Skriptsuche. Eine neue Markierung von Mira verwirft die zwischengespeicherten Daten.

### Vergleich am selben Spielzustand

Im Test mit Seed 41 auf Basis von aa1538d wird die Suche dreimal je Verfahren mit wechselnder Reihenfolge ausgeführt. Die Tabelle zeigt den Median für alle Abfragen zusammen. Die vorbereiteten Daten werden wiederverwendet. Der Aufbau des Rasters und die Bewegung sind in dieser Tabelle ausgeklammert.

| Abfragen | Skriptsuche | C++ mit Prüfung durch das Spiel |
|---:|---:|---:|
| 200 | 50,86 ms | 4,45 ms |
| 400 | 155,44 ms | 8,44 ms |

Alle Ergebnisse stimmten mit der vollständigen Referenzsuche überein. Der Test platziert zusätzlich neun Gegner innerhalb des Mindestabstands und prüft, dass das weiter entfernte gültige Ziel trotz der begrenzten Vorauswahl gefunden wird. Im getrennten Marschtest blieben die Prüfsummen 2709666930 und 441962923 erhalten.

Auf dem zusammengeführten Stand mit den neuen Fähigkeiten brauchten 150 Schritte ohne Grafik mit dem Skript 6,70 s und mit der Erweiterung 5,28 s. Beide Kontrollläufe endeten bei 320 Überlebenden mit derselben Prüfsumme 1933317251. Währenddessen liefen auch Funktionstests. Die Zeiten dienen zur Orientierung.

### Kurzes Gefecht mit Grafik

Vor der Integration der neuen Generalsfähigkeiten lief dieselbe Begegnung von 400 Figuren mit der Skriptsuche in 8,42 s und mit aktiver Erweiterung in 6,47 s. Beide Läufe zeichneten 19 Bilder für 2,5 Spielsekunden, entsprechend 2,26 und 2,94 FPS. In beiden Fällen blieben 320 Einheiten und die Prüfsumme 1933317251. Die Vorauswahl lieferte 1.767 Entscheidungen ohne vollständige Nachsuche. Das sind zwei Einzelmessungen bei schwankender Rechnerlast. Die 30 FPS im laufenden Gefecht bleiben offen.

Für den direkten Vergleich beim unten beschriebenen Test `--require-native` ergänzen. Diese Option lässt den Test bei fehlender DLL scheitern. Für das Gefecht mit Grafik jeweils `--live --script-search` oder `--live --require-native` verwenden.

## Simulation mit wiederverwendeter Nachbarschaft

**Die 400er-Szene läuft weiterhin langsamer als Echtzeit.** Der direkte Vergleich zum Stand e64ad3e zeigt einen kürzeren ersten Kontakt. Die Bildrate bleibt innerhalb der Schwankungsbreite der früheren Messreihe. Für eine belastbare Aussage zur Bildrate sind längere Messungen nötig.

| 150 Schritte mit 400 Startfiguren | e64ad3e | Mit Nachbarschaftsspeicher |
|---|---:|---:|
| Ohne Grafik, feste 60 Schritte je Spielsekunde | 4,83 s | 3,45 s |
| Mit Grafik, 1920 × 1009, 80 % interne Skalierung | 6,69 s | 5,19 s |
| Bilder pro realer Sekunde im Gefecht | 2,84 | 3,66 |
| Überlebende | 320 | 320 |
| Prüfsumme des Gefechts | 1933317251 | 1933317251 |

Je ein Lauf pro Variante mit Godot 4.7.2 und Seed 41. Die Zeit beginnt nach den Marschbefehlen und endet nach 2,5 Spielsekunden. Der Test ohne Grafik erfasst auch die Szenenlogik. Die nachträgliche Prüfsumme umfasst den Zufallszustand, die Zahl der Einheiten und je Einheit Position, Blickrichtung, Lebenspunkte, Befehl und Ziel-ID. Sie stimmte in allen vier Läufen überein.

Ab 80 Einheiten merkt sich das Spiel mögliche Nachbarn. Die Liste berücksichtigt, dass sich beide Seiten bewegen können. Die genaue Entfernung und die Reihenfolge der Kontakte werden weiterhin in jedem Schritt geprüft. Bei größeren Sprüngen fällt die Suche sofort auf das bisherige Raster zurück. Stehende Infanterie spart sich eine erneute Höhenabfrage, prüft aber weiterhin, ob etwa ein neues Gebäude die Zelle blockiert.

Der getrennte Marschtest mit 200 und 400 Figuren liefert weiterhin die Prüfsummen 2709666930 und 441962923. Er prüft die Wiederverwendung, verschiebt beide Seiten gegeneinander, vergleicht die Kontakte mit der vollständigen Suche und prüft das Verwerfen der Liste nach einem Positionssprung.

## Grafik und Gefechtsmessung bis e64ad3e

**30 FPS im laufenden Gefecht bleiben offen.** Zwei kurze Tests mit Bewegung, automatischer Zielwahl, Treffern und Verlusten erreichten 3,68 und 4,90 FPS. Die Übersicht mit animierten Figuren an festen Positionen erreichte im Median 35,8 FPS. Einzelne Bilder brauchen auch dort mehr als die für 30 FPS verfügbaren 33,3 ms.

![Erster Kontakt mit 400 Einheiten](review/kontaktFinal_kontakt.webp)

| Probe | Ausgangsstand 6d33bbb | Mit den Änderungen auf Basis von e296c78 |
|---|---:|---:|
| 150 Physikschritte im Gefecht, reale Dauer | 12,90 s | 5,16 s und 4,08 s |
| Bilder pro realer Sekunde im Gefecht | 1,47 | 3,68 und 4,90 |
| Überlebende nach 2,5 Spielsekunden | 320 | 320 |
| Übersicht, Median pro Bild | 71,10 ms | 27,96 ms |
| Übersicht, 95. Perzentil | 128,15 ms | 38,86 ms |
| Übersicht, FPS aus Median | 14,1 | 35,8 |
| Zeichenaufrufe im letzten Messbild | 4.424 | 1.095 |

Der Test startet auf der Standardkarte mit Seed 41. Westbund und Schattenfront bilden eine Seite gegen die Rote Allianz. Die Live-Messung beginnt nach dem Erteilen der Befehle. Beim Ausgangsstand wurden 19 Bildwechsel bis zum Ende der 150 Physikschritte gezählt, bei den neuen Läufen 19 und 20. Godot holt dabei mehrere Schritte je Bild nach. Die Probe umfasst weder Basiswirtschaft noch strategische KI. Sie misst nur die erste Begegnung. Der Ausgangsstand stammt aus der Zeit vor der Änderung an zerstörbaren Häusern. Im zweiten neuen Lauf wurden auch die gebündelten Effekte und die aktive Skalierung von 80 Prozent überprüft.

Für die Übersicht laufen dieselben Effekte nach festem Ablauf. Ein weiterer Lauf mit der automatischen Grafikentlastung erreichte 38,0 FPS aus dem Median und 34,72 ms am 95. Perzentil. Die Werte variieren mit der Rechnerlast. Die Bilder unten sind auf 1100 Pixel Breite verkleinerte Aufnahmen aus Godot.

| Übersicht | Nach dem Heranzoomen |
|---|---|
| ![400 Soldaten mit Fernmodellen](review/zoomFinal_400.webp) | ![Nahansicht mit Originalmodellen](review/zoomFinal_nah.webp) |

### Was sich beim Herauszoomen ändert

- Die Grafikkarte interpoliert die Körperbewegungen und die Ausrüstung aus je 25 Posen der vier Originalanimationen. In der Nähe übernimmt wieder das vollständige Skelett. Kleine, entfernte Effekte teilen sich einen Zeichenaufruf.
- Bei mindestens 180 sichtbaren Einheiten, großer Kameradistanz und wiederholt weniger als 35 FPS reduziert das Spiel die Schattenaufteilung und deaktiviert vorübergehend MSAA, Bildschirmspiegelungen und indirekte Bildschirmbeleuchtung. Unter Forward+ skaliert FSR die 3D-Ansicht von 80 Prozent je Achse auf die Ausgabegröße hoch. Die Oberfläche behält ihre Auflösung.
- Bei kürzerer Kameradistanz oder unter 120 sichtbaren Einheiten kehren die vorherigen Einstellungen zurück. `--fullfx` lässt die automatische Anpassung aus. Die Messungen oben verwenden dieselbe Ausgabegröße von 1920 × 1009, mit unterschiedlicher interner 3D-Auflösung.

Die Kontrollprobe mit `--only400 --fullfx` behielt die volle Auflösung und MSAA bei. Sie erreichte 24,6 FPS aus dem Median, 40,60 ms pro Bild und 47,70 ms am 95. Perzentil. Während dieser Kontrollprobe liefen auch Funktionstests ohne Grafik. Die Differenz lässt sich deshalb nur näherungsweise den Grafikeinstellungen zuordnen.

### Simulation ohne Grafik

| Figuren | Marsch je Schritt | Zielsuche je Schritt | Treffer | Prüfsumme |
|---:|---:|---:|---:|---:|
| 200 | 11,00 ms | 2,21 ms | 1.200 | 2709666930 |
| 400 | 17,10 ms | 4,75 ms | 2.376 | 441962923 |

Der Marsch mit 400 Figuren braucht hier allein schon mehr als die 16,67 ms für einen Schritt bei 60 Hz. Die Simulation behält ihren bisherigen Takt. Bei großen Gruppen grenzt ein zweites Raster die Nachbarschaft für die Bewegung ein. Der Test vergleicht Treffer und Reihenfolge mit der bisherigen Suche, verschiebt Einheiten innerhalb der Reserve und prüft den Rückfall auf das grobe Raster bei einem Sprung.

Bei der Zielwahl können Zellen ohne Gegner entfallen. Alle 600 Einzelvergleiche mit einer vollständigen Referenzsuche ergaben dasselbe Ziel, auch mit Bündnis, Waffenstillstand, Mindestabstand und Markierung. Die 400 Abfragen brauchten im selben Lauf 57,62 ms gegenüber 201,22 ms für diese Referenz. Die Referenz ist eine Kontrollrechnung im Test. Der frühere Spielcode enthielt bereits einzelne Optimierungen.

## Frühere Messreihe bis 6d33bbb

![Erster Kontakt von 400 Einheiten auf der Standardkarte](review/grossKontakt_kontakt.webp)

Der Westbund und die Schattenfront laufen auf die Rote Allianz zu. Der Test beginnt mit 400 Einheiten. Nach 150 Physikschritten oder 2,5 Spielsekunden sind in beiden Durchläufen 320 Einheiten übrig. Die Einheiten wählen ihre Ziele selbst. Im Test gibt es keine Basiswirtschaft und keine strategische KI. Die Szene dient der Funktionsprüfung bei hoher Last.

### Grafik

| Vorher, Stand 5e3ec6d | Nachher |
|---|---|
| ![400 Soldaten vor der Vereinfachung](review/grossAlt_400.webp) | ![400 Soldaten mit vereinfachter Fernansicht](review/grossTakt_400.webp) |

Beim Herauszoomen werden Punkte innerhalb desselben Ausrüstungsteils zusammengefasst. Materialgrenzen und die Zuordnung zu den Knochen bleiben erhalten. Die Fernansicht aktualisiert die Atembewegung in größeren Zeitabständen. Beim Gehen und in der Nahansicht laufen die Animationen im üblichen Takt. Der Test prüft beide Wechsel.

| Figuren | Stand | Median pro Bild | 95. Perzentil | FPS aus Median | Primitive im letzten Messbild |
|---:|---|---:|---:|---:|---:|
| 200 | Vorher | 84,99 ms | 111,32 ms | 11,8 | 17,83 Mio. |
| 200 | Nachher | 51,96 ms | 78,38 ms | 19,2 | 5,67 Mio. |
| 200 | Kontrolle nachher | 70,87 ms | 96,41 ms | 14,1 | 5,64 Mio. |
| 400 | Vorher | 110,86 ms | 148,67 ms | 9,0 | 30,45 Mio. |
| 400 | Nachher | 90,51 ms | 134,46 ms | 11,0 | 7,52 Mio. |
| 400 | Kontrolle nachher | 71,07 ms | 103,09 ms | 14,1 | 7,51 Mio. |

Gemessen unter Windows mit Godot 4.7.2, Vulkan Forward+, AMD Radeon PRO, 1920 × 1009. Bei gleicher Kamera und festem Effektablauf werden nach 26 Aufwärmbildern 80 Bilder ausgewertet. Der Zähler für Primitive umfasst auch Umgebung und Schatten. Die zeitgesteuerten Partikeleffekte können sich von Bild zu Bild unterscheiden. Die Messwerte schwanken mit der Auslastung des Rechners. Auch mit den Änderungen bleiben 400 Figuren eine hohe Last.

### Simulation

Die separate Messung ohne Grafik ruft für 90 Schritte mit je 1/60 Sekunde die Bewegungslogik und die Zielsuche auf. Pro Schritt sucht ein Fünfzehntel der Einheiten ein Ziel. Die Zeiten sind Mittelwerte und umfassen auch den Neuaufbau des räumlichen Index beziehungsweise das Sammeln der Kontrolldaten. Die Grafikmessung oben verwendet animierte Figuren an festen Positionen. Die FPS gelten deshalb nur für die inszenierte Szene.

| Soldaten | Marsch vorher | Marsch nachher | Zielsuche vorher | Zielsuche nachher | Prüfsumme beider Stände |
|---:|---:|---:|---:|---:|---:|
| 200 | 18,42 ms | 12,91 ms | 6,10 ms | 3,26 ms | 2709666930 |
| 400 | 33,89 ms | 28,36 ms | 16,69 ms | 10,53 ms | 441962923 |

Ein früher Abstandstest sortiert Nachbarn aus, die sich nicht berühren können. Die Zielsuche prüft Bündnisse einmal je Spieler und Anfrage. Die Reihenfolge der Kandidaten bleibt erhalten. Die Prüfsumme erfasst Position und Besitzer der gefundenen Ziele sowie Endpositionen und Befehlszustände. Sie stimmt für beide Gruppengrößen mit dem Ausgangsstand überein.

### Kontrolle mit den neuen Transportern

Nach dem Zusammenführen mit dem Transporter-Commit fc9afb9 erreichte dieselbe Grafikprobe 19,2 FPS mit 200 und 14,1 FPS mit 400 Soldaten. Die Simulation brauchte für Marsch und Zielsuche zusammen 19,43 bzw. 45,02 ms pro Schritt. Beide Prüfsummen blieben gleich. Die Transporter wurden separat getestet. Ein- und Aussteigen, der Wechsel ans andere Ufer und das Wiederherstellen eines Spielstands mit Passagieren funktionierten.

## Tests wiederholen

Unter Windows führt das Hilfsskript die Vulkan-Proben stumm auf einem unsichtbaren Desktop aus. Die Bilder liegen anschließend unter `.godot/gross_*.png`. Für die aktuelle Grafikprobe nur mit 400 Figuren im ersten Aufruf `--only400` zu den Spielargumenten hinzufügen.

```powershell
./tools/godot_still.ps1 -Skript res://tools/large_battle_smoke.gd -Argumente "--bild --prefix=gross_ --seed=41" -Sekunden 320
./tools/godot_still.ps1 -Skript res://tools/large_battle_smoke.gd -Argumente "--bild --prefix=gross_ --seed=41 --live" -Sekunden 320
```

Für die Simulationsmessung ohne Grafik und das kurze Gefecht gibt es zwei Varianten.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41 --live
```

Auch die Tests für Engstellen, Wiederholungen, den Modellkatalog und die bisherige 96er-Szene bestanden. In einzelnen Läufen ohne Grafikfenster meldete Godot fehlende Material- oder Schriftdaten und beim Beenden noch belegte Ressourcen. Die Vulkan-Proben liefen ohne solche Meldungen.
