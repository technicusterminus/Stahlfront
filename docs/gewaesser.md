# Strömung, Bugwellen und Wassersäulen

Diese sechs Aufnahmen stammen aus Stahlfront in Godot 4.7.2. Links ist jeweils die [vorherige Version](https://github.com/technicusterminus/Stahlfront/commit/1fce592bd2ae01a10d2c1a3b46d0d3ae715d7700) zu sehen. Für jedes Paar gelten derselbe Startpunkt, Seed 41, dieselben Fahrbefehle und dieselbe Kameraführung bei trockenem Wetter. Die Kamera folgt den Booten, die mit der Strömung etwas weiter kommen. Jeder Clip zeigt 3,6 Sekunden in Echtzeit mit 20 Bildern pro Sekunde.

## Rote Allianz auf Zwei Furten

Das Kanonenboot fährt mit der Strömung. Das Wasser bewegt sich in der Flussmitte schneller als am Ufer. Die Bugwellen laufen seitlich auseinander, die Schraube hinterlässt eine Spur aus Schaum.

| Vorher | Nachher |
| --- | --- |
| ![Fahrt mit einzelnen Ringen hinter dem Heck](review/see_river_vorher.webp) | ![Kanonenboot mit Bugwelle und abtreibendem Kielwasser](review/see_river_nachher.webp) |
| ![Kanonenboot nach 2,2 Sekunden](review/see_river_vorher.png) | ![Drei Schaumspuren hinter dem Kanonenboot nach 2,2 Sekunden](review/see_river_nachher.png) |

## Westbund auf dem Binnensee

Die Korvette dreht während der Fahrt bei. Am Heck ist der neue Kurs schon zu erkennen, weiter hinten zeichnet der Schaum noch den alten nach. Die Spur wird bis zu 5,4 Sekunden von der lokalen Strömung versetzt. Der Rumpf hebt und neigt sich mit den Wellen. Ein langer Rumpf überspannt die kurzen Kämme und liegt dadurch ruhiger im Wasser.

| Vorher | Nachher |
| --- | --- |
| ![Kurvenfahrt mit punktuellen Heckringen](review/see_wake_vorher.webp) | ![Die Spur bleibt an der gefahrenen Kurve zurück](review/see_wake_nachher.webp) |
| ![Korvette nach 2,2 Sekunden](review/see_wake_vorher.png) | ![Gebogene Spur und Gischt am Bug nach 2,2 Sekunden](review/see_wake_nachher.png) |

## Einschlag neben der Fregatte der Schattenfront

Für den Vergleich löst das Testskript nach 0,35 Sekunden an derselben Stelle auf dem Binnensee einen Einschlag der Stärke 1,7 aus. Die Fontäne bricht in einzelne Fächer und Tropfen auf. Die Druckwelle zieht weiter nach außen, während die Gischt zurückfällt. Torpedos erzeugen den Effekt an der Wasserlinie. Die Schadensberechnung bleibt gleich.

| Vorher | Nachher |
| --- | --- |
| ![Bisherige Partikel beim Einschlag](review/see_impact_vorher.webp) | ![Aufstieg und Zusammenfallen der Wassersäule](review/see_impact_nachher.webp) |
| ![Alter Effekt 0,75 Sekunden nach dem Einschlag](review/see_impact_vorher.png) | ![Wassersäule und Wellenring 0,75 Sekunden nach dem Einschlag](review/see_impact_nachher.png) |

## Wie die Strömung die Fahrt beeinflusst

Stahlfront berechnet beim Kartenstart auf einem 2-Meter-Raster eine mittlere Oberflächenströmung aus Gewässerverlauf, Tiefe und Uferabstand. Die Karten haben einen einheitlichen Wasserspiegel. Die Fließrichtung folgt daher dem jeweiligen Kartenverlauf. Auf Seen überwiegt eine schwache Winddrift. Pegeländerungen und Rückstau sind in diesem Modell nicht enthalten.

Der Einfluss auf die Fahrt in Längsrichtung ist auf 16 % begrenzt. Gegen Querströmung steuern Schiffe teilweise selbst. Bei einem Stopp halten sie ihre Position. Getauchte und unsichtbare Schiffe erzeugen keine neuen Spuren. Die Darstellung von Schaum, Tropfen und Wellen folgt der Spieluhr und pausiert mit ihr.

Bei gleicher Vorgabe von 8 m/s legte die Westbund-Korvette in 1,1 Sekunden folgende Strecken zurück.

| Karte | Mit der Strömung | Gegen die Strömung |
| --- | ---: | ---: |
| Zwei Furten | 10,21 m | 7,39 m |
| Binnensee | 8,96 m | 8,64 m |

## Prüfungen

- `tools/naval_check.gd` mit `--seed=41 --map=57 --verify-motion` und `--seed=41 --map=59 --verify-motion` fährt alle 14 Schiffstypen in beiden Richtungen über die Messstrecke. Auf Zwei Furten beträgt die Strömung mittig 1,55 m/s und am zweiten Messpunkt 9,4 m seitlich davon 1,04 m/s.
- Mit Grafik prüft derselbe Test Kurvenfahrt, Stopp, Tarnung, Pause, den Torpedotreffer, die Ausbreitung der Druckwelle und das Abklingen der Effekte. Der Belastungstest erzeugt 800 Spurpunkte und 40 Einschläge und prüft die Obergrenzen und die Freigabe.
- Auf Vier Winde (50, Seed 5001) und Rosendorn (51, Seed 5103) prüft der Test die Richtung vor und nach den vier Kanalbiegungen. Auf Mangrovenküste (42, Seed 9211) und Uferkanal (13, Seed 1111) kontrolliert er den Verlauf durch alle drei Abschnitte des Kanals.
- Weitere Prüfungen der Strömungsfelder einschließlich trockener Zellen laufen auf Windungen (5, Seed 1037), Seenplatte (9, Seed 1074), Goldbucht (41, Seed 41), Atoll der Gezeiten (44, Seed 4701), Zweistromland (46, Seed 4801), Wolfsfjord (48, Seed 4903) und Smaragddelta (52, Seed 5505).
- `tools/naval_views.gd` mit `--seed=41 --map=57` bzw. `--seed=41 --map=59` erzeugt die Vergleichsbilder bei 20 Bildern pro Sekunde. Die Aufnahmen liefen stumm auf einem getrennten Desktop ohne Mausfang.
