# Die ersten fünf Minuten der Schattenfront

Zwölf KI-Duelle vergleichen den Ausgangsstand `1660fc4` mit der korrigierten Eröffnung. Jede der drei Karten wurde gegen den Westbund und die Rote Allianz mit vertauschten Startpositionen gespielt. Die Südbrücke nutzt das Gelände aus Kapitel vier mit den Startmitteln und Siegbedingungen eines freien Gefechts. Godot 4.7.2, Schwierigkeit Mittel, KI-Seed 41, fester Bildtakt und vierfache Spielgeschwindigkeit waren in beiden Reihen gleich.

In allen zwölf Referenzpartien lebte die Schattenfront bei 5:00. Auf der Südbrücke verlor sie gegen die Rote Allianz auf beiden Seiten den ersten Umschlagplatz bei 0:10. Sein Abstand zum nächsten Nachschubdepot betrug 81,9 bzw. 76,3 Meter. Die Werkstatt wurde bei 3:02 bzw. 3:37 fertig, nachdem die feste Eröffnungssequenz bei 3:00 ausgelaufen war. In beiden Partien erschien bis 5:00 kein Krad.

Die KI berücksichtigt bei der ersten Standortwahl auch weiter entfernte Heimatdepots. Zwei Pickups der Schattenfront sammeln anfangs bevorzugt Credits. Der Auftrag für die ersten beiden Kräder gilt auch nach einem verzögerten Aufbau. Auf Mittel und Schwer kann das erste einsatzbereite Paar sofort ausrücken. Nach Zielverlust oder mit weniger als 75 Prozent Struktur fahren die Kräder zur Basis zurück.

Nach der Änderung betrug der Abstand zwischen dem ersten Umschlagplatz und dem Depot auf beiden Seiten der Südbrücke 10,4 Meter. In allen zwölf Duellen überlebte die Schattenfront und erreichte mit Krädern einen gegnerischen Sammler oder Bautrupp. In elf Partien kehrte bis 5:00 mindestens eines dieser Kräder zurück. Vorher gelang ein Kontakt in zehn Partien und eine Rückkehr in keiner.

### Ergebnisse nach fünf Spielminuten

Die Spalten zeigen jeweils den alten und den neuen Messwert. Als Kontakt zählt beobachtetes Feuer eines eingesetzten Krads auf einen gegnerischen Sammler oder Bautrupp. Als Rückkehr zählt jedes dieser Kräder einmal, sobald es wieder innerhalb von 35 Metern vom eigenen Hauptquartier ist. Ein Strich bedeutet, dass das Ereignis bis 5:00 ausblieb.

| Karte | Gegner | Startseite | Erstes Krad | Erster Kontakt | Zurückgekehrte Kräder |
|---|---|---|---:|---:|---:|
| Weites Land | Rote Allianz | Standard | 1:07 → 1:18 | 3:01 → 1:46 | 0 → 0 |
| Weites Land | Rote Allianz | getauscht | 1:08 → 0:52 | 2:59 → 1:21 | 0 → 5 |
| Weites Land | Westbund | Standard | 0:55 → 0:57 | 3:00 → 1:29 | 0 → 2 |
| Weites Land | Westbund | getauscht | 0:50 → 0:52 | 2:59 → 1:21 | 0 → 7 |
| Südbrücke | Rote Allianz | Standard | – → 1:09 | – → 2:07 | 0 → 4 |
| Südbrücke | Rote Allianz | getauscht | – → 1:10 | – → 2:05 | 0 → 4 |
| Südbrücke | Westbund | Standard | 1:49 → 1:09 | 3:28 → 2:07 | 0 → 4 |
| Südbrücke | Westbund | getauscht | 1:43 → 1:09 | 3:31 → 2:05 | 0 → 7 |
| Goldbucht | Rote Allianz | Standard | 0:54 → 0:55 | 2:57 → 1:22 | 0 → 6 |
| Goldbucht | Rote Allianz | getauscht | 0:50 → 0:48 | 2:57 → 1:12 | 0 → 2 |
| Goldbucht | Westbund | Standard | 0:54 → 0:55 | 2:57 → 1:22 | 0 → 4 |
| Goldbucht | Westbund | getauscht | 0:53 → 0:52 | 2:55 → 1:17 | 0 → 2 |

### Kontrolle bei normalem Spieltempo

Mit KI-Seed 73, normaler Spielgeschwindigkeit und Standardstart gegen die Rote Allianz erreichten die Kräder ihr erstes Ziel auf Weites Land bei 1:34, auf der Südbrücke bei 2:09 und in der Goldbucht bei 1:18. Die Schattenfront überlebte in allen drei Duellen die fünf Minuten. Sieben, drei bzw. drei Kräder kehrten nach beobachtetem Beschuss zurück. Für diese Kontrolle gelten `--aiseed=73` und `--speed=1`.

### Vergleich wiederholen

Der folgende PowerShell-Aufruf startet alle zwölf Duelle. Jeder Lauf schreibt eine Zeile mit dem Präfix `OPENING` und JSON-Messwerten für beide Seiten. Der Test erfasst jede volle Spielminute und meldet einen Fehler, wenn die Schattenfront ausscheidet, die Werkstatt ausbleibt oder kein Überfall das Ziel unter Feuer nimmt.

```powershell
foreach ($karte in 'land', 'bridge', 'coast') {
    foreach ($gegner in 'west', 'red') {
        foreach ($tauschen in $false, $true) {
            $startseite = @()
            if ($tauschen) { $startseite += '--swap-starts' }
            $vorschau = if ($karte -eq 'land') { 30 } else { 41 }
            godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- "--map=$vorschau" "--opening=$karte" "--opponent=$gegner" --aiseed=41 --speed=4 --verify-opening @startseite
            if ($LASTEXITCODE) { throw "Auftakttest fehlgeschlagen ($karte, $gegner, Tausch $tauschen)" }
        }
    }
}
```
