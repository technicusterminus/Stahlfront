# Geschütze, Turmaufbauten und Motoren

Die zwölf Bildpaare zeigen alle sechs Panzer aus Stahlfront. Die linke Spalte stammt vom [Ausgangsstand 442208c](https://github.com/technicusterminus/Stahlfront/commit/442208cb2c34b8cb2daf039010312653fb1cde22). In jeder Zeile stimmen Fahrzeug, Kameraposition, Gelände und Sonnenstand überein. Alle Aufnahmen kommen direkt aus Godot. Ein Klick öffnet das Bild in voller Größe.

## Westbund · Falke

Die getrennten Segmente der Rohrhülle, die kleine Optik kurz vor der Mündung und die Winkelspiegel der Kommandantenkuppel prägen die Front. Am Heck sitzen zwei Lüfter unter Schutzgittern, flankiert von schmalen Kühllamellen.

| Vorher | Nachher |
| --- | --- |
| ![Falke – Geschütz und Turm vorher](review/turm_west_tank_front_vorher.png) | ![Falke – Geschütz und Turm nachher](review/turm_west_tank_front_nachher.png) |
| ![Falke – Motorbereich am Heck vorher](review/turm_west_tank_rear_vorher.png) | ![Falke – Motorbereich am Heck nachher](review/turm_west_tank_rear_nachher.png) |

## Westbund · Bastion

Die Laseröffnung liegt jetzt in einem Metallring. Die kleinere Leuchtfläche lässt die Kühlrippen, die Längsstege der Verkleidung und die Rohrblende sichtbar. Seitlich am Turm sitzen die Nebelwurfbecher.

| Vorher | Nachher |
| --- | --- |
| ![Bastion – Geschütz und Turm vorher](review/turm_west_laser_front_vorher.png) | ![Bastion – Geschütz und Turm nachher](review/turm_west_laser_front_nachher.png) |
| ![Bastion – Motorbereich am Heck vorher](review/turm_west_laser_rear_vorher.png) | ![Bastion – Motorbereich am Heck nachher](review/turm_west_laser_rear_nachher.png) |

## Rote Allianz · Bär

Das Rohr hat eine abgesetzte Verdickung, Metallbänder und eine offene Mündungsbremse. Die Sichtgeräte und die Lafette sitzen auf dem abgerundeten Turm. Unter dem Staukorb liegen flache Lüftungsgitter.

| Vorher | Nachher |
| --- | --- |
| ![Bär – Geschütz und Turm vorher](review/turm_red_tank_front_vorher.png) | ![Bär – Geschütz und Turm nachher](review/turm_red_tank_front_nachher.png) |
| ![Bär – Motorbereich am Heck vorher](review/turm_red_tank_rear_vorher.png) | ![Bär – Motorbereich am Heck nachher](review/turm_red_tank_rear_nachher.png) |

## Rote Allianz · Koloss

An der Doppelkanone sieht man die seitlich verschraubte Lagerung und die beiden getrennten Rohre. Bei einer Salve schießen sie nacheinander. Jedes Rohr läuft einzeln zurück. An den beiden Behältern am Heck sind Haltebänder, Einfüllstutzen und Leitungen zu sehen.

| Vorher | Nachher |
| --- | --- |
| ![Koloss – Geschütz und Turm vorher](review/turm_red_heavy_front_vorher.png) | ![Koloss – Geschütz und Turm nachher](review/turm_red_heavy_front_nachher.png) |
| ![Koloss – Motorbereich am Heck vorher](review/turm_red_heavy_rear_vorher.png) | ![Koloss – Motorbereich am Heck nachher](review/turm_red_heavy_rear_nachher.png) |

## Rote Allianz · Drache

Den kurzen Flammenwerfer umgeben eine geschlitzte Schutzhülle und eine außenliegende Zündleitung. Die beiden Vorratsbehälter mit roten Bändern lassen in der Mitte Platz für den Kühler.

| Vorher | Nachher |
| --- | --- |
| ![Drache – Geschütz und Turm vorher](review/turm_red_flame_front_vorher.png) | ![Drache – Geschütz und Turm nachher](review/turm_red_flame_front_nachher.png) |
| ![Drache – Motorbereich am Heck vorher](review/turm_red_flame_rear_vorher.png) | ![Drache – Motorbereich am Heck nachher](review/turm_red_flame_rear_nachher.png) |

## Schattenfront · Skorpion

Neben dem kurzen Geschütz sitzen unterschiedlich geneigte Zusatzplatten. Die Heckansicht zeigt die freiliegenden Zylinderbänke, Krümmer, Leitungen und zwei offene Auspuffrohre. Das Gepäck bewegt sich mit dem Turm. Der Motor bleibt fest auf der Wanne.

| Vorher | Nachher |
| --- | --- |
| ![Skorpion – Geschütz und Turm vorher](review/turm_shadow_tank_front_vorher.png) | ![Skorpion – Geschütz und Turm nachher](review/turm_shadow_tank_front_nachher.png) |
| ![Skorpion – Motorbereich am Heck vorher](review/turm_shadow_tank_rear_vorher.png) | ![Skorpion – Motorbereich am Heck nachher](review/turm_shadow_tank_rear_nachher.png) |

## Was sich im Gefecht ändert

Beim Koloss lag der alte Schusspunkt unten an der Wanne. Die Granaten starten jetzt an den beiden Mündungen, auch bei gedrehtem Turm. Für die Flugdauer gilt weiterhin der bisherige Bezugspunkt. Schaden, Reichweite, Salvenlänge und Feuerrate bleiben unverändert.

Der Rückstoß variiert je nach Waffentyp. Am stärksten sieht man ihn bei den Kanonen. Die zusätzlichen Geräte auf dem Turm und die Details am Motordeck werden nur aus der Nähe gezeichnet. Fahrzeuge desselben Typs teilen sich die Geometrie, die Bewegung der Rohre bleibt unabhängig. Die [neuen Nahaufnahmen](fahrspuren.md) zeigen die beweglichen Motorbauteile und die Höhenrichtung der Geschütze.

## Prüfung und Bildvergleich

[Der Funktionstest](../tools/turret_check.gd) prüft den Sitz der Baugruppen bei vier Turmstellungen, den Rückstoß, die Rückkehr in die Ausgangslage und für die Kanonen zusätzlich Geschossursprung, Ziel und Flugdauer. [Die Bildprobe](../tools/turret_views.gd) zeigt bei Seed 41 und 15 Uhr Spielzeit jeweils die Front und das Heck. Unter Windows laufen beide Prüfungen stumm auf einem eigenen Desktop mit deaktivierter Mausversetzung.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/turret_check.gd -Argumente "--seed=41"
.\tools\godot_still.ps1 -Skript res://tools/turret_views.gd -Argumente "--seed=41 --bild --prefix=turm_"
```
