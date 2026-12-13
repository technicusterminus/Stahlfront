# Große Gefechte mit 200 und 400 Soldaten

![Erster Kontakt von 400 Einheiten auf der Standardkarte](review/grossKontakt_kontakt.webp)

Der Westbund und die Schattenfront laufen auf die Rote Allianz zu. Der Test beginnt mit 400 Einheiten. Nach 150 Physikschritten oder 2,5 Spielsekunden sind in beiden Durchläufen 320 Einheiten übrig. Die Einheiten wählen ihre Ziele selbst. Im Test gibt es keine Basiswirtschaft und keine strategische KI. Die Szene dient der Funktionsprüfung bei hoher Last.

## Grafik

| Vorher, Stand 5e3ec6d | Nachher |
|---|---|
| ![400 Soldaten vor der Vereinfachung](review/grossAlt_400.webp) | ![400 Soldaten mit vereinfachter Fernansicht](review/grossTakt_400.webp) |

Beim Herauszoomen werden Punkte innerhalb desselben Ausrüstungsteils zusammengefasst. Materialgrenzen und die Zuordnung zu den Knochen bleiben erhalten. Die Fernansicht aktualisiert die Atembewegung in größeren Zeitabständen. Beim Gehen und in der Nahansicht laufen die Animationen im üblichen Takt. Der Test prüft beide Wechsel.

| Figuren | Stand | Median pro Bild | 95. Perzentil | FPS aus Median | Primitive im letzten Messbild |
|---:|---|---:|---:|---:|---:|
| 200 | Vorher | 84,99 ms | 111,32 ms | 11,8 | 17,83 Mio. |
| 200 | Nachher | 51,96 ms | 78,38 ms | 19,2 | 5,67 Mio. |
| 200 | Kontrolle nachher | 70,87 ms | 96,41 ms | 14,1 | 5,64 Mio. |
| 400 | Vorher | 110,86 ms | 148,67 ms | 9,0 | 30,45 Mio. |
| 400 | Nachher | 90,51 ms | 134,46 ms | 11,0 | 7,52 Mio. |
| 400 | Kontrolle nachher | 71,07 ms | 103,09 ms | 14,1 | 7,51 Mio. |

Gemessen unter Windows mit Godot 4.7.2, Vulkan Forward+, AMD Radeon PRO, 1920 × 1009. Bei gleicher Kamera und festem Effektablauf werden nach 26 Aufwärmbildern 80 Bilder ausgewertet. Der Zähler für Primitive umfasst auch Umgebung und Schatten. Die zeitgesteuerten Partikeleffekte können sich von Bild zu Bild unterscheiden. Die Messwerte schwanken mit der Auslastung des Rechners. Auch mit den Änderungen bleiben 400 Figuren eine hohe Last.

## Simulation

Die separate Messung ohne Grafik ruft für 90 Schritte mit je 1/60 Sekunde die Bewegungslogik und die Zielsuche auf. Pro Schritt sucht ein Fünfzehntel der Einheiten ein Ziel. Die Zeiten sind Mittelwerte und umfassen auch den Neuaufbau des räumlichen Index beziehungsweise das Sammeln der Kontrolldaten. Die Grafikmessung oben verwendet animierte Figuren an festen Positionen. Die FPS gelten deshalb nur für die inszenierte Szene.

| Soldaten | Marsch vorher | Marsch nachher | Zielsuche vorher | Zielsuche nachher | Prüfsumme beider Stände |
|---:|---:|---:|---:|---:|---:|
| 200 | 18,42 ms | 12,91 ms | 6,10 ms | 3,26 ms | 2709666930 |
| 400 | 33,89 ms | 28,36 ms | 16,69 ms | 10,53 ms | 441962923 |

Ein früher Abstandstest sortiert Nachbarn aus, die sich nicht berühren können. Die Zielsuche prüft Bündnisse einmal je Spieler und Anfrage. Die Reihenfolge der Kandidaten bleibt erhalten. Die Prüfsumme erfasst Position und Besitzer der gefundenen Ziele sowie Endpositionen und Befehlszustände. Sie stimmt für beide Gruppengrößen mit dem Ausgangsstand überein.

## Kontrolle mit den neuen Transportern

Nach dem Zusammenführen mit dem Transporter-Commit fc9afb9 erreichte dieselbe Grafikprobe 19,2 FPS mit 200 und 14,1 FPS mit 400 Soldaten. Die Simulation brauchte für Marsch und Zielsuche zusammen 19,43 bzw. 45,02 ms pro Schritt. Beide Prüfsummen blieben gleich. Die Transporter wurden separat getestet. Ein- und Aussteigen, der Wechsel ans andere Ufer und das Wiederherstellen eines Spielstands mit Passagieren funktionierten.

## Tests wiederholen

Unter Windows führt das Hilfsskript die Vulkan-Proben stumm auf einem unsichtbaren Desktop aus. Die Bilder liegen anschließend unter `.godot/gross_*.png`.

```powershell
./tools/godot_still.ps1 -Skript res://tools/large_battle_smoke.gd -Argumente "--bild --prefix=gross_ --seed=41" -Sekunden 320
./tools/godot_still.ps1 -Skript res://tools/large_battle_smoke.gd -Argumente "--bild --prefix=gross_ --seed=41 --live" -Sekunden 320
```

Für die Simulationsmessung ohne Grafik und das kurze Gefecht gibt es zwei Varianten.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script res://tools/large_battle_smoke.gd -- --seed=41 --live
```

Auch die Tests für Engstellen, Wiederholungen, den Modellkatalog und die bisherige 96er-Szene bestanden. In einzelnen Läufen ohne Grafikfenster meldete Godot fehlende Material- oder Schriftdaten und beim Beenden noch belegte Ressourcen. Die Vulkan-Proben liefen ohne solche Meldungen.
