# Gefechtsgrafik der drei Parteien

## Der Einsturz der Hauptquartiere

Der [aktuelle Vorher-Nachher-Vergleich](gebaeudezerstoerung.md) zeigt den Einsturz in sechs Abschnitten, die fliegenden Bauteile und die Ruinen. Hier sind die älteren Aufnahmen mit drei Abschnitten zum Vergleich erhalten.

| Westbund | Rote Allianz | Schattenfront |
|---|---|---|
| ![Der Landeplatz der Kommandozentrale kippt](review/einsturz_west.webp) | ![Das Dach sackt zuerst ein](review/einsturz_red.webp) | ![Der Turm des Verstecks kippt zur Seite](review/einsturz_shadow.webp) |
| Eine Seite gibt nach, der Landeplatz kippt. | Das Dach bricht ein, dann weichen die Außenwände auseinander. | Der Turm neigt sich, das Dach des Verstecks rutscht seitlich weg. |

Die älteren Vorschauen bestehen jeweils aus 48 gerenderten Bildern. Die Kamera bleibt dabei fest. Bei mehr als vier gleichzeitigen oder weit entfernten Einstürzen kippt das Modell als Ganzes. Der Bauplatz ist in beiden Fällen sofort frei.

## Fahrzeuge im Vergleich

Die erste Zeile zeigt den Stand vor der Überarbeitung, die zweite die aktuelle Fassung mit etwas weiterem Bildausschnitt. In der dritten Zeile löst sich eine Verkleidung und landet neben dem Wrack. Die Glut auf der Karosserie verblasst über elf Spielsekunden.

| Westbund · Falke | Rote Allianz · Bär | Schattenfront · Skorpion |
|---|---|---|
| ![Falke vorher](review/west_vorher.png) | ![Bär vorher](review/red_vorher.png) | ![Skorpion vorher](review/shadow_vorher.png) |
| ![Lichtleisten und Richtungsmarken](review/west_fahrzeug.png) | ![Gerippte Seitenteile und Laufrollen](review/red_fahrzeug.png) | ![Verschiedenfarbige genietete Bleche](review/shadow_fahrzeug.png) |
| ![Der Falke brennt aus](review/west_wrack.png) | ![Die Verkleidung des Bären löst sich](review/red_wrack.png) | ![Glut auf dem Skorpion](review/shadow_wrack.png) |

## Grafikprüfung vom 13. Dezember 2026

Godot 4.7.2 lief mit stummer Audioausgabe. Die Bilder stammen aus einem gezielt aufgebauten Test auf der Standardkarte mit freier Sicht und ausgeblendeter Oberfläche. Der Test löst die Zerstörung direkt aus. Die Nahaufnahmen gehen näher an die Modelle heran als die normale Spielkamera.

* `tools/graphics_smoke.gd` prüft die drei Hauptquartiere und Standardfahrzeuge. Mit `--bild --garage` entstanden 27 Vulkan-Aufnahmen, darunter die drei Sammler sowie Bastion, Koloss und der Pickup der Schattenfront. Der Test prüft die gegensätzlichen Kippbewegungen der Gebäudeseiten, die Glutspuren, die Freigabe des Bauplatzes und die Bodenhöhe des abgelösten Seitenteils.
* `tools/model_catalog_smoke.gd` lädt 54 Einheitentypen und 32 Gebäudetypen. 13 Fahrzeuge haben ablösbare Seitenverkleidungen, neun erhalten zusätzliche Laufrollen. 29 Gebäude verwenden ein importiertes Hauptmodell. Beim Schildrelais, Feldlazarett und Schrottdepot bewegen sich die separat aufgebauten Bauteile. Der Test prüft auch Reparaturen, verdeckte und unfertige Bauten, die Fernansicht und 14 direkt aufeinanderfolgende Einstürze. Nach Ablauf der Animationen müssen alle Trümmer entfernt sein.
* Die Spieltests für Objektschutz, Verladeposten, Schwarzmarkt und Nachschubschild bestanden auf Goldbucht. Im fensterlosen Betrieb meldete Godot bei einzelnen Tests fehlende Materialien oder Schriftdaten sowie noch belegte Ressourcen beim Beenden. Die Vulkan-Bildprobe lief ohne diese Meldungen. Eine Messung der Bildrate im laufenden Großgefecht steht aus.

Für einen erneuten Test im Projektordner mit bereits importierten Modellen eignen sich diese Aufrufe. Der erste nutzt den bestehenden unsichtbaren Windows-Desktop für Bildproben.

```powershell
./tools/godot_still.ps1 -Skript res://tools/graphics_smoke.gd -Argumente "--bild --garage" -Sekunden 210
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 30 --script res://tools/model_catalog_smoke.gd -- --seed=41
```
