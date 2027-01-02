# Felsufer und Steinschlag

Die Bilder zeigen Stahlfront vor und nach dem Umbau. Links läuft [ed88171](https://github.com/technicusterminus/Stahlfront/commit/ed88171ca0f76673f072f45dd4bd9387f522b1df). Das Spiel wählt für jedes Paar dieselbe Böschung aus dem Höhenfeld aus. Kamera, Tageszeit und Seed bleiben gleich. Die Aufnahmen stammen aus Godot 4.7.2 mit Vulkan.

## Zwei Furten · Seed 41

| Vorher | Nachher |
| --- | --- |
| ![Flussbogen mit glatter Böschung](review/fels_furt_vorher.png) | ![Ufer mit herausragenden Platten und dunklem Wassersaum](review/fels_furt_nachher.png) |
| ![Einschlag am Flussufer](review/fels_treffer_vorher.png) | ![Herausgelöste Gesteinsbrocken vor dem Feuerball](review/fels_treffer_nachher.png) |
| ![Rauch über der Böschung](review/fels_wasser_vorher.png) | ![Zwei Steine treffen unterhalb der Rauchwolke auf das Wasser](review/fels_wasser_nachher.png) |

Die letzten beiden Bildpaare zeigen denselben Einschlag nach rund 0,3 und 1,1 Sekunden. Jeder nahe, sichtbare Bodentreffer ab Stärke 1,2 an einem ausreichend steilen Hang kann neun Brocken abwerfen. Bis zu zwei davon werfen beim Eintauchen Wasser auf. An Land prallen sie ab und rollen aus. Sechs dieser Effekte dürfen gleichzeitig aktiv sein. Die Trümmer verschwinden nach 4,5 Sekunden.

## Wolfsfjord · Seed 4903

| Vorher | Nachher |
| --- | --- |
| ![Bucht im Nadelwald](review/fels_fjord_vorher.png) | ![Geschichtetes Ufer am Nadelwald](review/fels_fjord_nachher.png) |

## Rote Mesas · Seed 5302

| Vorher | Nachher |
| --- | --- |
| ![Graue Rundsteine auf dem Steilhang](review/fels_mesa_vorher.png) | ![Rötliche Sedimentschichten und Geröll am Fuß der Böschung](review/fels_mesa_nachher.png) |

## Wie das Spiel die Landschaft aufbaut

Stahlfront bleibt ein Godot-Spiel. Beim Kartenstart prüft [Recast](https://github.com/godotengine/godot/blob/4.7/modules/navigation_3d/3d/nav_mesh_generator_3d.cpp) über Godots NavigationMesh die Neigung und begehbare Flächen. Das hilft, freie Absätze im groben Kartenraster zu erkennen. Das Spiel prüft die Mittelpunkte der Felsen zusätzlich gegen Straßen und begehbare Rasterzellen. Der Rand einer Platte kann über die Zellgrenze ragen. Der bestehende Wegfinder behält die Kontrolle über Einheiten.

[Jolt Physics](https://docs.godotengine.org/en/4.7/tutorials/physics/using_jolt_physics.html) berechnet die Bewegung der Brocken auf einem lokalen Ausschnitt des Höhenfelds. Die Kollisionsebene ist von den Einheiten getrennt. Steinschlag und Spritzer sind optische Reaktionen. Sie verursachen keinen zusätzlichen Schaden. Die Platzierung gilt kartenübergreifend, die Auswahl hängt von Gelände und Biom ab.

Für den Spielstart genügen die neun Dateien unter [models/strata](../models/strata) zusammen mit dem übrigen Spiel. Sie umfassen rund 1,88 MB. Die folgenden Werkzeuge werden nur zur Herstellung verwendet.

| Werkzeug | Aufgabe |
| --- | --- |
| [Wicked Engine v0.72.178](https://github.com/turanszkij/WickedEngine/blob/v0.72.178/WickedEngine/wiNoise.h) | Das C++-Werkzeug verwendet die Perlin-Funktion für ein Höhenfeld mit mehreren Schichten. |
| [Terrain3D 1.1.0](https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable) | Liest das Höhenfeld ein und liefert Höhe und Neigung für die Felsschnitte. |
| [Voxel Tools 1.7](https://github.com/Zylann/godot_voxel/releases/tag/v1.7) | Erzeugt sechs Varianten aus räumlichen Distanzfeldern mit dem Transvoxel-Verfahren. |
| [Material Maker 1.8](https://github.com/RodZill4/material-maker/tree/1.8) | Erzeugt aus dem eigenen Schiefermaterial eine Höhen- und eine Normalentextur. |
| [Effekseer 1.80.8](https://github.com/effekseer/Effekseer/releases/tag/1808) | Übersetzt den eigenen Splittereffekt. Der [Godot-Renderer](https://github.com/effekseer/EffekseerForGodot4/releases/tag/1.80.5.1) zeichnet die Einzelbilder für das Spiel auf. |

## Erneut erzeugen und prüfen

Die Quelldateien liegen unter [tools/world](../tools/world). Die Herstellung unter Windows benötigt PowerShell 7, Git, die Visual Studio C++ Build Tools, Godot 4.7.2 und Vulkan. Im Projektstamm lädt `./tools/world/build.ps1 -Fetch` die festgelegten Versionen in den lokalen Cache. Ohne `-Fetch` nutzt der Aufruf bereits geladene Pakete. Erst `-Publish` übernimmt die neun fertigen Ressourcen in das Spiel. Der Schalter schreibt ausschließlich lokale Dateien.

Der Windows-Export von Material Maker stürzte auf dem Testrechner beim Start sporadisch ab. Für den erneuten Bau verwendet das Skript deshalb den Quellstand 1.8. Es wartet in der lokalen Kopie vor dem Export auf die Initialisierung und beendet den Renderthread vor dem Schließen. Beim Import des Werkzeugprojekts meldete Godot noch Warnungen zur Freigabe des Threads. Der anschließende Export lief durch. Alle neun neu erzeugten Spieldateien waren bytegleich mit den getesteten Ressourcen.

Die Tests laufen mit stummem Audiotreiber und `--nowarp`. Für die Bildprüfungen startet `tools/godot_still.ps1` das Spiel auf einem getrennten Windows-Desktop.

| Test | Prüfung |
| --- | --- |
| `tools/shore_views.gd` mit `--rock-check --bild` und Karte 57, 48 oder 54 | Platzierung, Straßen, verdeckte Treffer, Belastungsgrenze und Freigabe, auf Karte 57 zusätzlich Wassereintritt |
| `tools/rock_check.gd` auf Karte 57 und 48 | Flugbahn, tatsächliche Bodenkontakte auf dem trockenen Startplateau, Landung und Lebensdauer |
| `tools/naval_check.gd` auf Karte 57 und 59 | 14 Schiffstypen mit und gegen die Strömung |
| `tools/coastal_defence_smoke.gd` | Küstenverteidigung gegen die Rote Allianz und die Schattenfront |
| `tools/large_battle_smoke.gd` mit `--live --require-native --verify-motion` | Vergleich der Bewegungsberechnung in einem kurzen Gefecht mit 318 Einheiten |

Die drei Bildläufe ergaben 1.694 platzierte Felsen auf Zwei Furten, 1.695 auf Wolfsfjord und 1.697 auf Rote Mesas. Der gemessene Teil des Kartenaufbaus ab Beginn der Felsplatzierung einschließlich der Recast-Berechnung dauerte 299, 366 und 235 ms. Die Werte stammen aus je einem Lauf pro Karte. Die Bildrate im laufenden Spiel wurde dabei nicht gemessen.

Auf den beiden trockenen Testflächen registrierte Jolt 28 bzw. 30 Bodenkontakte. Die beiden Ufertreffer auf Zwei Furten und Wolfsfjord erzeugten jeweils zwei Wasserspritzer. Die 54.638 Bewegungsvergleiche im Großgefecht ergaben keine Abweichungen.
