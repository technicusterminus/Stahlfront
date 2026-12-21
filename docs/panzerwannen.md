# Gewichtsverlagerung der Panzerwannen

Am besten sieht man die Bewegung am Abstand zwischen der vorderen Seitenschürze und der ersten Laufrolle. Beim Anfahren hebt sich der Bug. In der Kurve legt sich die Wanne nach außen. Beim Bremsen taucht der Bug ein und federt kurz zurück. Die [Ketten und Laufrollen](fahrwerk.md) folgen dabei weiter dem Boden.

## Anfahren, Kurve, Vollbremsung und Schuss

Der Falke feuert geradeaus. Beim Koloss treffen die beiden Rückstöße seiner schräg gerichteten Rohre kurz hintereinander auf die schwere Wanne. Der leichtere Skorpion feuert zur Seite und wankt dabei deutlich stärker. Der Laser der Bastion und der Flammenwerfer des Drachen übertragen nur einen kleinen Impuls.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/wanne_west_tank_vorher.webp) | ![Falke nachher](review/wanne_west_tank_nachher.webp) |
| Rote Allianz · Koloss | ![Koloss vorher](review/wanne_red_heavy_vorher.webp) | ![Koloss nachher](review/wanne_red_heavy_nachher.webp) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/wanne_shadow_tank_vorher.webp) | ![Skorpion nachher](review/wanne_shadow_tank_nachher.webp) |

## Alle sechs Panzer beim Bremsen

Die Standbilder zeigen jeweils denselben Zeitpunkt, rund eine Zehntelsekunde nach dem Anhalten. Vergleiche die Neigung der Wanne mit der Linie durch die Radnaben.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/wanne_west_tank_vorher.png) | ![Falke nachher](review/wanne_west_tank_nachher.png) |
| Westbund · Bastion | ![Bastion vorher](review/wanne_west_laser_vorher.png) | ![Bastion nachher](review/wanne_west_laser_nachher.png) |
| Rote Allianz · Bär | ![Bär vorher](review/wanne_red_tank_vorher.png) | ![Bär nachher](review/wanne_red_tank_nachher.png) |
| Rote Allianz · Koloss | ![Koloss vorher](review/wanne_red_heavy_vorher.png) | ![Koloss nachher](review/wanne_red_heavy_nachher.png) |
| Rote Allianz · Drache | ![Drache vorher](review/wanne_red_flame_vorher.png) | ![Drache nachher](review/wanne_red_flame_nachher.png) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/wanne_shadow_tank_vorher.png) | ![Skorpion nachher](review/wanne_shadow_tank_nachher.png) |

## Rückstoß pro Schuss

Für diesen Messwert steht der Panzer still. Der Test löst einen einzelnen Rückstoß aus und misst nach sieben Schritten bei 60 Hz, also nach rund 117 Millisekunden, wie weit sich die Wanne aus der Ruhelage geneigt hat. Die Werte sind auf zwei Nachkommastellen gerundet. Beim Koloss kommt im regulären Spiel kurz danach der zweite Schuss hinzu.

| Partei | Panzer | Neigung |
| --- | --- | ---: |
| Westbund | Falke | 1,99° |
| Westbund | Bastion | 0,08° |
| Rote Allianz | Bär | 2,22° |
| Rote Allianz | Koloss | 1,80° |
| Rote Allianz | Drache | 0,28° |
| Schattenfront | Skorpion | 2,48° |

## So entsteht der Vergleich

Die linke Spalte zeigt [den Stand vor dem Umbau](https://github.com/technicusterminus/Stahlfront/commit/03b1c20eb0c51e29ddfb1f749b66e943505a3fc8). Für beide Spalten fährt das [Aufnahmeskript](../tools/hull_views.gd) in Godot bei gleichem Licht auf derselben Karte mit Seed 41. Es gibt Tempo und Richtung vor, folgt dem Panzer mit der Kamera und löst bei 2,7 Sekunden die Waffe der Einheit aus. Jede viersekündige Aufnahme enthält 80 Bilder mit jeweils drei Simulationsschritten. Die Aufnahmen zeigen ein kontrolliertes Manöver ohne gegnerische KI.

Der [Wannentest](../tools/hull_check.gd) prüft unter anderem die Drehrichtung bei vier Turmstellungen, die Federung bei 30, 60 und 120 Schritten pro Sekunde und das Abklingen nach einem Schuss. Die Granate startet an der sichtbaren Mündung. Für ihre Flugzeit zählt die neutrale Turmaufnahme, damit die Federung die Berechnung nicht verändert. Der [Spielstandtest](../tools/save_match_smoke.gd) speichert im Szenario `gefecht` während des Wankens und prüft die Bewegung nach dem Laden.

Unter Windows lassen sich die Aufnahmen stumm auf einem getrennten Desktop wiederholen.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/hull_views.gd -Argumente "--seed=41 --prefix=wanne_" -Sekunden 240
```

Die Dateien liegen anschließend unter `.godot/wanne_*.png` und `.godot/fahrt_wanne_*.webp`.
