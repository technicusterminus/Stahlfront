# Was vom Gefecht bleibt

Auf der Karte Kreuzsee treffen dieselben Einschläge bei gleichem Sonnenstand und gleicher Kamera auf Zaun, Waldrand und Wiese. Die linke Spalte zeigt den Stand von [63c981f](https://github.com/technicusterminus/Stahlfront/commit/63c981f40016415d73b80534b57cbc68d081ff6d), die rechte die überarbeitete Version. Alle Bilder stammen aus Godot. Die Szenen sind für den Vergleich gezielt ausgelöst.

## Am Holzzaun

Die Latten folgen der Pfostenreihe. Eine Explosion schleudert sie vom Einschlag weg. Abgeknickte Pfähle und Splitter bleiben liegen. Auch ein schwerer Panzer kann eine Bresche durch den Zaun fahren.

| Vorher | Nachher |
| --- | --- |
| ![Einschlag vor dem alten Zaun](review/spuren_zaun_vorher.webp) | ![Die getroffenen Zaunfelder zerbrechen](review/spuren_zaun_nachher.webp) |
| ![Alter Zaun eine Minute später](review/spuren_zaun_vorher.png) | ![Bruchholz und Krater eine Minute später](review/spuren_zaun_nachher.png) |

## Am Waldrand

Bäume konnten schon zuvor umstürzen. Jetzt bestimmen Fallrichtung und Hang, wo die Krone aufschlägt. Ein brennender Wipfel folgt dem Stamm. Angesengte Bäume am Rand bleiben dunkel. Geschosse, Luftschläge, Sprengladungen und schwere Fahrzeuge können Wege freilegen.

| Vorher | Nachher |
| --- | --- |
| ![Bäume fallen im bisherigen Spiel](review/spuren_wald_vorher.webp) | ![Fall und Aufprall am Hang](review/spuren_wald_nachher.webp) |
| ![Waldrand nach einer Minute](review/spuren_wald_vorher.png) | ![Verkohlte Baumkronen und freier Durchgang](review/spuren_wald_nachher.png) |

## Vor der Ölpumpe

Zwei unterschiedlich starke Explosionen reißen den Boden auf. Rechts brennt die Wiese. Die zweite Bildreihe zeigt den Ort über eine Spielminute später, nachdem sich der Rauch verzogen hat.

| Vorher | Nachher |
| --- | --- |
| ![Die bisherige Trefferfolge](review/spuren_feld_vorher.webp) | ![Dieselbe Trefferfolge mit aufgerissener Erde](review/spuren_feld_nachher.webp) |
| ![Die Wiese ist wieder grün](review/spuren_feld_vorher.png) | ![Die beiden Trichter und der Brandfleck bleiben](review/spuren_feld_nachher.png) |

## Ein Brand ohne Einschlag

Dieselbe Stelle in der neuen Version vor dem Feuer, beim Brand und nach dem Erlöschen. Hier fehlen die aufgeworfenen Erdwälle eines Explosionstrichters.

| Vor dem Feuer | Während des Brands | Eine Minute später |
| --- | --- | --- |
| ![Unversehrte Wiese](review/spuren_brand_start.png) | ![Vier Brandherde](review/spuren_brand_feuer.png) | ![Asche und verbrannter Bewuchs](review/spuren_brand_ende.png) |

## Auswirkungen auf die Partie

- Das sichtbare Geländeraster senkt sich im Zentrum um bis zu 30 cm und hebt sich am Rand um bis zu 14 cm. Die Fahrhöhe, Bauplätze und Deckungswerte bleiben unverändert. Gefällte Bäume geben wie bisher ihre Rasterzelle für die Wegfindung frei.
- Die Darstellung von Kratern, Brandspuren und Zaunbruch hängt von der Sicht beim Treffer ab. Dadurch verraten diese Effekte keine Gefechte im Kriegsnebel. Das Freimachen von Wegen durch umstürzende Bäume erfolgt für alle Teilnehmer gleich.
- Druckwellen und Rauch klingen ab. Die bleibenden Bodenschäden teilen sich pro Partie eine Textur mit höchstens 1024 × 1024 Bildpunkten. Spätere Treffer verdrängen keine älteren Spuren. Auf einer neuen Karte beginnt die Fläche wieder unbeschädigt.
- Spielstände enthalten die Bodenkarte, Fallrichtungen, verkohlte Baumzellen und zerstörte Zaunabschnitte. Beim Laden stehen abgebrochene Pfosten und liegende Bäume bereits an ihrer Endposition. Alte Spielstände bekommen für bereits gefällte Bäume eine feste Richtung aus der Rasterzelle.

## Nachstellen

Die Aufnahmen verwenden Seed 41 und 20 Bilder pro Sekunde. Die animierten Sequenzen umfassen je 64 Bilder. Die Standbilder entstehen nach weiteren 60 Spielsekunden. Der Test für Spielstände schreibt ausschließlich in den Projektcache.

```powershell
./tools/godot_still.ps1 -Skript res://tools/scar_views.gd -Argumente "--seed=41 --prefix=spuren_" -Log "$PWD/.godot/spuren.log" -Sekunden 300 -Bildrate 20
./tools/godot_still.ps1 -Skript res://tools/scar_check.gd -Argumente "--autostart --seed=41 --noevents" -Log "$PWD/.godot/spuren-test.log" -Sekunden 300 -Bildrate 30
```

Der zweite Lauf prüft unter anderem die Fallrichtung im gerenderten Modell, die begehbare Baumzelle, Treffer am Kartenrand, Luft- und Wassertreffer sowie einen Zaun unter einem Panzer. Nach 64 weiteren Einschlägen und einem Zeitsprung um 100 Sekunden vergleicht er die Bodenkarte vor und nach dem Speichern bytegenau. Der Test prüft außerdem das ältere Speicherformat ohne die zusätzlichen Felder.
