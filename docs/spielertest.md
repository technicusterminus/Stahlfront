# Spielertest

Bisher stammen alle Messwerte aus KI-Partien. Dieser Test soll zeigen, wie sich Stahlfront für Menschen spielt.

## Was wir wissen wollen

| Frage | Woran wir es erkennen | Anlass zum Handeln |
|---|---|---|
| Finden neue Spieler hinein? | Antwort „War klar, was du als Nächstes tun kannst?“, Abbrüche in den ersten zehn Minuten | Zwei von fünf Testern antworten „oft nicht“ oder brechen früh ab |
| Passt die Schwierigkeit? | Ausgang je Stufe, Antwort zur Stärke des Gegners | Niemand gewinnt auf Leicht, oder alle gewinnen auf Schwer |
| Ist eine Fraktion zu stark? | Siege je Paarung, Freitext | Nur als Hinweis: Bei wenigen Partien entscheidet das Können der Spieler |
| Läuft es flüssig? | Schwächster 20-Sekunden-Abschnitt je Partie mit Zahl der Einheiten und Grafikkarte | Unter 30 Bilder/s bei weniger als 200 Einheiten |
| Macht es Spaß? | Note 1 bis 5, Freitext, freiwillige weitere Partien | Durchschnitt unter 3,5 |

Die Schwellen sind Vorschläge für die erste Runde, keine gemessenen Grenzwerte.

## Ablauf

1. **Paket bauen:** `.\tools\build_portable.ps1`, siehe [README](../README.md#windows-paket-selbst-erstellen). Die Anleitung für die Tester liegt als `LIESMICH.txt` bei, die Fassung in `fassung.txt`.
2. **Probelauf:** Erst eine Person, am besten auf einem fremden Rechner. Danach fünf bis acht Personen: etwa die Hälfte mit Erfahrung in Echtzeitstrategie, die andere Hälfte ohne.
3. **Einladen:** ZIP über einen Cloudspeicher teilen. Alle erhalten dieselbe Fassung. Während einer Runde keine neue Fassung verteilen, sonst sind die Partien nicht vergleichbar und Wiederholungen nicht abspielbar.
4. **Zusehen, wenn möglich:** Bei ein bis zwei Personen die ersten 20 Minuten über die Schulter schauen und nicht helfen. Notieren, wo sie zögern.
5. **Auswerten:** Alle zurückgeschickten ZIP-Dateien in einen Ordner legen und ausführen:

```powershell
python -I tools/spielertest_auswerten.py C:\Pfad\zum\Ordner
```

### Einladungstext

> Hallo! Ich baue ein Echtzeitstrategiespiel im Stil der frühen 2000er und suche ein paar Leute, die es ausprobieren. Du brauchst Windows 10 oder 11, eine Grafikkarte mit Vulkan und 60 bis 90 Minuten. Entpacke die ZIP-Datei und lies zuerst die LIESMICH.txt. Mich interessiert vor allem, was dich stört. Am Ende legt das Spiel eine Datei auf deinen Desktop, die du mir bitte zurückschickst. Von selbst überträgt es nichts.

## Was aufgezeichnet wird

`scripts/playtest.gd` schreibt zu jeder Partie mit einem menschlichen Spieler eine JSON-Datei nach `user://spielertest`. Unter Windows ist das `%APPDATA%\Godot\app_userdata\Stahlfront\spielertest`.

- Der Bericht entsteht beim Start und wird etwa alle 20 Sekunden ergänzt. Nach einem Absturz steht der Ausgang auf „nicht beendet“, nach einem Abbruch auf „abgebrochen“.
- Die Bildrate zählt echte Zeit. Pausen, die ersten fünf Sekunden und Zeiten mit dem Fenster im Hintergrund fehlen darin.
- Das Versandpaket enthält höchstens 30 Berichte, 10 Wiederholungen und 5 Protokolle. Der Pfad des Benutzerordners wird aus den Protokollen entfernt. Mehrspieler-Wiederholungen enthalten die eingetippten Spielernamen.

Die Berichte sind personenbezogen, sobald man weiß, von wem ein Paket stammt. Pakete nicht ins Repository legen und nach der Auswertung löschen.

## Geprüft

`tools/playtest_smoke.gd` prüft Bericht, Antworten, Paketinhalt und Abbruch im Gefecht und in einer Mission. `tools/test_portable.ps1` prüft an der fertigen EXE, dass ein Bericht entsteht. Das erste Paket mit der Fassung `c03be8b` wurde frisch entpackt und mit Grafik gestartet. Auf der eingebauten AMD Radeon PRO Graphics lief der Anfang einer Partie mit 5 bis 10 Einheiten bei 1920 × 1080 nur mit 28 bis 33 Bildern/s, dazu kam ein Aussetzer von rund einer Sekunde. Nebenher liefen andere Programme, der Wert ist also nur ein Hinweis. Die Schwelle für flüssiges Spiel kann auf solchen Rechnern schon ohne große Armeen reißen. Ein Absturz wurde nicht nachgestellt. Auf einem fremden Rechner lief das Paket noch nicht.
