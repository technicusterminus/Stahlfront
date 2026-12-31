# Wenn ein Panzer ausbrennt

Der zweite Treffer durchschlägt die rechte Flanke. Einzelne Schürzenplatten fliegen auseinander, die Kette springt vom vorderen Umlenkrad und zieht eine Kurve ins Gras. Gut eine halbe Sekunde später zündet die Munition im Wrack.

Die Aufnahmen stammen direkt aus Godot. Links läuft der [bisherige Stand](https://github.com/technicusterminus/Stahlfront/commit/5b05b59f511b27d85c1e883eda14090e6b19174d), rechts die neue Zerstörungsphysik. Fahrzeug, Standort, Kamera, Tageszeit und Trefferfolge sind jeweils gleich. Die kurzen Schleifen zeigen 3,2 Sekunden bei 20 Bildern pro Sekunde.

## Abschuss und Nachzündung

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/wrack_west_tank_vorher.webp) | ![Falke nachher](review/wrack_west_tank_nachher.webp) |
| Rote Allianz · Koloss | ![Koloss vorher](review/wrack_red_heavy_vorher.webp) | ![Koloss nachher](review/wrack_red_heavy_nachher.webp) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/wrack_shadow_tank_vorher.webp) | ![Skorpion nachher](review/wrack_shadow_tank_nachher.webp) |

## Die sechs Wracks nach rund zweieinhalb Sekunden

Beim **Westbund** brennt die Heckkassette. Das Geschütz sackt nach vorn, bei der Bastion blitzt die Entladung des Lasers bläulich auf. Bei der **Roten Allianz** reißt die Explosion den Turm von Bär und Koloss aus dem Drehkranz. Beim Koloss folgt eine zweite Zündung. Beim Drachen schlägt eine längere Stichflamme aus dem Tank. Der Skorpion der **Schattenfront** brennt seitlich aus. Sein verkanteter Turm hängt über den verbogenen Blechen.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/wrack_west_tank_vorher.png) | ![Falke nachher](review/wrack_west_tank_nachher.png) |
| Westbund · Bastion | ![Bastion vorher](review/wrack_west_laser_vorher.png) | ![Bastion nachher](review/wrack_west_laser_nachher.png) |
| Rote Allianz · Bär | ![Bär vorher](review/wrack_red_tank_vorher.png) | ![Bär nachher](review/wrack_red_tank_nachher.png) |
| Rote Allianz · Koloss | ![Koloss vorher](review/wrack_red_heavy_vorher.png) | ![Koloss nachher](review/wrack_red_heavy_nachher.png) |
| Rote Allianz · Drache | ![Drache vorher](review/wrack_red_flame_vorher.png) | ![Drache nachher](review/wrack_red_flame_nachher.png) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/wrack_shadow_tank_vorher.png) | ![Skorpion nachher](review/wrack_shadow_tank_nachher.png) |

## Was im Gefecht zählt

Die Schützen nutzen das Wrack weiterhin als Deckung. Die Besatzung flieht wie bisher. Die Trümmer blockieren keine Wege und die Nachzündungen verursachen keinen zusätzlichen Schaden. Die Bewegungen der Metallteile werden in Schritten von 1/60 Sekunde berechnet. Für die Kette gelten feste Abstände zwischen den Bolzen. Die Platten prallen am Gelände ab und bleiben geneigt auf dem Untergrund liegen.

Die aufwendige Variante läuft für sichtbare Abschüsse in Kameranähe innerhalb des bestehenden Limits von zehn länger brennenden Wracks. Bei größerer Entfernung oder ausgeschöpftem Limit verwendet das Spiel die einfachere Darstellung. Nach 3,5 Sekunden endet die Berechnung der Trümmer. Die Teile verschwinden zusammen mit dem Wrack.

## Nachstellen unter Windows

Der erste Lauf prüft alle sechs Typen von beiden Seiten, die jeweils andere Kette, den Bodenkontakt, die Nachzündungen und den Abbau der Trümmer. Zum Schluss werden elf Panzer gleichzeitig zerstört. Dabei müssen alle elf Wracks Deckung bieten, auch wenn nur zehn die aufwendige Physik nutzen. Der zweite Lauf speichert Standbilder und animierte WebP-Dateien in `.godot`. Beide benötigen die echte Grafikausgabe und laufen stumm auf einem separaten Desktop ohne Mausfang.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/wreck_check.gd -Argumente "--seed=41" -Bildrate 16 -Sekunden 300
.\tools\godot_still.ps1 -Skript res://tools/wreck_views.gd -Argumente "--seed=41 --prefix=wrack_" -Bildrate 20 -Sekunden 300
```
