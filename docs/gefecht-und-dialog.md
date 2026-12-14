# Gefecht und Dialog

## Fraktionsgefechte

Für Nachschub gilt die Ladezeit beim Eintreffen. Eine bereits begonnene Fahrt behält ihre Ladung und die Menge im Vorkommen bleibt begrenzt. Eisen, Öl und Kampagneneinsätze bekommen keine neuen Boni.

- Der Westbund lädt mit aktivem Schildrelais in 1,8 Sekunden.
- Bei der Roten Allianz bleiben zwei einsatzfähige Wachen für 1,2 Sekunden nötig.
- Die Schattenfront lädt 20 Sekunden nach dem letzten gegnerischen Treffer auf einen Sammler oder ein Lager in 1,5 Sekunden.
- Ohne Bonus dauert ein Ladevorgang 2,4 Sekunden.

Mit `tools/faction_match.gd`, 30 festen Bildern, `--aiseed=101 --speed=8 --verlauf` und den Standardstartseiten ergab sich folgender Vergleich mit dem Ausgangsstand 4477903.

| Karte | Duell | Vorher | Nachher |
|---|---|---|---|
| Goldbucht | Westbund gegen Rot | nach 15 Minuten offen | Westbund 9:38 |
| Weites Land | Westbund gegen Schattenfront | Westbund 8:58 | Westbund 8:56 |
| Südbrücke | Rot gegen Schattenfront | Schattenfront 9:04 | Schattenfront 9:28 |

Auf der Goldbucht hatte der Westbund nach 241 Sekunden vier Sammler gegen neun. Die erste Überarbeitung ohne angepasste Bauentscheidung verlor nach 10:19. Die KI berücksichtigt jetzt auch an der Küste ein zweites Lager, wenn das Budget für den laufenden Betrieb reicht. Damit waren es neun gegen neun. Die drei Einzelpartien erlauben keine Aussage über allgemeine Siegquoten. In beiden Fassungen meldete Godots Grafikplatzhalter in den langen Simulationen fehlende Materialien.

## Prüfungen

Die Goldbucht lief auf der AMD Radeon PRO Graphics bei 1920 × 1009 anfangs mit 39,8 FPS im Median. Die 95. Perzentile der Bilddauer lag bei 31,28 ms. Mit der automatischen Regelung waren es 74,2 FPS und 18,42 ms. Dabei sank die interne Auflösung der Spielwelt auf 63 % je Achse. Die Oberfläche blieb in voller Auflösung. Das Ziel von durchgehend höchstens 16,67 ms je Bild ist noch offen.

- `tools/logistics_response_smoke.gd` prüft Ladezeiten, das Ende des Bonus, Schaden am Schild, Treffer und das Zurücksetzen der Suchpause beim Befehlswechsel. Mit `--autostart --map=41 --faction=west --opponent=red` starten.
- `tools/red_loading_smoke.gd` prüft den Wachposten mit vertauschten Fraktionen.
- `tools/cine_faces_smoke.gd` mit `--mission=s1 --missionauto --cine --bild --fullfx` spielt drei Originalzeilen auf derselben Testbühne ab. Der Test prüft die gemalten Porträts im Funkfenster und die unabhängige 3D-Kamera. Die Artikulation folgt Lautstärke und Frequenzen der Aufnahme. Für diesen Test muss Godot Bilder rendern.
- `tools/opening_frames.gd` misst nach fünf Spielsekunden 30 Sekunden lang die Abstände gerenderter Bilder und wertet die letzten 20 Sekunden aus. Die Schalter für den Vergleich stehen im Skript. Mit `--fullfx` bleibt die automatische Absenkung aus.
- `tools/large_battle_smoke.gd` mit `--live --require-native --profile-steps` prüft 150 Simulationsschritte mit 400 Einheiten. Auf der AMD Radeon PRO Graphics brauchte dieser Stresstest 5,11 Sekunden für 2,5 Sekunden Spielzeit. Er lieferte nur 19 Bilder. Die automatische Grafikregelung allein reicht für diese Last nicht aus.
