# Waldboden, Geröll und Wege

Die Bilder stammen direkt aus Stahlfront. Links ist jeweils der [Ausgangsstand c12656b](https://github.com/technicusterminus/Stahlfront/commit/c12656b3a474fb48d1c252a62437b6fc2aa28211) zu sehen, rechts der überarbeitete Boden. Für jedes Paar blieben Karte, Seed, Kameraposition, Licht und Wetter gleich. Gräser und Tiere können sich zwischen den Aufnahmen bewegen.

## Wolfsfjord

Die dunkleren Stellen unter den Kronen gehen in Moos und Laub über. Am Rand eines abgebrochenen Stamms erkennt man einzelne Wurzeln, die Jahresringe und Zweige. Die Übersicht am Fluss zeigt, wie die Feldwege Holz, Kisten, Öl und Erz miteinander verbinden.

| Vorher | Nachher |
|---|---|
| ![Waldrand mit glattem Baumstumpf](review/boden_wald_vorher.png) | ![Stumpf mit Wurzelansätzen, Rinde und trockenem Laub](review/boden_wald_nachher.png) |
| ![Lager auf der Wiese am Fjord](review/boden_lager_vorher.png) | ![Feldwege zwischen den vier Lagern am Fjord](review/boden_lager_nachher.png) |

## Hohlweg und Goldbucht

Auf Hohlweg bleibt zwischen den ausgefahrenen Spuren ein schmaler Grasstreifen. Die unbefestigten Wege dienen der Orientierung. Der Geschwindigkeitsvorteil bei Regen bleibt den befestigten Straßen vorbehalten.

Für den Kreuzungstest steht die Hafenstadt aus der Kampagne auf der ebenen Startfläche der Goldbucht. Der Test setzt den Verfall für beide Aufnahmen auf 42 Prozent. Die reguläre Goldbucht bleibt unverändert. An der Kreuzung enden jetzt die Bordsteine vor der Einmündung.

| Vorher | Nachher |
|---|---|
| ![Wiese vor dem Kistenlager](review/boden_weg_vorher.png) | ![Ausgefahrener Weg zum Kistenlager](review/boden_weg_nachher.png) |
| ![Sich überlagernde Fahrbahnen und Gehwege](review/boden_strasse_vorher.png) | ![Durchgehende Kreuzung mit abgenutztem Asphalt](review/boden_strasse_nachher.png) |

## Rote Mesas und Hohlweg

Geröll sammelt sich dort, wo Abflussrinnen am Hangfuß auf flacheren Boden treffen. Weiter unten laufen die Schuttfächer in kleinere Splitter aus. In trockenen Gebieten liegen die Felsplatten in flachen Schichten. Am Grat auf Hohlweg stehen sie steiler und sind gegeneinander geneigt.

| Vorher | Nachher |
|---|---|
| ![Übergang vom roten Fels zur Wiese](review/boden_halde_vorher.png) | ![Rötlicher Schuttfächer am Fuß der Rinne](review/boden_halde_nachher.png) |
| ![Felsrücken zwischen zwei Goldlagern](review/boden_grat_vorher.png) | ![Aufgestellte Felsplatten und Geröll am Fuß des Rückens](review/boden_grat_nachher.png) |

## Aufwand und Prüfungen

Die neue Bodenbedeckung wird einmal beim grafischen Kartenaufbau erzeugt. Auf dem Testrechner dauerte dieser Schritt in den vier Vergleichsszenen 412 bis 517 Millisekunden. Pro Karte sind höchstens 13.500 kleine Steine und 3.400 Gruppen aus Laub und Zweigen vorgesehen. Godot blendet die Gruppen in der Ferne aus. Die Messung erfasst den Aufbau, die Bildrate im laufenden Spiel wurde hier nicht gemessen.

| Prüfung | Ergebnis |
|---|---|
| `field_paths_check.gd` | 61 Kartenvorlagen mit Standardseeds vor der Besiedlung. Bei zweimaliger Erzeugung waren alle Wegmasken identisch. 1.604 Verbindungen. Höhen, Sperrzellen, Wasser, Baumzellen, befestigte Straßen und der Zufallszustand der Partie blieben gleich. |
| `ground_views.gd` | 18 Kamerapositionen auf vier Karten. Die Prüfsummen von Gelände, Sperrzellen, Wasser, Straßen und Baumpositionen vor und nach dem Umbau stimmten überein. Kein geprüfter Mittelpunkt von Geröll oder Streu lag auf einer Straße, in der Fahrspur oder abseits der Geländeoberfläche. |
| `hand_maps_check.gd` und `hand_map_fairness.gd` | Sechs Handkarten bestanden die Symmetrieprüfung vor der Besiedlung. Auf Hohlweg betrug der Unterschied der Wegsummen zu den neun nächsten Lagern nach Spielstart weiterhin 2,8 Prozent. |
| `woodland_views.gd` | 1.507 Baumzellen im Wolfsfjord, unveränderte Standortsignatur und 3.600 gültige Unterholzpositionen. |
| `furrow_views.gd` | Zwei Panzerfahrten auf Kreuzsee im Regen. In der wassergefüllten Spur sank die Wanne des zweiten Panzers um bis zu 24 Zentimeter ab. |
| `large_battle_smoke.gd` | Standardkarte und Zwei Furten mit jeweils 400 Einheiten zu Beginn. 109.250 verglichene Bewegungsschritte ohne Differenz zwischen der C++-Berechnung und der Referenz. |
| `rock_check.gd`, `shore_views.gd` und `naval_check.gd` | Zwei Furten mit Seed 41. Jolt registrierte 28 Kontakte im Wurftest. Beim Einschlag am Ufer lösten sich neun Felsstücke, zwei landeten im Wasser. 14 Schiffstypen, 1.932 Bewegungsschritte ohne Abweichung. |

Für neue Vergleiche speichert `ground_views.gd` mit `--reference` Kameras und Prüfsummen lokal im Verzeichnis `.godot`. Der zweite Lauf verwendet dieselben Argumente ohne `--reference` und einen anderen Bildpräfix. Die Karten sind 48, 56, 54 und 41. Nur Karte 41 erhält zusätzlich `--town`. Alle Aufnahmen entstanden mit `--bild --fullfx --rock-check --nowarp` und stummem Audiotreiber.
