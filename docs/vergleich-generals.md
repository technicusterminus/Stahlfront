# Stahlfront im Vergleich mit Command & Conquer Generäle

Vergleichsmaßstab ist das ursprüngliche PC-Spiel. Das Handbuch von Electronic Arts beschreibt unter anderem die drei Parteien, Kontrollgruppen, Wegpunkte, Formationen, das Speichern im laufenden Einzelspielergefecht, Teams und Wiederholungen. Seine Beschreibung des damaligen Mehrspielers belegt den Funktionsumfang der Originalfassung. [Originalhandbuch](https://files.cncnz.com/generals/Command_and_Conquer_-_Generals_-_UK_Manual_-_PC.pdf)

| Priorität | Disziplin | Einordnung und nächster Nachweis |
|---|---|---|
| 1 | Kampagne und Bedienung | Stahlfront erzählt 21 zusammenhängende Kapitel. Der Ausbau von elf Kapiteln bringt mehr Entscheidungen. Zu prüfen sind die Verständlichkeit beim ersten Spielen, die Abwechslung der Basisaufbauten und das Fortsetzen einer unterbrochenen Mission. Generäle bietet Spielstände während der Mission. |
| 2 | Gefechte und Balance | Stahlfront hat drei unterschiedliche Eröffnungen, Land-, Luft- und Seestreitkräfte, Gelände und Wetter. Ausschlaggebend ist, ob jede Partei auf Druck reagieren und verlorene Produktion wieder aufbauen kann. KI-Duelle mit vertauschten Startorten liefern reproduzierbare Hinweise. Ein Vergleich der Balance beider Spiele braucht auch Partien zwischen Menschen. |
| 3 | Mehrspieler | Stahlfront unterstützt zwei bis vier LAN-Plätze, KI-Gegner, Nachrichten während der Partie und Mehrspieler-Wiederholungen. Beim gemeinsamen Spiel in festen Teams führt Generäle. Ein Teamspiel braucht gemeinsame Sicht, korrekte Zielauswahl und eine gemeinsame Siegbedingung. |
| 4 | Lesbarkeit, Helden, Filme und Musik | Stahlfront hat fraktionseigene Oberflächen und Musik, Tag und Nacht, sowie drei spielbare Helden. Für die Helden fehlen eigene Modelle. Ob man Helden, Ziele und Gefahren auf normaler Zoomstufe schneller erkennt und Funksprüche auch mitten im Gefecht besser versteht, muss ein direkter Bild- und Hörvergleich zeigen. |
| 5 | Umfang und Grundspiel | 43 Gefechtskarten, Schiffe, Basisbau, Forschung und Generalsfähigkeiten geben Stahlfront viel Spielraum. Für den Vergleich zählt auch, wie häufig besondere Mechaniken in einer gewöhnlichen Partie tatsächlich eine Entscheidung verändern. |

## Was sich im Spiel geändert hat

- Das Missionsfenster zeigt offene Ziele und den Fortschritt beim Aufstellen einer Armee, bei Geldzielen und zeitgebundenen Aufträgen. Bereits erledigte Ziele haben einen eigenen aufklappbaren Verlauf. Die Uhr am Lazarett in Westbund-Kapitel 5 läuft ab dem auslösenden Ereignis.
- Bei den elf ausgebauten Kapiteln endet die Basisverteidigung mit dem letzten ausgeschalteten Angreifer. Zwischen den Wellen zeigt das Spiel die Ankunft der nächsten Gruppe an. Nach deren Eintreffen stehen die Überlebenden im Zieltext und ein Gegner ist auf der Karte markiert.
- Im LAN erreicht eine Nachricht mit Enter alle menschlichen Teilnehmer. Taktikbefehle und Kameradrehung sind beim Tippen gesperrt. Im Test mit vier Godot-Prozessen konnte jeder Teilnehmer alle vier Nachrichten im Verlauf lesen. Bei Takt 120 meldeten alle dieselbe Prüfsumme.
- Beim tatsächlichen Abschuss einer Superwaffe und bei der Ankündigung der Basisverteidigung setzt die Gefechtsmusik der eigenen Fraktion ein. Gesprochener Missionsfunk senkt die laufende Musik um 7 dB ab. Nach der Stimme kehrt der Musikpegel zurück. Der Audiotest prüft Abschuss, Absenkung und Rückkehr für jede Fraktion. Die Stücke verwenden die bisherigen Aufnahmen.

## Tests wiederholen

### Kampagnenergebnisse

Alle elf Durchläufe erreichten die Siegmeldung. Angegeben ist die Spielzeit beim letzten Pflichtziel. Die Kämpfe liefen mit verwundbaren Hauptfiguren und den regulären Einheitenwerten der Mission. Ein menschlicher Erstspieler wird für Orientierung und Befehle andere Zeiten brauchen.

| Rote Allianz | Letztes Ziel | Schattenfront | Letztes Ziel |
|---|---:|---|---:|
| R4 · Der lange Marsch | 10:08 | S1 · Was übrig blieb | 6:58 |
| R5 · Die Frequenz | 11:50 | S2 · Das Pochen | 7:42 |
| R6 · Die Nacht von Aurelia | 11:08 | S3 · Der Pass | 8:07 |
| R7 · Der Schlaf | 9:20 | S4 · Die Werkstatt | 10:03 |
| | | S5 · Die Wahrheit unter den Füßen | 11:25 |
| | | S6 · Die Nacht von Aurelia | 10:16 |
| | | S7 · Das Feuer | 8:07 |

In S6 erreichte Asha den Tunnel bei 7:20. Zuvor sprang der Auftrag bei 7:34 zur Kreuzung, während die Patrouille noch kämpfte. Bei 7:45 fiel Asha. Jetzt hält der Auftrag die Eskorte am Ausgang, markiert die Patrouille und wartet auf den Ausgang des Gefechts. Der Testspieler räumte den Ausgang bei 7:46. Die gleiche Regel sichert danach den Übergang von der Kreuzung zur Kuppel.

### Testbedingungen

Die Feldtests verwenden Godot 4.7.2 und 30 feste Bilder pro Sekunde. Der Kampagnentest startet über die normale Missionsauswahl mit vorgegebener Kapitelkennung. Der Testspieler baut und bezahlt seine Armee, gibt Gruppenbefehle und eskortiert die benannten Figuren. Schaden und Wege werden regulär simuliert. `--missionexit` hält den persönlichen Kampagnenfortschritt aus dem Test heraus. Die historische Tabelle der wesentlich kürzeren Kapitel beschreibt die frühere Fassung. [Früherer Spielbericht](kampagnen-spieltest.md)

```powershell
$kapitel = 'r4','r5','r6','r7','s1','s2','s3','s4','s5','s6','s7'
foreach ($id in $kapitel) {
    godot --headless --fixed-fps 30 --script res://tools/campaign_field_test.gd -- "--mission=$id" --missionauto --missionexit --speed=4
    if ($LASTEXITCODE -ne 0) { throw "Kapitel $id fehlgeschlagen" }
}
```

Für die Gefechte gelten KI-Schwierigkeit Mittel, KI-Seed 41 und 15 Minuten Spielzeit oder eine frühere Entscheidung. Jede Paarung spielt in derselben Reihenfolge einmal mit und einmal ohne `--swap-starts`. Ein offenes Gefecht zum Zeitlimit hat keinen Sieger. Ein Seed erlaubt eine Gegenprobe auf der Karte, aber keine allgemeine Siegwahrscheinlichkeit.

```powershell
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=bridge --faction=west --opponent=red --aiseed=41 --speed=8
godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --map=41 --arena=bridge --faction=west --opponent=red --aiseed=41 --speed=8 --swap-starts
godot --headless --fixed-fps 30 --script res://tools/music_cues_smoke.gd -- --autostart --faction=red
```

Der LAN-Test startet mit `--script res://tools/match_chat_smoke.gd -- --lobby=host4 --netlog` auf dem ersten Rechner und `--script res://tools/match_chat_smoke.gd -- --lobby=join:127.0.0.1 --netlog` in drei weiteren Prozessen auf demselben Rechner. Er prüft Öffnen, Verwerfen, Senden, Empfang und erneutes Öffnen des Verlaufs über die Tastatureingabe.
