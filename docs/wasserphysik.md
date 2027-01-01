# Abfluss und Spritzwasser

Beide Vergleiche stammen aus Godot 4.7.2 auf Kreuzsee mit Seed 41. Links läuft der [Stand vor der Strömung](https://github.com/technicusterminus/Stahlfront/commit/2985a8a4ecec4888c4d6827f93eae9ec825830f4). Kamera, Wetter, Tageszeit und Fahrbefehle stimmen für jedes Paar überein. Regentropfen vor der Kamera und die Bedienoberfläche sind ausgeblendet.

## Vom oberen Becken in die untere Mulde

Das Testgelände hat 5,8 % Gefälle. Die rechte Mulde füllt sich 28,8 Spielsekunden lang im Regen. Dann endet der Regen und das Testskript öffnet mit derselben Bodenfunktion wie bei den Panzerketten eine gebogene Rille zur linken Mulde. Der Clip zeigt 10,8 Spielsekunden im dreifachen Zeitraffer.

| Vorher | Nachher |
| --- | --- |
| ![Die alte Berechnung füllt jede Stelle einzeln](review/wasser_flow_vorher.webp) | ![Die Wasserfront wandert von rechts nach links](review/wasser_flow_nachher.webp) |
| ![Beide Mulden im bisherigen Modell](review/wasser_flow_vorher.png) | ![Die Rille und die tiefste Stelle der linken Mulde führen Wasser](review/wasser_flow_nachher.png) |

Im alten Modell konnte der Pegel nach dem Regen allein durch die gespeicherte Bodenfeuchte weiter steigen. Im neuen Modell sinkt der Pegel am oberen Messpunkt im Clip von 15,1 auf 12,1 cm. Am Knick der Rille stehen am Ende 3,1 cm, am unteren Messpunkt 1,3 cm.

Ein separater Test führt über die Grenze zweier Geländekacheln. Die untere Mulde bleibt bei geschlossenem Rand trocken. Sobald die Rille beide Seiten verbindet, steigt ihr Pegel ohne weiteren Regen von 0 auf 4,6 cm. Der obere Pegel sinkt von 17,3 auf 15,1 cm. Die Tiefen an zwei Punkten sind keine Volumenbilanz. Dafür prüft ein geschlossener Versuch ohne Regen und Versickerung die Summe aller Zellen bei jedem Schritt.

## Durchfahrt in Echtzeit

Ein erster Falke gräbt die beiden Spuren. Der zweite folgt mit einer Vorgabe von 4,2 m/s. Die Vorderkanten der Ketten schieben Wasser weg, während unter der Wannenmitte nachströmendes Wasser zur Seite gedrückt wird. Die Gischt hängt von Tempo, Fahrzeug und Wasserstand ab.

| Vorher | Nachher |
| --- | --- |
| ![Fahrt ohne Bugwelle](review/wasser_splash_vorher.webp) | ![Ketten werfen Wasser auf die Böschung](review/wasser_splash_nachher.webp) |
| ![Falke im bisherigen Wasser](review/wasser_splash_vorher.png) | ![Wasserfächer und abreißende Tropfen neben dem Panzer](review/wasser_splash_nachher.png) |

## Fahrversuche aller drei Parteien

Im gesonderten Fahrtest fährt jedes Modell zweimal dieselbe Bahn. Die Wartezeit beträgt 28,8 Spielsekunden bei 94 % Regenstärke. Gemessen wird drei Meter nach dem Start unter der linken Kette. Die Fahrversuche verwenden direkte Geschwindigkeitsvorgaben, um die allgemeine Wetterbremse auszuklammern.

| Panzer | Wassertiefe vor der zweiten Fahrt | Wassertiefe nach der zweiten Fahrt |
| --- | ---: | ---: |
| Falke | 11,5 cm | 3,7 cm |
| Bastion | 11,2 cm | 4,3 cm |
| Bär | 13,3 cm | 3,8 cm |
| Koloss | 13,5 cm | 10,8 cm |
| Drache | 12,5 cm | 7,0 cm |
| Skorpion | 9,0 cm | 2,6 cm |

## Modell und Grenzen

- In befahrenen Bereichen erfasst das Spiel die Spuren, benachbarte Senken und die Landestellen des verdrängten Wassers. Es berechnet diese Wasserstellen alle 125 Millisekunden auf einem Raster von 25 cm. Für [Flüsse, Seen und die Schifffahrt](gewaesser.md) gibt es ein eigenes Strömungsmodell.
- Pro Kante zählt der Unterschied zwischen den beiden Wasserspiegeln, also Bodenhöhe plus Wassertiefe. Ein Abfluss wird vollständig dem Nachbarn gutgeschrieben. Regen, örtlicher Rückhalt und Versickerung verändern die Gesamtmenge. Das Modell fasst bis zu 30 cm Wasser pro Stelle.
- Bei einer Durchfahrt verlagert die Simulation Wasser direkt auf benachbarte Stellen und den Rand. Die sichtbaren Fächer und Tropfen stellen diese Verdrängung dar. Ihre Flugbahnen ändern die Wassermenge kein zweites Mal. Alle Fahrzeuge teilen sich höchstens 48 Fächer und 1.152 Tropfen.
- Der Spielstand enthält die Wassermengen und den Rest des laufenden Zeitschritts. Beim Laden älterer Spurrillen wird der bisherige Pegel aus Bodenfeuchte und Zeitstempel übernommen.

## Tests und Aufnahmen wiederholen

```powershell
./tools/godot_still.ps1 -Skript res://tools/water_views.gd -Argumente "--seed=41 --prefix=wasser_" -Log "$PWD/.godot/wasser-bilder.log" -Sekunden 300 -Bildrate 20
./tools/godot_still.ps1 -Skript res://tools/water_check.gd -Argumente "--seed=41 --verify-motion" -Log "$PWD/.godot/wasser-test.log" -Sekunden 300 -Bildrate 60
./tools/godot_still.ps1 -Skript res://tools/furrow_check.gd -Argumente "--seed=41 --verify-motion" -Log "$PWD/.godot/spurrillen-test.log" -Sekunden 300 -Bildrate 60
```

Der Zusatz `--verify-motion` prüft die Bewegung gegen die C++-Erweiterung und kann ohne diese Erweiterung entfallen. Für die Vorher-Aufnahmen lief dasselbe Aufnahmeskript mit der oben verlinkten Spielversion.
