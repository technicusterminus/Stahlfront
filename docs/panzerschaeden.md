# Treffer auf der Panzerung

Beide Spalten zeigen die gleiche Trefferfolge bei **37,5 % Resthaltbarkeit**. Links ist der [bisherige Stand](https://github.com/technicusterminus/Stahlfront/commit/2c13a62abedaeb2a61d73b8640f3924e733ab2a3) zu sehen, rechts die überarbeitete Schadensdarstellung. Die Bilder stammen direkt aus Godot.

## Seitenschürzen

Drei Treffer erreichen die sichtbare Flanke aus unterschiedlichen Winkeln. Achte auf die Lackkanten und die Unterkante der Schürzen über den Laufrollen. Die Platten bleiben oben befestigt und biegen sich unten nach außen. Der Westbund trägt glatte Platten, die Rote Allianz gerippte Segmente und die Schattenfront versetzte Bleche mit aufgesetzten Streben.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke, Schürze vorher](review/treffer_west_tank_seite_vorher.png) | ![Falke, Schürze nachher](review/treffer_west_tank_seite_nachher.png) |
| Westbund · Bastion | ![Bastion, Schürze vorher](review/treffer_west_laser_seite_vorher.png) | ![Bastion, Schürze nachher](review/treffer_west_laser_seite_nachher.png) |
| Rote Allianz · Bär | ![Bär, Schürze vorher](review/treffer_red_tank_seite_vorher.png) | ![Bär, Schürze nachher](review/treffer_red_tank_seite_nachher.png) |
| Rote Allianz · Koloss | ![Koloss, Schürze vorher](review/treffer_red_heavy_seite_vorher.png) | ![Koloss, Schürze nachher](review/treffer_red_heavy_seite_nachher.png) |
| Rote Allianz · Drache | ![Drache, Schürze vorher](review/treffer_red_flame_seite_vorher.png) | ![Drache, Schürze nachher](review/treffer_red_flame_seite_nachher.png) |
| Schattenfront · Skorpion | ![Skorpion, Schürze vorher](review/treffer_shadow_tank_seite_vorher.png) | ![Skorpion, Schürze nachher](review/treffer_shadow_tank_seite_nachher.png) |

## Zieloptik

Der dritte Einschlag sitzt an der Turmfront. Im beschädigten Visier fehlen Teile der Scheibe. Glassplitter hängen in der Dichtung und der verbogene Deckel gibt den Blick auf die Fassung frei.

| Panzer | Vorher | Nachher |
| --- | --- | --- |
| Westbund · Falke | ![Falke, Zieloptik vorher](review/treffer_west_tank_optik_vorher.png) | ![Falke, Zieloptik nachher](review/treffer_west_tank_optik_nachher.png) |
| Westbund · Bastion | ![Bastion, Zieloptik vorher](review/treffer_west_laser_optik_vorher.png) | ![Bastion, Zieloptik nachher](review/treffer_west_laser_optik_nachher.png) |
| Rote Allianz · Bär | ![Bär, Zieloptik vorher](review/treffer_red_tank_optik_vorher.png) | ![Bär, Zieloptik nachher](review/treffer_red_tank_optik_nachher.png) |
| Rote Allianz · Koloss | ![Koloss, Zieloptik vorher](review/treffer_red_heavy_optik_vorher.png) | ![Koloss, Zieloptik nachher](review/treffer_red_heavy_optik_nachher.png) |
| Rote Allianz · Drache | ![Drache, Zieloptik vorher](review/treffer_red_flame_optik_vorher.png) | ![Drache, Zieloptik nachher](review/treffer_red_flame_optik_nachher.png) |
| Schattenfront · Skorpion | ![Skorpion, Zieloptik vorher](review/treffer_shadow_tank_optik_vorher.png) | ![Skorpion, Zieloptik nachher](review/treffer_shadow_tank_optik_nachher.png) |

## Schaden und Reparatur

- Die Schussrichtung und die Stellung von Wanne und Turm bestimmen die getroffene Baugruppe. Die genaue Position auf dem Modell ist angenähert. Der Schild fängt Schaden zuerst ab.
- Die beiden Schürzen, Bug, Heck und Turm behalten jeweils bis zu drei Spuren. Nahe Treffer vertiefen dieselbe Delle. Wenn die Plätze belegt sind, verdrängt ein stärkerer Treffer die schwächste Spur.
- Ein Treffer von vorn auf den Turm kann bei weniger als 60 % Resthaltbarkeit die Zieloptik zerstören, wenn er mindestens 9 % der maximalen Haltbarkeit kostet. Unter 25 % reicht dafür auch ein schwächerer Treffer aus dieser Richtung.
- Ab 70 % Haltbarkeit ist die Optik wiederhergestellt. Bei vollständiger Reparatur verschwinden auch Dellen und Lackschäden. Die Spuren bleiben beim Speichern und Laden erhalten.
- Die Änderungen betreffen das Aussehen. Sichtweite, Schussgenauigkeit, Bewegung und Schadenswerte bleiben gleich. Die Oberflächendetails und die Verformung der Schürzen nutzen das reguläre Panzermaterial. Im Testmodus `--plain-surfaces` ist weiterhin das beschädigte Visier zu sehen.

## Vergleich wiederholen

Das [Aufnahmeskript](../tools/impact_views.gd) setzt die Einheiten mit Seed 41 ins Tageslicht und löst vier kontrollierte Treffer über die Schadensfunktion des Spiels aus. Es blendet das kurze Aufleuchten aus, damit der Lack beim Vergleich sichtbar bleibt. Die beiden Perspektiven zeigen denselben Zustand. Der [Schadenstest](../tools/impact_check.gd) vergleicht jeden beschossenen Panzer mit einem unversehrten Fahrzeug desselben Typs. Der [Spielstandtest](../tools/save_match_smoke.gd) prüft den beschädigten Falken im Szenario `gefecht`.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/impact_views.gd -Argumente "--seed=41 --bild --prefix=treffer_" -Sekunden 240
.\tools\godot_still.ps1 -Skript res://tools/impact_check.gd -Argumente "--seed=41" -Sekunden 240
```

Die Aufnahmen liegen unter `.godot/treffer_*.png`. Die Bilder mit `_heavy` und `_optic` im Namen zeigen den Zustand nach dem vierten Treffer.
