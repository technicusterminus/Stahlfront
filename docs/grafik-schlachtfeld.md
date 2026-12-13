# 96 Soldaten auf der Standardkarte

![Westbund, Rote Allianz und Schattenfront im Gefecht](review/feld_front_nachher.webp)

Die Aufnahmen stammen aus Godot mit ausgeblendeter Oberfläche. In der inszenierten Szene stehen sich 96 animierte Figuren gegenüber. Ort, Blickwinkel und die Reihenfolge der Treffer bleiben gleich. Die Partikel bewegen sich in Echtzeit, daher sehen Rauch und Feuer in jedem Durchlauf etwas anders aus.

## Parteien im Vergleich

Links steht jeweils die reguläre Infanterie, daneben der schwere Trupp. Die dritte Figur zeigt zum Vergleich den bisherigen Helden von hinten. Die Besätze übernehmen die Spielerfarbe. Die Stirnleiste des Westbunds, die Feldbrille der Roten Allianz und das Tuch der Schattenfront unterscheiden sich auch in ihrer Form.

| Vorher | Nachher |
|---|---|
| ![Westbund zuvor](review/feld_west_vorher.webp) | ![Westbund mit Visierleiste und Winkel](review/feld_west_nachher.webp) |
| ![Allianz zuvor](review/feld_red_vorher.webp) | ![Allianz mit Feldbrille, Schal und Gepäckrolle](review/feld_red_nachher.webp) |
| ![Schattenfront zuvor](review/feld_shadow_vorher.webp) | ![Schattenfront mit Stirnband und dunklem Schultertuch](review/feld_shadow_nachher.webp) |

## Vegetation und Gelände

Böen bewegen eine ganze Wiese in dieselbe Richtung. Am Waldrand sind einzelne Blatttriebe, Blüten, Rinde und Wurzelansätze zu sehen. Die Holzlager verwenden dieselben Fichten wie der Wald. Die Felsstruktur folgt auch steilen Hängen. Auf flachen Flächen sammelt sich bei Regen ein glänzender Wasserfilm.

| Vorher | Nachher |
|---|---|
| ![Waldrand zuvor](review/feld_wald18_vorher.webp) | ![Waldrand mit Wurzeln und Sträuchern](review/feld_wald18_nachher.webp) |
| ![Holzlager zuvor](review/feld_wald54_vorher.webp) | ![Holzlager, Fichten und Gestein](review/feld_wald54_nachher.webp) |

## Gefechtsverlauf

Wiederholte sichtbare Treffer an derselben Stelle erzeugen bodennahen Dunst. Regen dämpft ihn. Bei verlorenem Sichtkontakt verschwindet er, nach dem letzten Treffer löst er sich innerhalb von sechs Spielsekunden auf. Bis zu sechs Abschnitte können gleichzeitig aufwirbeln. Größere Explosionen an Land legen Gras um. Die letzten 32 Brandspuren verblassen innerhalb von 38 Spielsekunden. Diese Effekte bleiben lokal und beeinflussen weder Sichtweite noch Wegfindung.

| Vorher | Nachher |
|---|---|
| ![Übersicht zuvor](review/feld_schlacht_vorher.webp) | ![Übersicht mit Spielerfarben und Staub](review/feld_schlacht_nachher.webp) |
| ![Front zuvor](review/feld_front_vorher.webp) | ![Front mit Dunst bei anhaltenden Treffern](review/feld_front_nachher.webp) |

![Weitere Salve bei Dämmerung mit kurzen Leuchtspuren](review/feld_abend_nachher.webp)

## Messung und Grenzen

Godot 4.7.2, Vulkan Forward+, AMD Radeon PRO, 1920 × 1009, Standardkarte mit Seed 41. Die Kamera schaut während der Messung aus 59 Metern auf die Szene. Für das Fernmodell werden die Ausrüstungsteile an dieselben Knochen gebunden und mit einer gemeinsamen Oberfläche gezeichnet. Die Nahansicht verwendet die einzelnen Materialien. Zwei Umschaltabstände von 26 und 30 Metern verhindern Flackern an der Grenze.

| Durchlauf | Median pro Bild | 95. Perzentil | FPS aus dem Median | Zeichenaufrufe im letzten Messbild |
|---|---:|---:|---:|---:|
| e14e498, erster Lauf | 57,13 ms | 79,52 ms | 17,5 | 4.996 |
| Überarbeitung, erster Lauf mit allen Effekten | 49,35 ms | 64,81 ms | 20,3 | 2.344 |
| e14e498, Kontrolllauf | 45,85 ms | 57,56 ms | 21,8 | 5.018 |
| Überarbeitung, Kontrolllauf | 44,23 ms | 58,32 ms | 22,6 | 2.345 |

Nach 32 Aufwärmbildern wurden 120 Bildzeiten gemessen. Die Zeichenaufrufe sinken in beiden Vergleichen um rund 53 Prozent. Die Bildzeiten streuen deutlich. Das 95. Perzentil fällt im zweiten Vergleich sogar etwas höher aus. KI, Befehlsverarbeitung und Wegfindung sind in dieser Grafikprobe ausgeschaltet. Die Werte erlauben keine verlässliche Vorhersage für eine laufende Partie.

## Nachstellen

Unter Windows startet das vorhandene Hilfsskript Godot stumm auf einem unsichtbaren Desktop. Die Aufnahmen landen unter `.godot/feld_*.png`.

```powershell
./tools/godot_still.ps1 -Skript res://tools/battlefield_smoke.gd -Argumente "--bild --seed=41 --prefix=feld_" -Sekunden 210
```

Die Grafikprobe prüft den Detailwechsel, verdeckte Treffer, Lufttreffer, das Abklingen, die Obergrenze für Brandspuren und den Zufallszustand der Simulation. Die Landschaftsprobe prüft den Wechsel zwischen allen zehn Biomen und die Zuordnung der Bodenmaske. Der Engstellentest legt seine künstlichen Mauern auf beide Wegenetze. Die Gruppe muss vollständig ankommen.

```text
godot --headless --audio-driver Dummy --fixed-fps 30 --script res://tools/landscape_smoke.gd -- --seed=41
godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --autostart --map=41 --noevents
```

Weitere Prüfungen umfassten den Modellkatalog, Gebäudeeinstürze und Fahrzeuge aller drei Parteien, die Kampagnenumgebung in c3 und das Wetter in c4. Die Vulkan-Grafikprobe lief ohne Fehler im Protokoll. Beim Testen ohne Grafikfenster meldete Godot in einzelnen Läufen fehlende Materialien oder Schriftdaten und beim Beenden noch belegte Ressourcen. Die betreffenden Prüfschritte waren erfolgreich.
