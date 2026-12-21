# Truppsanitäter, Feuerschutz und Panzerdeckung

## Verwundete versorgen

Bilde beim Westbund und bei der Roten Allianz einen **Truppsanitäter** in der Kaserne aus, bei der Schattenfront im Ausbildungslager. Die Ausbildung eines einzelnen Sanitäters kostet 300 und dauert sieben Sekunden. Im freien Gefecht zieht die KI ab Sekunde 90 einen Sanitäter je sechs Kampfinfanteristen in Betracht.

Halte den Sanitäter höchstens fünf Meter vom Verwundeten entfernt an. Beide müssen drei Sekunden lang ohne eigenen Schuss oder Treffer bleiben. Der Sanitäter kniet sich hin und ein grünes Plus zeigt die Behandlung an. Alle halbe Sekunde erhält der Patient drei Prozent seiner maximalen Lebenspunkte zurück. Der Sanitäter läuft niemandem hinterher.

Vorrang hat der erreichbare eigene Fußsoldat mit dem niedrigsten Anteil verbleibender Lebenspunkte. Zwei Sanitäter teilen die Patienten unter sich auf. Wände, Niederhaltung und der Aufenthalt in Fahrzeugen oder Gebäuden schließen die Behandlung aus.

| Westbund vor der Änderung | Westbund mit Truppsanitäter |
| --- | --- |
| ![Verwundeter und Schütze](review/sanitaet_vorher.png) | ![Behandlung hinter dem Panzer](review/sanitaet_nachher.png) |

## Kameraden decken

Wenn ein Soldat niedergehalten wird oder Deckung sucht, nimmt der nächste freie Schütze innerhalb von acht Metern den Angreifer ins Visier, sofern er ihn bekämpfen kann. Seine Waffe behält ihre normale Feuerrate und Reichweite. Marschbefehle und direkte Angriffsziele haben Vorrang.

## Hinter Panzern vorrücken

Wähle Panzer und bewaffnete Infanterie gemeinsam aus, drücke **A** und klicke auf den Boden. Die Panzer fahren zuerst los. Die Infanterie folgt mit bis zu zwei Sekunden Abstand im gemeinsamen Marschtempo. Sanitäter bekommen die letzten Plätze. Bei angehängten Wegpunkten entfällt die zusätzliche Startverzögerung. Die Einheiten können im Kampf auseinandergehen.

Ein normaler Marsch, eine mit **Strg+F** gespeicherte Aufstellung und Gruppen mit weiteren Fahrzeugtypen behalten ihr übliches Verhalten.

Steht ein eigener Panzer in höchstens sechs Metern Entfernung in der Schusslinie, erleiden reguläre Schützen und Panzerabwehrsoldaten durch Kugeln und Gatlingfeuer vom Boden 28 Prozent weniger Schaden. Seitlich vorbei einfallendes Feuer trifft ungehindert. Der Schutz addiert sich nicht mit anderer Felddeckung.

| Rote Allianz vor der Änderung | Rote Allianz beim gemeinsamen Vormarsch |
| --- | --- |
| ![Gemischte Aufstellung](review/trupp_vorher.png) | ![Panzer führt, Sanitäter hinten](review/trupp_nachher.png) |

## So wurden die Bilder und Regeln geprüft

Die Vergleichsbilder aus Godot zeigen kontrollierte Szenen mit gleicher Kamera. Für die Aufstellung setzt `tools/squad_views.gd` die Einheiten auf ihre berechneten Zielplätze. Nach der Änderung ersetzt ein Sanitäter einen der fünf Schützen. Für die Nahaufnahme beginnt der Verwundete mit 22 Prozent seiner Lebenspunkte. Nach zwei Behandlungsschritten sind es 28 Prozent.

`tools/squad_check.gd` prüft für jede Partei separat die Ausbildung, die Zielwahl beim Feuerschutz, Treffer von vorne und von der Seite sowie die Verteilung und Grenzen der Heilung. Für den Marschtest bewegen sich die Einheiten über zwölf simulierte Sekunden. Der Test prüft nach drei Sekunden die Führung des Panzers und am Ende die Ankunft der Gruppe.
