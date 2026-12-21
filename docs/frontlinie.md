# Infanterie unter Beschuss

In dieser kontrollierten Szene erhalten drei Gruppen mit je zwölf Soldaten denselben Marschbefehl wie im Spiel. Für den Bildvergleich werden sie direkt auf ihre berechneten Plätze gesetzt. Die Wege dorthin prüft ein separater Marschtest. Die Bilder stammen aus Godot mit Seed 41 und festen 30 Bildern je Spielsekunde.

| Szene | Vorher | Nachher |
|---|---|---|
| Zielplätze | ![Gleichmäßige Reihen](review/front_alt.png) | ![Versetzte Gruppen](review/front_neu.png) |
| 16 Sekunden nach dem Treffer | ![Brandfleck](review/wrack_alt.png) | ![Brennender Panzer](review/wrack_neu.png) |

## Reaktion auf Treffer

![Die Rote Allianz unter Beschuss](review/front_rot.png)

Bei schweren Treffern werfen sich stehende Soldaten zu Boden, stützen sich auf und kommen wieder hoch. Bewegung, Ausweichen in Deckung und Gegenfeuer haben Vorrang. Verwundete beugen sich vor und entlasten beim Gehen eine Seite. Diese Animationen verändern weder Trefferpunkte noch Marschgeschwindigkeit. Bei tödlichen Explosionstreffern fliegen Tasche und Feldflasche in eigenen Bögen davon. Maximal 32 Teile bleiben gleichzeitig sichtbar.

Längere Brände sind auf zehn sichtbare Abschüsse gleichzeitig begrenzt. Das Feuer lässt nach neun Sekunden nach, endet nach 22 Sekunden und der Rauch zieht ab. Nach 27 Sekunden beginnt das Wrack im Boden zu versinken. Bei weiteren Abschüssen, Motorrädern und Schiffen gilt der bisherige kurze Ablauf. Das Zeitfenster für Deckung hinter einem zerstörten Fahrzeug bleibt bei zehn Spielsekunden.

## Prüfungen

* `tools/frontline_views.gd` mit `--fixed-fps 30` und den Spielargumenten `--seed=41 --bild --prefix=front_` prüft das Hinwerfen und Aufstehen, Schonhaltung, Bewegung, Gegenfeuer, Genesung, Ausrüstung und Ausbrennen. Die Bilder landen unter `.godot`.
* `tools/troop_orders_smoke.gd` mit `--fixed-fps 60` und `--autostart --map=41 --noevents --loose-return` prüft die Engstelle. Mit `--mission=c4 --missionauto --loose-return` geht es über die Südbrücke. Zuerst marschieren acht gemischte Einheiten in fester Formation. Nach dem Lösen kehren die vier Infanteristen in lockerer Aufstellung zurück.
