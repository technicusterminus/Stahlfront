# Wenn ein Trupp unter Beschuss gerät

## Westbund · Verwundete bergen

| Vorher | Nachher |
| --- | --- |
| ![Der Schütze bleibt im Feuer](review/bergung_vorher.png) | ![Ein Sanitäter zieht den Verwundeten hinter die Wanne](review/bergung_nachher.png) |

Hat ein ungeschützter Schütze oder Panzerabwehrsoldat nach einem Gewehr- oder Gatlingtreffer vom Boden höchstens 35 Prozent Lebenspunkte, kann ein Kamerad helfen. Ein Sanitäter im Umkreis von 3,5 Metern hat Vorrang vor einem freien Schützen. Beide Soldaten müssen stehen und auf Befehle warten oder Wache halten.

Der Helfer braucht einen freien Weg zu einer geschützten Position in höchstens fünf Metern Entfernung. Deckung bieten eigene Panzer, Wracks, Mauern und besetzbare Häuser entlang der Schusslinie. Der Helfer steckt die Waffe weg, greift den Verwundeten und zieht ihn rückwärts. Beide bleiben angreifbar. In Deckung verfolgen sie drei Sekunden lang keine Gegner außerhalb der Waffenreichweite. Ein Sanitäter kann anschließend nach den [üblichen Regeln](trupphilfe.md) behandeln.

Ein neuer Marsch- oder Angriffsbefehl oder Stopp beendet die Bergung. Auch wenn der Helfer niedergehalten wird, der Weg versperrt ist oder die Deckung verschwindet, lassen die Soldaten los.

## Rote Allianz · Den Panzer verlassen

| Vorher | Nachher |
| --- | --- |
| ![Wrack ohne Besatzung](review/ausstieg_vorher.png) | ![Zwei Besatzungsmitglieder fliehen zu den Seiten](review/ausstieg_nachher.png) |

Bei der Zerstörung eines sichtbaren Kampfpanzers können bis zu zwei unbewaffnete Besatzungsmitglieder zeitversetzt abspringen. Sie landen neben den Ketten, laufen geduckt vom Wrack weg und suchen Schutz. Voraussetzung ist ein begehbarer Fluchtweg. Die Darstellung ist auf zehn Personen gleichzeitig und 90 Meter Kameraabstand begrenzt. Sie geben keine Sicht, übertragen keine Erfahrung und zählen weder als Ziele noch für die Siegbedingungen.

## Schattenfront · Auf die Druckwelle reagieren

| Vorher | Nachher |
| --- | --- |
| ![Die Gruppe bleibt aufrecht](review/druckwelle_vorher.png) | ![Zwei Soldaten werfen sich hin, zwei ducken sich](review/druckwelle_nachher.png) |

Bei größeren Explosionen reagieren reguläre Infanteristen auch ohne direkten Treffer. Je nach Entfernung und Bewegung werfen sie sich hin, schützen den Kopf oder laufen geduckt weiter. Feuer und Befehle haben Vorrang. Die Reaktion verursacht keinen zusätzlichen Schaden und gibt keinen Rüstungsbonus.

![Schutzreaktionen und Ausstieg aus der Übersichtskamera](review/gefechtsuebersicht.png)

## Prüfungen

Alle drei Abläufe gelten für alle Parteien. Die Bilder stammen aus kontrollierten Godot-Szenen mit gleicher Kamera und gleichen Auslösezeitpunkten. Die Anordnung der Partikel und Trümmer kann variieren. Grundlage für die Vorher-Aufnahmen war der Stand `267eb18`.

- `tools/rescue_views.gd` prüft die Haltungen in der Nahaufnahme und Übersicht sowie den Ausstieg und das Entfernen der Besatzungen.
- `tools/rescue_check.gd` simuliert bei allen Parteien Treffer, Bergung, Folgetreffer, Abbruch durch Befehle, Verlust der Deckung und Ausfall des Helfers. Auf der Teststrecke verursacht der nächste Gewehrtreffer nach der Bergung 7,2 statt 10 Schadenspunkte.
- Die Szenen prüfen konkrete Regeln. Für eine Aussage über Siegquoten braucht es längere Gefechte mit wechselnden Startseiten.
