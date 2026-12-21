# Panzer nach der Fahrt

Die [Vergleichsfahrten über Bodenwellen](fahrwerk.md) zeigen zusätzlich die Einzelfederung, bewegliche Kettenglieder und aufgewirbelte Erde.

## Mechanik in Bewegung

Der **Falke** hält nach einer Fahrt mit hoher Last. Unter den beiden festen Schutzgittern drehen sich die Lüfter gegenläufig. Die Kühllamellen schließen sich beim Abkühlen allmählich.

![Falke mit nachlaufenden Lüftern](review/fahrt_west_tank.webp)

Beim **Koloss** richten sich beide Kanonen auf ein höher gelegenes Ziel aus und gehen dann in die Ruhelage zurück. Die Rohre federn beim Schuss weiterhin einzeln zurück.

![Koloss beim Anheben und Absenken beider Rohre](review/fahrt_red_heavy.webp)

Beim **Skorpion** sieht man zwischen den freiliegenden Zylinderbänken die rotierende Riemenscheibe. Der Motor vibriert im Leerlauf leicht.

![Skorpion mit offenem Motorblock](review/fahrt_shadow_tank.webp)

## Vorher und nachher

Links steht der Stand [423525d](https://github.com/technicusterminus/Stahlfront/commit/423525d35cb540b475baa3de074b4a30e2b67e7f). Rechts sieht man dieselben Modelle mit der neuen Verschmutzung. Die Aufnahmen kommen aus Godot und zeigen einen kontrollierten Modelltest auf der Standardkarte mit Seed 41 und Tageslicht um 15 Uhr.

Jeder Panzer fährt zuerst 128 Meter trocken und anschließend weitere 128 Meter bei starkem Regen. Die Probe bewegt ihn in zwei Runden je Abschnitt mit vier Metern pro Sekunde über das Gelände. Nach jeweils zwei Sekunden im Stand nimmt die Kamera das Fahrzeug am selben Ort auf. Zur besseren Vergleichbarkeit ist der Regen für die Aufnahme ausgeschaltet. Die Fahne und das Gras bewegen sich zwischen den Bildern weiter.

### Westbund · Falke

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Falke, Trockenfahrt vorher](review/fahrt_west_tank_dry_vorher.png) | ![Falke, Trockenfahrt nachher](review/fahrt_west_tank_dry_nachher.png) |
| Regenfahrt | ![Falke, Regenfahrt vorher](review/fahrt_west_tank_mud_vorher.png) | ![Falke, Regenfahrt nachher](review/fahrt_west_tank_mud_nachher.png) |
| Motordeck nach Regenfahrt | ![Falke, Motordeck nach Regenfahrt vorher](review/fahrt_west_tank_engine_vorher.png) | ![Falke, Motordeck nach Regenfahrt nachher](review/fahrt_west_tank_engine_nachher.png) |

### Westbund · Bastion

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Bastion, Trockenfahrt vorher](review/fahrt_west_laser_dry_vorher.png) | ![Bastion, Trockenfahrt nachher](review/fahrt_west_laser_dry_nachher.png) |
| Regenfahrt | ![Bastion, Regenfahrt vorher](review/fahrt_west_laser_mud_vorher.png) | ![Bastion, Regenfahrt nachher](review/fahrt_west_laser_mud_nachher.png) |

### Rote Allianz · Bär

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Bär, Trockenfahrt vorher](review/fahrt_red_tank_dry_vorher.png) | ![Bär, Trockenfahrt nachher](review/fahrt_red_tank_dry_nachher.png) |
| Regenfahrt | ![Bär, Regenfahrt vorher](review/fahrt_red_tank_mud_vorher.png) | ![Bär, Regenfahrt nachher](review/fahrt_red_tank_mud_nachher.png) |

### Rote Allianz · Koloss

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Koloss, Trockenfahrt vorher](review/fahrt_red_heavy_dry_vorher.png) | ![Koloss, Trockenfahrt nachher](review/fahrt_red_heavy_dry_nachher.png) |
| Regenfahrt | ![Koloss, Regenfahrt vorher](review/fahrt_red_heavy_mud_vorher.png) | ![Koloss, Regenfahrt nachher](review/fahrt_red_heavy_mud_nachher.png) |
| Motordeck nach Regenfahrt | ![Koloss, Motordeck nach Regenfahrt vorher](review/fahrt_red_heavy_engine_vorher.png) | ![Koloss, Motordeck nach Regenfahrt nachher](review/fahrt_red_heavy_engine_nachher.png) |

### Rote Allianz · Drache

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Drache, Trockenfahrt vorher](review/fahrt_red_flame_dry_vorher.png) | ![Drache, Trockenfahrt nachher](review/fahrt_red_flame_dry_nachher.png) |
| Regenfahrt | ![Drache, Regenfahrt vorher](review/fahrt_red_flame_mud_vorher.png) | ![Drache, Regenfahrt nachher](review/fahrt_red_flame_mud_nachher.png) |

### Schattenfront · Skorpion

| Fahrt | Vorher | Nachher |
| --- | --- | --- |
| Trockenfahrt | ![Skorpion, Trockenfahrt vorher](review/fahrt_shadow_tank_dry_vorher.png) | ![Skorpion, Trockenfahrt nachher](review/fahrt_shadow_tank_dry_nachher.png) |
| Regenfahrt | ![Skorpion, Regenfahrt vorher](review/fahrt_shadow_tank_mud_vorher.png) | ![Skorpion, Regenfahrt nachher](review/fahrt_shadow_tank_mud_nachher.png) |
| Motordeck nach Regenfahrt | ![Skorpion, Motordeck nach Regenfahrt vorher](review/fahrt_shadow_tank_engine_vorher.png) | ![Skorpion, Motordeck nach Regenfahrt nachher](review/fahrt_shadow_tank_engine_nachher.png) |

## Verhalten im Gefecht

- **Staub** bleibt besonders auf waagerechten Blechen und am Laufwerk liegen. Auf Straßen sammelt sich weniger davon als auf losem Boden.
- **Schlamm** spritzt bei nassem Boden an Rollen, Ketten und Schürzen. Regen wäscht Staub schnell ab. Anhaftende Erde wird beim Trocknen heller und matter. Ein stehender Panzer sammelt im Regen keinen neuen Schlamm.
- **Schnee** setzt sich oberhalb der Schneegrenze ab. In tieferen Lagen schmilzt er wieder.
- **Abgase** treten abwechselnd an den beiden Auslässen aus. Lastwechsel und Schäden beeinflussen den Ausstoß. Die Ketten wirbeln auf nassem Untergrund Spritzer auf.
- **Spielstände** bewahren den Belag für jedes Fahrzeug. Bei früheren Spielständen beginnt die zusätzliche Schicht leer. Die Effekte verändern weder Werte noch Befehle. Die animierten Motorteile und die zusätzlichen Schmutzschichten setzen die normalen Materialeffekte voraus.

## Prüfung und Aufnahmen

[Der Fahrzeugtest](../tools/fieldwork_check.gd) prüft alle sechs Typen, die Oberflächen zweier Fahrzeuge desselben Typs, die Mündungen, den Nachlauf und bei aktiver Grafikausgabe auch die Schürzen nach Beschädigung und Reparatur. [Der Spielstandtest](../tools/save_match_smoke.gd) vergleicht im Fall `gefecht` den Zustand vor und nach einem Neustart.

Die [Bildprobe](../tools/fieldwork_views.gd) und die [Bewegungsprobe](../tools/fieldwork_motion.gd) speichern die Aufnahmen im Ordner `.godot`. Jeder Clip umfasst 48 Bilder mit 20 Bildern pro Sekunde. Unter Windows laufen diese Aufrufe stumm auf einem separaten Desktop ohne Mausversetzung.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/fieldwork_check.gd -Argumente "--seed=41"
.\tools\godot_still.ps1 -Skript res://tools/fieldwork_views.gd -Argumente "--seed=41 --bild --prefix=fahrt_"
.\tools\godot_still.ps1 -Skript res://tools/fieldwork_motion.gd -Argumente "--seed=41"
```
