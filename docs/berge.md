# Vom Talboden bis zum Horizont

Die Bilder stammen aus Stahlfront. Links läuft der [Ausgangsstand 294c339](https://github.com/technicusterminus/Stahlfront/commit/294c339d5287fa3e8981aa67bea765414a572b50), rechts die neue Landschaft. Beide Aufnahmen verwenden dieselbe Karte, denselben Seed, dieselbe Kamera und dasselbe Nachmittagslicht. Bewegte Details wie Vögel können sich unterscheiden.

## Himmelstreppe

Breite Felsschultern und unregelmäßige Sättel lösen die spitzen Kegel ab. Auf flachen Vorsprüngen bleibt mehr Schnee liegen. Im Tal gehen die offenen Felsflächen über kleinere Steine und Flechten in den Waldboden über.

| Vorher | Nachher |
|---|---|
| ![Spitze Gipfel am Goldlager](review/berge_alpen_vorher.png) | ![Schneebänder auf den Graten am Goldlager](review/berge_alpen_nachher.png) |
| ![Glatte Felswand am Talboden](review/berge_wand_vorher.png) | ![Klüfte und Geröll am Fuß der Steilwand](review/berge_wand_nachher.png) |

## Wolfsfjord und Hohlweg

Im Wolfsfjord staffeln sich hinter dem Wald mehrere Bergzüge. Die Handkarte Hohlweg zeigt denselben Umbau aus der Spielperspektive. Der Felsrücken zwischen den beiden Goldlagern bleibt ein Hindernis, seine Oberkante ist jetzt zerklüftet.

| Vorher | Nachher |
|---|---|
| ![Wolfsfjord mit geschlossenem Randwall](review/berge_fjord_vorher.png) | ![Bewachsener Fels über dem Fluss und Bergzüge in der Ferne](review/berge_fjord_nachher.png) |
| ![Gleichförmiger Rücken auf Hohlweg](review/berge_hohlweg_vorher.png) | ![Bewachsener Grat und Felsabbrüche am Durchgang](review/berge_hohlweg_nachher.png) |

## Rote Mesas und Basaltinsel

Die trockenen Tafelberge haben flache Gesteinsbänder. Am Vulkan folgt die dunkle Kruste den steilen Wänden bis zum unregelmäßigen Kraterrand. Im Inneren färbt der Lavaschein den Fels.

| Vorher | Nachher |
|---|---|
| ![Gleichförmiger Rand hinter der Steppe](review/berge_mesas_vorher.png) | ![Gebrochene rote Felsschichten und Tafelberge](review/berge_mesas_nachher.png) |
| ![Runder Vulkankegel der Basaltinsel](review/berge_basalt_vorher.png) | ![Zerklüfteter Kraterrand und beleuchtete Innenwand](review/berge_basalt_nachher.png) |

## Wo sich die Wege ändern

Auf zehn Vorlagen ließen sich nach 24 Versuchen weiterhin einzelne Startplätze oder Lager vom ersten Startplatz aus nicht erreichen. Der Kartenbau plant dort von Anfang an flache Zugänge zu den Lagern und schmale Waldschneisen ein. Das geschieht vor dem Anlegen der Gewässer. Nordstern, Hochland, Adlerhorst, Felsplateau, Nebelberge, Waldwelt, Schwarzwald, Grünes Dach, Jagdrevier und Klippenküste bestanden den Test damit beim ersten Versuch. Für weitere generierte Karten gibt es nach 24 Fehlversuchen einen letzten Versuch mit Pässen.

Anschließend formt das Spiel das Relief im Inneren gesperrter Flächen. Alle Höhenpunkte, die an begehbare Flächen oder fällbare Bäume grenzen, bleiben erhalten. Die fernen Berge beginnen genau an den Randpunkten des Spielfelds und dienen allein der Darstellung. Recast prüft zusätzliche Felsvorsprünge auf begehbare Absätze. Das gemeinsame Limit für die Felsplatten an Ufern und Hängen liegt bei 1.700.

## Prüfprotokoll

| Prüfung | Ergebnis |
|---|---|
| `ridge_check.gd` mit allen 61 Vorlagen und ihren Standardseeds | 61 erreichbar. Beim anschließenden Formen der Berge änderten sich 1.864.756 Höhenpunkte. An den 1.896.083 geschützten Zellen blieb die Höhe gleich. |
| `hand_maps_check.gd` und Drehvergleich der Höhenänderung | Alle sechs Handkarten waren vor der Besiedlung symmetrisch. Der Umbau erhielt ihre Zwei- bzw. Vierfachsymmetrie. |
| `hand_map_fairness.gd` auf Hohlweg nach Spielstart | Die Wegsummen zu den neun nächsten Lagern unterschieden sich beim Standardseed um 2,8 %, bei Seed 41 um 3,3 %. Die Testgrenze liegt bei 5 %. Nach Spielstart wichen 88 bzw. 92 der 25.600 Sperrzellen von ihrem gedrehten Gegenstück ab. |
| `ridge_views.gd` auf den fünf abgebildeten Karten | 25 Ansichten. Die Prüfsummen für Sperrzellen, Wasser, Straßen und Baumzellen stimmen mit dem Ausgangsstand überein. Alle Randpunkte schließen an. |
| `woodland_views.gd` im Wolfsfjord | 1.507 Baumzellen mit unveränderter Standortsignatur. Alle 3.600 Unterholzpositionen lagen auf gültigem Boden. |
| `large_battle_smoke.gd` auf Standardkarte und Zwei Furten | Je 400 Einheiten zu Beginn. 109.250 verglichene Bewegungsschritte ohne Differenz zwischen C++ und der Referenz. |
| `naval_check.gd`, `rock_check.gd` und `shore_views.gd` auf Zwei Furten | 14 Schiffstypen, 1.932 Bewegungsschritte ohne Abweichung. Jolt registrierte 28 Bodenkontakte im Wurftest. Beim Ufertreffer kamen neun Trümmerstücke los, zwei fielen ins Wasser. |

Die Geländeprüfung läuft ohne Grafik. Sie prüft Erreichbarkeit und Höhen, keine vollständigen Partien auf jeder Karte. Für den Bildvergleich speichert `tools/ridge_views.gd` mit `--reference` die Kamera und vier Prüfsummen unter `.godot`. Derselbe Aufruf ohne `--reference` verwendet die gespeicherten Werte. Unter Windows läuft die Bildprobe mit `tools/godot_still.ps1` auf einem verborgenen Desktop ohne Ton und Mausfang.
