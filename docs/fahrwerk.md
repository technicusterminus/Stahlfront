# Laufrollen, Ketten und Schlamm

Auf der Kuppe hebt sich die belastete Rolle. Die benachbarten Rollen federn je nach Bodenhöhe getrennt ein und aus. Hinter dem Panzer lösen sich Erdklumpen aus der Kette, drehen sich im Flug und zerfallen beim Auftreffen zu flachen Flecken.

## Fahrt über zwei versetzte Bodenwellen

Achte zuerst auf die Unterkante der Kette unter der mittleren Laufrolle und dann auf den Auswurf am Heck. Die kurzen Clips zeigen die Fahrwerke direkt in Godot.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/fahrwerk_west_tank_vorher.webp) | ![Falke nachher](review/fahrwerk_west_tank_nachher.webp) |
| Rote Allianz · Koloss | ![Koloss vorher](review/fahrwerk_red_heavy_vorher.webp) | ![Koloss nachher](review/fahrwerk_red_heavy_nachher.webp) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/fahrwerk_shadow_tank_vorher.webp) | ![Skorpion nachher](review/fahrwerk_shadow_tank_nachher.webp) |

## Alle sechs Panzer auf der Kuppe

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke vorher](review/fahrwerk_west_tank_vorher.png) | ![Falke nachher](review/fahrwerk_west_tank_nachher.png) |
| Westbund · Bastion | ![Bastion vorher](review/fahrwerk_west_laser_vorher.png) | ![Bastion nachher](review/fahrwerk_west_laser_nachher.png) |
| Rote Allianz · Bär | ![Bär vorher](review/fahrwerk_red_tank_vorher.png) | ![Bär nachher](review/fahrwerk_red_tank_nachher.png) |
| Rote Allianz · Koloss | ![Koloss vorher](review/fahrwerk_red_heavy_vorher.png) | ![Koloss nachher](review/fahrwerk_red_heavy_nachher.png) |
| Rote Allianz · Drache | ![Drache vorher](review/fahrwerk_red_flame_vorher.png) | ![Drache nachher](review/fahrwerk_red_flame_nachher.png) |
| Schattenfront · Skorpion | ![Skorpion vorher](review/fahrwerk_shadow_tank_vorher.png) | ![Skorpion nachher](review/fahrwerk_shadow_tank_nachher.png) |

## Was sich bewegt

- Falke, Bastion und Drache haben je sieben gefederte Laufrollen pro Seite. Bär, Koloss und Skorpion haben je sechs. Die höher liegenden Räder des Bären lenken die Kette um. Sie zählen nicht als zusätzliche Bodenkontakte.
- Die Federung tastet die Geländehöhe unter jeder Rolle ab. Die Höhe der Glieder und ihre Neigung folgen den Rollen. Die Kette läuft über die Endräder zurück. Eine abgeworfene Kette bleibt auf ihrer Seite stehen. Erst nach der Reparatur hinterlässt sie wieder Abdrücke.
- Auf nasser Erde hängen Menge und Flugbahn des Schlamms von Nässe und Fahrt ab. Die Klumpen sind räumliche Modelle mit Schwerkraft und Bodenkontakt. Für alle Panzer zusammen sind höchstens 240 gleichzeitig sichtbar. Auf Straßen und Schnee bleiben die bisherigen Wasser- oder Schneespritzer erhalten.
- Die Federung steuert die Darstellung in Kameranähe. Fahrgeschwindigkeit, befahrbare Flächen, Trefferberechnung und Befehle bleiben unverändert.

## Vergleich und Tests

Die linke Spalte zeigt [den Stand vor dem Umbau](https://github.com/technicusterminus/Stahlfront/commit/0323c617a72411df6ad3fde648b0302eea3781b2). Die [Bildprobe](../tools/suspension_views.gd) legt für beide Versionen dieselben versetzten Erhebungen von bis zu 24 Zentimetern auf der Standardkarte an. Diese Änderungen gelten nur während der Aufnahme. Sie verwendet Seed 41, Tageslicht um 15 Uhr, 3,5 Meter pro Sekunde und eine feste Regenstärke von 0,88. Die Regentropfen sind für freie Sicht ausgeblendet. Die Standbilder zeigen die jeweilige Rolle über dem Scheitel. Jeder Clip enthält 48 Bilder mit 20 Bildern pro Sekunde.

Der [Fahrwerkstest](../tools/suspension_check.gd) belastet bei jedem Modell links und rechts jeweils eine einzelne Achse. Er prüft das Ausfedern, die Gegenseite, die Kettenglieder und die Abdrücke bei Kettenriss und Reparatur. Außerdem prüft er Flugbahn, Aufprall und Begrenzung der Schlammstücke. Der [Schadenstest](../tools/armor_check.gd) prüft beide Flanken mit echten Treffern.

Unter Windows laufen die folgenden Proben stumm auf einem separaten Desktop ohne Mausversetzung. Die Aufnahmen liegen danach im Ordner `.godot`.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/suspension_check.gd -Argumente "--seed=41"
.\tools\godot_still.ps1 -Skript res://tools/armor_check.gd -Argumente "--seed=41"
.\tools\godot_still.ps1 -Skript res://tools/suspension_views.gd -Argumente "--seed=41 --prefix=federung_" -Sekunden 240
```
