# Gebäudezerstörung in Stahlfront

Ein Treffer von vorn sprengt die Fassade aus ihrer Verankerung. Die erste Dachhälfte knickt ein, die zweite folgt. Platten, Mauerbrocken und Träger fliegen aus dem Gebäude. Die Aufschläge wirbeln Staub auf. Zwischen den Trümmern glühen noch einige Sekunden lang Brandnester.

Die Aufnahmen zeigen links den [vorherigen Stand](https://github.com/technicusterminus/Stahlfront/commit/afd1b1fca529db30e07710396a6faf6de9b81f13) und rechts die neue Darstellung. Die Kamera, die Tageszeit und die Trefferposition sind in beiden Spalten gleich. Die Animationen stammen aus Godot und zeigen 3,6 Sekunden bei 20 Bildern pro Sekunde.

## Einsturz der drei Hauptquartiere

| Gebäude | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Kommandozentrale | ![Kommandozentrale vorher](review/ruine_west_hq_vorher.webp) | ![Kommandozentrale nachher](review/ruine_west_hq_nachher.webp) |
| Rote Allianz · Hauptquartier | ![Hauptquartier vorher](review/ruine_red_hq_vorher.webp) | ![Hauptquartier nachher](review/ruine_red_hq_nachher.webp) |
| Schattenfront · Versteck | ![Versteck vorher](review/ruine_shadow_hq_vorher.webp) | ![Versteck nachher](review/ruine_shadow_hq_nachher.webp) |

## Ruinen nach rund neun Sekunden

Beim Westbund bleiben Stahlprofile und Teile der Landemarkierung zu sehen. Bei der Roten Allianz brechen Säulen und Giebel ab. Im Panzerwerk bleibt der offene Schornstein stehen. Bei der Schattenfront knickt das Holzgerüst ein und Wellblech liegt über den Trümmern.

| Gebäude | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Kommandozentrale | ![Kommandozentrale vorher](review/ruine_west_hq_vorher.png) | ![Kommandozentrale nachher](review/ruine_west_hq_nachher.png) |
| Rote Allianz · Hauptquartier | ![Hauptquartier vorher](review/ruine_red_hq_vorher.png) | ![Hauptquartier nachher](review/ruine_red_hq_nachher.png) |
| Schattenfront · Versteck | ![Versteck vorher](review/ruine_shadow_hq_vorher.png) | ![Versteck nachher](review/ruine_shadow_hq_nachher.png) |
| Westbund · Waffenfabrik | ![Waffenfabrik vorher](review/ruine_west_factory_vorher.png) | ![Waffenfabrik nachher](review/ruine_west_factory_nachher.png) |
| Rote Allianz · Panzerwerk | ![Panzerwerk vorher](review/ruine_red_factory_vorher.png) | ![Panzerwerk nachher](review/ruine_red_factory_nachher.png) |
| Schattenfront · Schrottwerkstatt | ![Schrottwerkstatt vorher](review/ruine_shadow_factory_vorher.png) | ![Schrottwerkstatt nachher](review/ruine_shadow_factory_nachher.png) |

## Im Spiel

- Die neue Darstellung gilt für alle 32 Fraktionsgebäude. Bauart, Gebäudefunktion und Trefferseite bestimmen, welche Bauteile zu sehen sind. Für jedes Gebäude gibt es drei Varianten der Trümmerverteilung.
- In Kameranähe zerfallen bis zu vier fertige Gebäude gleichzeitig in vier Wandabschnitte und zwei Dachhälften. Bei größerer Entfernung oder bereits vier laufenden Einstürzen kippt der Bau als Ganzes. Baustellen hinterlassen nur flachen Schutt.
- Die Teile prallen am Gelände ab. Sie verursachen keinen zusätzlichen Schaden und blockieren keine Wege. Der Bauplatz ist sofort frei. Ein Neubau räumt überlappende Ruinen ab. Sonst beginnen sie 75 Sekunden nach dem Einsturz zu versinken.

## Nachstellen unter Windows

Der erste Lauf prüft 50 Treffer auf alle 32 Gebäudetypen, darunter Angriffe aus allen vier Richtungen auf die Hauptquartiere und Fabriken. Er prüft die Reihenfolge der Bewegungen, die Landung der Trümmer und den Wiederaufbau. Der zweite speichert Standbilder und animierte WebP-Dateien in `.godot`. Die Bildaufnahme braucht eine Grafikkarte. Beide Läufe nutzen einen separaten Desktop und bleiben stumm ohne Mausfang.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/collapse_check.gd -Argumente "--seed=41" -Bildrate 20 -Sekunden 300
.\tools\godot_still.ps1 -Skript res://tools/collapse_views.gd -Argumente "--seed=41 --prefix=ruine_" -Bildrate 20 -Sekunden 300
```
