# Wasser in den Spurrillen

Diese Messungen zeigen die Einführung der Spurrillen. Der [aktuelle Vergleich mit Strömung und Spritzwasser](wasserphysik.md) enthält neue Fahrversuche für alle sechs Modelle.

Zwei Falke-Panzer folgen derselben Linie auf Kreuzsee mit Seed 41 und 94 % Regenstärke. Die Aufnahmen stammen aus Godot. Links läuft die [vorherige Version](https://github.com/technicusterminus/Stahlfront/commit/795acb7d08f0cbb03826f61ee4c5e71e7c61aba2), rechts die neue. Die Kamera, die Tageszeit und die anfängliche Bodenfeuchte sind gleich. In beiden Durchläufen sind die Regentropfen vor der Kamera ausgeblendet.

## Der erste Panzer zieht zwei Furchen

Der Zeitraffer zeigt 28,8 Spielsekunden in 3,6 Sekunden. Wasser sammelt sich zwischen den Erdrändern. Wo der Untergrund mehr Wasser durchlässt, bleiben Teile des Kettenprofils sichtbar.

| Vorher | Nachher |
| --- | --- |
| ![Bisherige Kettenspuren im Regen](review/furche_rain_vorher.webp) | ![Die aufgewühlten Rillen füllen sich](review/furche_rain_nachher.webp) |
| ![Abdrücke nach 28,8 Sekunden](review/furche_rain_vorher.png) | ![Wasser zwischen den Kettenrändern nach 28,8 Sekunden](review/furche_rain_nachher.png) |

## Der zweite Panzer fährt durch das Wasser

Der zweite Falke startet mit derselben Geschwindigkeitsvorgabe von 4,2 m/s. Um die Wirkung der Furchen einzeln zu messen, erhält das Fahrwerk die Vorgabe direkt. Im normalen Spiel kommt die allgemeine Wetterbremse hinzu. Vor dem Bug steht Wasser, hinter dem Heck ist das Profil wieder zu sehen.

| Vorher | Nachher |
| --- | --- |
| ![Falke auf der alten Spur](review/furche_follow_vorher.webp) | ![Nachfolgender Falke verdrängt das Wasser](review/furche_follow_nachher.webp) |
| ![Bisherige Bodenfreiheit](review/furche_follow_vorher.png) | ![Der Panzer sitzt tiefer in der Spur](review/furche_follow_nachher.png) |

| Messung im zweiten Clip | Vorher | Nachher |
| --- | ---: | ---: |
| Strecke in 3,6 Sekunden | 15,12 m | 12,92 m |
| Niedrigstes Tempo | 4,20 m/s | 3,47 m/s |
| Größte Absenkung der Wanne | 17,6 cm | 24,4 cm |

## Fahrversuche aller drei Parteien

Im separaten Fahrtest folgt jeweils dasselbe Modell der ersten Spur. Gemessen wird drei Meter nach dem Start unter der linken Kette. Die Wartezeit zwischen den Fahrten beträgt 28,8 Spielsekunden. Die Messpunkte liegen auf verschiedenen Bahnen des Startplateaus. Dadurch variiert auch die Menge an Wasser, die der Boden hält.

| Panzer | Erste Furche | Wasser vor der zweiten Fahrt | Furche danach | Wasser danach |
| --- | ---: | ---: | ---: | ---: |
| Falke | 14,3 cm | 7,4 cm | 19,6 cm | 1,6 cm |
| Bastion | 13,5 cm | 5,5 cm | 18,7 cm | 1,2 cm |
| Bär | 14,7 cm | 5,9 cm | 20,2 cm | 1,3 cm |
| Koloss | 19,8 cm | 13,9 cm | 25,2 cm | 1,3 cm |
| Drache | 15,8 cm | 5,4 cm | 21,9 cm | 1,2 cm |
| Skorpion | 10,0 cm | 3,8 cm | 13,5 cm | 0,0 cm |

Beim Logistik-Lkw fährt nur eine Seite in der Furche. Die Karosserie neigte sich um rund 4,7 Grad. Das Tempo fiel von 4,2 auf 3,8 m/s.

## Spielregeln und Grenzen

- Der Boden unter Fahrzeugen wird alle 25 cm abgetastet. Auf befahrenen, sichtbaren Abschnitten ersetzt ein feineres Geländenetz mit 12,5 cm Abstand das bisherige Metergitter. Für die Wegfindung und die Infanteriedeckung gelten weiterhin die [Kraterhöhen](kraterphysik.md).
- Mehrere Fahrten können eine Rille bis auf 30 cm vertiefen. Trockenes Land, befestigte Straßen, Schnee und offene Wasserflächen erhalten keine neuen Schlammfurchen. Eine gerissene Kette gräbt nicht weiter.
- Wasserstand und Fahrwiderstand folgen der Spielzeit. Die hier getestete erste Fassung berechnete den Pegel an jeder Stelle einzeln. Inzwischen tauschen verbundene Pfützen und Rillen Wasser aus.
- Die Furchen können das Tempo zusätzlich um höchstens 35 % senken. Der Widerstand hängt davon ab, wie tief beide Fahrzeugseiten in der Rille und im Wasser stehen. Die Fahrphysik arbeitet unabhängig von der Kamera. Nur beobachtete Überfahrten zeichnen sichtbare Spuren.
- Der Spielstand enthält das Tiefenprofil, den aktuellen Feuchtezustand und die Zeiten der letzten Überfahrten. Seit dem Ausbau der Wasserphysik wird auch die Wassermenge je Stelle gesichert. Spielstände aus der Zeit vor den physischen Furchen behalten ihre sichtbaren Spuren.

## Tests wiederholen

```powershell
./tools/godot_still.ps1 -Skript res://tools/furrow_views.gd -Argumente "--seed=41 --prefix=furchen_" -Log "$PWD/.godot/furchen-bilder.log" -Sekunden 300 -Bildrate 20
./tools/godot_still.ps1 -Skript res://tools/furrow_check.gd -Argumente "--seed=41 --verify-motion" -Log "$PWD/.godot/furchen-test.log" -Sekunden 300 -Bildrate 60
./tools/godot_still.ps1 -Skript res://tools/scar_check.gd -Argumente "--seed=41 --autostart --noevents" -Log "$PWD/.godot/furchen-laden.log" -Sekunden 300 -Bildrate 60
```

Der Bewegungsvergleich benötigt die C++-Erweiterung. Der Fahrtest prüft auch den Wechsel zu trockenem Wetter, die Entwässerung am Hang, einseitigen Radkontakt, verdeckte Fahrten, Kachelgrenzen und die Tiefenbegrenzung. Der Speichertest lädt eine echte Spieldatei aus dem Testverzeichnis neu.
