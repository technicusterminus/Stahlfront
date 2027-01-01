# Übergabe an Codex: Ruckler beim Aufstellen von Gebäuden

Stand: 2027-01-02. Gemessen in einer KI-Partie ohne Fenster (`tools/frame_spikes.gd`, Karte 41, Westbund gegen Rot).

## Befund
- `Building.setup` baut das Modell bei jedem Aufstellen neu: Westbund-Zentrale 369 ms, danach je nach Typ 35 bis 120 ms. Davon entfallen auf `Models.build_building` 20 bis 60 ms und auf das Baugerüst 1 bis 25 ms (Zentrale: 246 und 25 ms). Die Platzsuche der KI (`_find_site`) ist unter 20 ms.
- Einzelne Spieltakte dauern 600 bis 840 ms (bei normaler Geschwindigkeit, z. B. Spielzeit 86 s, 37 Einheiten). Die Takt-Abschnitte in `game.gd` und alle KI-Schritte liegen dabei unter 40 ms, die Ursache liegt in einem Einheiten- oder Gebäudeknoten oder einem Ereignis zu dem Zeitpunkt. Das Bild lässt sich mit `frame_spikes.gd` reproduzieren, die Ursache ist noch offen. Der Godot-Profiler braucht ein sichtbares Fenster.
- Die Angriffswellen der KI sind es nicht: Staffeln der Wegberechnung änderte die Spitze nicht.

## Warum Kopieren nicht geht
Das Ergebnis von `build_building` enthält Verweise auf Knoten im Baum: Turm, Drehteil, Signallampe, Arm (Fabrik) und den `building_motion`-Knoten mit Laufzeitzustand, dazu Begleiter und Rauchpunkte. `Node.duplicate()` kopiert nur exportierte Eigenschaften. Die Verweise und Zustände würden brechen oder zwischen Gebäuden geteilt.

## Versuch, der nichts brachte
Alle Gebäudemodelle der Partei beim Laden einmal bauen und wieder freigeben: keine Verbesserung der Spitzen und Fehler „Parameter material is null".

## Vorschlag
Die Modelle vor dem Spielstart dauerhaft bauen (z. B. beim Laden, je Typ einmal pro Partei und Farbe, unsichtbar) und beim Aufstellen das fertige Gerüst wiederverwenden, statt es neu zu erzeugen. Dann muss nur die Zuordnung der Verweise stimmen, nicht das Kopieren.

Prüfen mit `tools/frame_spikes.gd`: `--script res://tools/frame_spikes.gd -- --demo --enemies=1 --map=41 --faction=west --aiseed=41 --seed=41 --speed=4 --quit=200 --noevents`. Die Ausgabe `LANGES BILD` nennt Spielzeit und Bestand.
