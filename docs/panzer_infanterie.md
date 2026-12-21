# Panzer und Infanterie im direkten Vergleich

Alle neun Bildpaare stammen aus Stahlfront. Die linke Spalte zeigt den [Ausgangsstand 49e2abd](https://github.com/technicusterminus/Stahlfront/commit/49e2abd81a534407bf1d83cfee9b133cbd2e014a). Kameraposition, Licht, Standort und Lebenspunkte sind pro Bildpaar gleich. Die erste Reihe zeigt jeweils den unbeschädigten Panzer, die zweite denselben Typ mit 18 % Lebenspunkten. In der dritten Reihe stehen von links nach rechts Schütze, Panzerabwehr und Sanitäter.

## Westbund

Am Falken sind die Nähte am Bug, die Laschen der seitlichen Schutzplatten und die verschraubten Radnaben besonders gut zu erkennen. Der Westbund behält seine blaugraue Lackierung. Auch die Bastion trägt die neuen Oberflächen und ein beschädigbares Laufwerk.

| Vorher | Nachher |
| --- | --- |
| ![Falke vorher](review/front_west_tank_vorher.png) | ![Falke nachher](review/front_west_tank_nachher.png) |
| ![Falke bei 18 % Lebenspunkten vorher](review/front_west_track_vorher.png) | ![Falke mit Kettenschaden bei 18 % Lebenspunkten nachher](review/front_west_track_nachher.png) |
| ![Infanterie der Fraktion Westbund vorher](review/front_west_foot_vorher.png) | ![Infanterie der Fraktion Westbund nachher](review/front_west_foot_nachher.png) |

## Rote Allianz

Beim Bären liegt eine dunklere Schmutzschicht auf den Laufrollen. Auf der Seitenansicht sieht man über den vorderen Rollen die hochgebogene, verrußte Schürze und das lose Ende der Kette. Der Drache und der Koloss nutzen dasselbe Schadenssystem.

| Vorher | Nachher |
| --- | --- |
| ![Bär vorher](review/front_red_tank_vorher.png) | ![Bär nachher](review/front_red_tank_nachher.png) |
| ![Bär bei 18 % Lebenspunkten vorher](review/front_red_track_vorher.png) | ![Bär mit Kettenschaden bei 18 % Lebenspunkten nachher](review/front_red_track_nachher.png) |
| ![Infanterie der Fraktion Rote Allianz vorher](review/front_red_foot_vorher.png) | ![Infanterie der Fraktion Rote Allianz nachher](review/front_red_foot_nachher.png) |

## Schattenfront

Der Skorpion hat eine abgesetzte Kommandantenluke, Sichtblöcke und eine seitliche Staukiste mit Haltebändern. Die neuen Aufbauten drehen sich mit dem Turm. Am Sanitäter ist gut zu sehen, wie eng der kleinere Rucksack jetzt am Körper sitzt.

| Vorher | Nachher |
| --- | --- |
| ![Skorpion vorher](review/front_shadow_tank_vorher.png) | ![Skorpion nachher](review/front_shadow_tank_nachher.png) |
| ![Skorpion bei 18 % Lebenspunkten vorher](review/front_shadow_track_vorher.png) | ![Skorpion mit Kettenschaden bei 18 % Lebenspunkten nachher](review/front_shadow_track_nachher.png) |
| ![Infanterie der Fraktion Schattenfront vorher](review/front_shadow_foot_vorher.png) | ![Infanterie der Fraktion Schattenfront nachher](review/front_shadow_foot_nachher.png) |

## Schäden im Spiel erkennen

- **Unter 50 % Lebenspunkten** weicht die Kette auf der getroffenen Seite nach außen aus. Die Schürze verformt sich und dunkelt nach. Ausschlaggebend ist die Richtung des Angreifers beim Unterschreiten der Schwelle. Ohne Richtungsangabe verwendet das Modell die rechte Seite.
- **Unter 25 %** hängt ein Stück der Kette herab. Die abgerissene Kette steht still, während die Räder und die gegenüberliegende Kette weiterlaufen. Rauch und Flammen treten am Motorraum aus.
- **Bei der Reparatur** wechselt der Panzer ab 25 % zurück zur kleinen Beule. Ab 50 % sitzt die Kette wieder gerade. Die Gebrauchsspuren des Grundmaterials bleiben sichtbar.

Der Schaden ist eine optische Rückmeldung. Fahrgeschwindigkeit, Steuerung und Kampfwerte bleiben gleich. Über den festen Gebrauchsspuren sammelt sich bei jedem Panzer [Schmutz je nach Fahrt und Wetter](fahrspuren.md). Die kleinen Schweißnähte und Halterungen sind für die Nahansicht gedacht.

## Figuren und Prüfung

Die sechs Grundmodelle für Schützen und Panzerabwehr haben neue Körperquerschnitte, schmalere Ärmelabschlüsse und eine versetzte Standpose mit leicht gebeugten Knien. Die Sanitäter nutzen das Schützenmodell und tragen eine eigene Tasche. Helm und Gesicht werden gemeinsam am Halsansatz angepasst.

[Die Bildprobe](../tools/armor_views.gd) verwendet Seed 41 und 15 Uhr im Spiel. [Der Laufwerkstest](../tools/armor_check.gd) trifft bei allen sechs Typen beide Seiten nacheinander. Er prüft die Schadensstufen und die Reparatur an den Schwellenwerten. Mit Grafik prüft er zusätzlich die Position der Kettenglieder, den Lauf beider Seiten bei Bewegung und die Schürzen. Unter Windows startet [der stumme Testlauf](../tools/godot_still.ps1) Godot auf einem eigenen Desktop mit deaktivierter Mausversetzung.

```powershell
.\tools\godot_still.ps1 -Skript res://tools/armor_check.gd -Argumente "--seed=41"
.\tools\godot_still.ps1 -Skript res://tools/armor_views.gd -Argumente "--seed=41 --bild --prefix=panzer_"
```
