# Schattenfront zwischen Minute fünf und fünfzehn

Die neuere [Messung zur Offensive](schattenfront-offensive.md) vergleicht die Angriffswellen und den Ausbau der Ausbildung in 24 Duellen je Variante.

## Versorgung unter Dauerbeschuss im Dreiergefecht

Auf der Standardkarte griffen in einem Diagnoseversuch bei Seed 41 der Westbund mit 99 und die Rote Allianz mit 85 Einheiten in derselben Sekunde die Schattenfront an. Die Schattenfront hatte gerade 45 Einheiten losgeschickt. Die bisherige Reserve war auf ihr Mittelspiel beschränkt. Außerdem entfiel der Schutz der Wiederaufbaurücklage, sobald einer der beiden Gegner ausschied.

Im freien Gefecht mit mehreren Gegnern behält jetzt jede KI möglichst die Hälfte der verfügbaren Truppe zurück. Die Mindeststärke der Welle bleibt erhalten. Die Schattenfront verwendet im Mittelspiel weiterhin ihre besonderen Lagerwachen. Bei der Bewertung eines Gegners zählt dessen Bargeld bis zu 35 Prozent des Bestandswerts mit, sofern eine fertige Kaserne oder Fabrik Verstärkungen ausbilden kann. Diese Schätzung verwendet den tatsächlichen Kontostand der KI-Gegner und menschlichen Gegenspieler. In Duellen gilt die bisherige Zielwahl.

Für den frühen Ausbau bleibt die Größe des Vorkommens maßgeblich. Ein Versuch, schon das erste Außenlager möglichst weit weg von den Gegnern zu bauen, brachte in beiden Partien bei Minute vier nur ein fertiges Lager und vier Fahrer. Die Schattenfront verlor bei 6:22 und 7:18. Jetzt zählt der Abstand zu gegnerischen Startgebieten erst beim Wiederaufbau. An einer entfernten Außenstelle kann ein Arbeiter bleiben und bei Verlust der Zentrale ein neues Versteck für 2.000 Credits errichten. Der isolierte Test prüft die Platzsuche, den Preis und die Wiederaufnahme der Arbeiterausbildung.

Die Rücklage für ein Lager und einen Arbeiter beträgt 1.750 Credits und bleibt nach dem Ausscheiden eines Gegners bestehen. Sie gilt ab dem Mittelspiel nach dem ersten Überschuss auch für Forschung, zusätzliche Bauaufträge und Verstärkung. Die ersten beiden Fahrer und ein fehlender Arbeiter dürfen auf sie zugreifen. Während das einzige Lager gebaut wird, sind nur 250 Credits für einen Arbeiter reserviert. Bei weniger als 6.000 Credits fahren die ersten zwei Pickups hauptsächlich Nachschub. Bei akuter Eisen- und Stahlknappheit wechselt der zweite auf Eisen. Angriffe auf die Versorgung und eine schwache Reserve können Folgewellen verschieben.

### Ergebnis bis Minute 15

| KI-Seed | Fahrer / Lager 6:00 | 7:00 | 8:00 | 9:00 | 10:00 | 11:00 | Niederlage |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 41 | 3 / 1 | 4 / 1 | 1 / 1 | 1 / 1 | 0 / 0 | ausgeschieden | 10:08 |
| 73 | 2 / 1 | 4 / 1 | 4 / 1 | 2 / 1 | 2 / 1 | 1 / 1 | 14:20 |

Bei `b9f6235` hatten beide um 7:00 keine Fahrer und Lager mehr. Seed 41 verlor damals bei 7:58, Seed 73 war beim damaligen Testende bei 8:05 noch im Spiel. Ein Zwischenstand mit der Rücklage, aber ohne die zusätzliche Absicherung beim Ausbau und den Aufschub der Folgewellen, verlor bei 10:22 und 11:04. Gegenüber diesem Versuch gab Seed 41 also 14 Sekunden ab.

Der Westbund schickte bei Seed 41 diesmal 43 und die Rote Allianz 38 Einheiten gegen die Schattenfront. Bei Seed 73 griffen Westbund und Rot zuerst einander an. Die erste Krise ist in beiden Partien überstanden. Die späteren Ersatzaufträge bei 9:21 und 11:13 führten bis zur Niederlage in keinem Minutenbericht wieder zu einem fertigen Lager. Bei Seed 41 gewann der Westbund. Bei Seed 73 waren Westbund und Rote Allianz nach 15:02 noch im Spiel. Die beiden Seeds belegen keine allgemeine Siegquote. Der Dummy-Renderer meldete fehlende Materialien. Beide Tests endeten mit Code 0 ohne GDScript-Fehler.

### Testablauf

Godot 4.7.2, Standardkarte 41, feste Startplätze Westbund, Rote Allianz und Schattenfront. Für den zweiten Durchlauf `--aiseed=73` verwenden. Die Berichte entstehen im ersten Denkzyklus ab der jeweiligen Minutenmarke. Das Einkommen ist kumuliert und umfasst auch Prämien. Die Zahl fertiger Lager und aktiver Fahrer wird daher gesondert geprüft.

```text
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 -- --seed=41 --demo --enemies=2 --faction=west --speed=6 --quit=902 --economy-log --verbose --aiseed=41
godot --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script res://tools/base_defense_smoke.gd -- --seed=41
```

## Wiederaufbau nach dem Großangriff

Im freien Gefecht mit mehreren Gegnern erhält die Schattenfront nach dem ersten Überfall ab Minute fünf einen Vorrang für den Wiederaufbau. Fehlt ein Lager oder ist das letzte nach einem Logistikangriff auf höchstens 70 Prozent seiner Lebenspunkte gefallen, darf ein Arbeiter eine Reparatur unterbrechen. Er sucht einen erreichbaren Standort an einem Vorkommen mit mindestens einer Wagenladung. Die KI meidet belegte Lagerplätze, gegnerische Startpositionen, die unmittelbare Umgebung des jüngsten Logistiktreffers und die Reichweite sichtbarer Gegner. Ein bezahlter Ersatz kostet 1.500 Credits. Nach einem Bauauftrag wartet die KI mindestens 20 Spielsekunden bis zum nächsten Ersatzauftrag.

Ist das letzte Lager noch im Bau, erhält die Baustelle beim Verlust des Arbeiters einen Ersatz. Ein fertiges Lager kann nach dem Verlust des letzten Fahrers bereits vor Ablauf der 14 Sekunden langen Vorsichtsfrist einen Ersatzfahrer bestellen, wenn es keine sichtbare Bedrohung in Reichweite gibt. Die normale Ausbildung kostet 500 Credits.

Der isolierte Test in `tools/base_defense_smoke.gd` prüft das Budget, die Unterbrechung einer Reparatur, den Abstand zum Angriffsort, den Schutz vor doppelter Bezahlung, die Fertigstellung mit Fahrer und die Nachbestellung. Für den Praxistest im entpackten Windows-Paket wird der folgende Befehl mit den KI-Seeds 41 und 73 ausgeführt.

```text
Stahlfront.exe --headless --audio-driver Dummy --disable-render-loop --fixed-fps 60 -- --demo --enemies=2 --seed=41 --aiseed=41 --verbose --speed=6 --quit=485 --economy-log
```

| Seed | Ersatzauftrag | Fahrer / fertige Lager bei 7:00 | Ende der Messung |
| --- | --- | --- | --- |
| 41 | 6:00 und 6:20 | 0 / 0 | Niederlage bei 7:58 |
| 73 | 5:46 | 0 / 0 | Bei 8:05 noch drei Einheiten und drei Gebäude, bei 8:00 keine Fahrer und kein fertiges Lager |

Eine weitere Variante ersetzte ein verlorenes Außenlager schon bei intaktem Stammlager ab 3.500 Credits. Beide Aufträge erfolgten bei 5:00. Auch hier fehlte bei 7:00 die Versorgung. Die Schattenfront verlor bei 7:06 und 7:46. Deshalb blieb die vorsorgliche Ausgabe aus dem Spiel. Die isolierten Prüfungen belegen einen funktionierenden Ersatz bei freier Strecke. Unter anhaltendem Druck ist die Rückkehr zu einem stabilen Einkommen weiterhin offen.

## Frühe Wachposten und Sichtprüfung im Dreiergefecht

Vergleich mit `a49f4c3` nach dem unten beschriebenen Verfahren auf der Standardkarte. Die Schattenfront verteilt vor ihrer ersten Welle freie Einheiten ab zwölf verfügbaren Kämpfern auf direkt erreichbare Posten. Nach dem ersten Überfall kann sie bei Basisalarm und mindestens vier sichtbaren Angreifern in der Nähe bis zu 16 Verteidiger einsetzen, auch aus nahen Angriffstrupps. Neue Wellen warten dann auf Entwarnung. Es gibt keine zusätzlichen Ressourcen.

Im zweiten Versuch ohne Sichtprüfung trafen bei Seed 73 die Fähigkeiten der Roten Allianz und des Westbunds bei 5:12 und 5:17 dieselbe Position (87, 87). Die Zielwahl konnte jedes gegnerische Gebäude als Zentrum auswählen. Im freien Gefecht mit mehreren Gegnern prüft die KI jetzt für gezielte Generalfähigkeiten die Sicht auf das Zentrum durch eigene oder verbündete Beobachter und aktive Aufklärung. Fallschirmtruppen können weiterhin selbst aufklären. Die Dichtebewertung rund um ein sichtbares Zentrum und die separate Superwaffenlogik bleiben unverändert.

| KI-Seed | Einheiten / Gebäude bisher 6:15 | Nur Alarm | Mit frühen Posten | Mit Posten und Sichtprüfung | Einkommen bisher → neu 6:15 |
| --- | --- | --- | --- | --- | --- |
| 41 | 1 / 2 | 2 / 2 | 8 / 5 | 7 / 6 | 82.893 → 85.772 |
| 73 | 2 / 3 | 3 / 3 | 1 / 1 | 4 / 4 | 65.206 → 79.132 |

Im ersten Bericht ab 6:00 fehlten in beiden Schlussläufen alle Fahrer. Bei Seed 41 blieb ein Lager erhalten, bei Seed 73 keines. Zuvor gab es bei Seed 41 noch einen Fahrer. Alle drei Parteien lebten bei 6:15 in beiden Läufen. Ein nachhaltiger Wiederaufbau oder eine ausgeglichene Siegquote ist damit nicht belegt.

`tools/base_defense_smoke.gd` prüft die Alarmreaktion aller Fraktionen, die Freigabe der Gegenoffensive, die Sichtprüfung mit eigenen, fremden und abgelaufenen Aufklärungsdaten sowie die Stahlproduktion.

## Wirtschaft und Reserve im Dreiergefecht

Die Tests starten auf der Standardkarte mit Westbund, Roter Allianz und Schattenfront. Beide KI-Seeds werden mit denselben Startplätzen bis 6:15 gespielt. Der Schalter `--economy-log` protokolliert im ersten Denkzyklus nach jeder vollen Minute den Kassenstand, das kumulierte Einkommen, die Fahrer mit ihren Aufträgen, fertige Lager, Armee, Flotte, Verluste und Vorräte.

```text
godot --headless --disable-render-loop --audio-driver Dummy --fixed-fps 60 -- --seed=41 --demo --enemies=2 --faction=west --speed=6 --quit=375 --economy-log --aiseed=41 --verbose
```

Den zweiten Lauf mit `--aiseed=73` wiederholen. Das Skript `tools/base_defense_smoke.gd` prüft die Entscheidungen auch isoliert.

Bei 9.000 Credits übersprang die bisherige Zuteilung Nachschub für jeden Fahrer. Im vierten Minutenbericht gingen so bei Seed 41 drei Aufträge an Öl und einer an Gold, bei Seed 73 alle vier an Gold. In beiden Ausgangsläufen fehlten bei Minute sechs sämtliche Fahrer und Lager. Ein erster Versuch mit früher Goldsuche brachte in beiden Fällen 265 Gold, verhinderte den Verlust der Versorgung aber nicht.

Die neue Verteilung greift erst nach dem ersten Überfall und ab 9.000 Credits. Mindestens ein Fahrer bleibt beim Nachschub. Weitere Fahrer übernehmen bei Bedarf Eisen, Öl und Holz. Der Holzfahrer kann bei ausreichendem Holz Gold holen. Bereits geladene Fracht wird zuerst abgeliefert.

Bei mehreren aktiven Gegnern schont die reguläre Einheitenproduktion nach dem ersten Überschuss von 9.000 Credits eine Rücklage von 1.750 Credits. Das entspricht einem Arbeiter und einem Umschlagplatz. Die KI darf das Geld weiterhin für Bauaufträge, Ersatzfahrer und die Notfallproduktion ausgeben. Im Versuch mit zwei Lagern am selben Vorkommen fiel ein Lager bereits vor Minute fünf aus. Die KI sucht deshalb nach dem ersten Überfall bei mehreren Gegnern und mindestens 3.500 Credits ein eigenständiges Vorkommen. Sie prüft den Restbestand, den Abstand zu den Startpositionen und Lagerhäusern sowie den Weg des Arbeiters. Der Auftrag kostet regulär 1.500 Credits.

Ab Minute fünf kann die KI bei mehreren Gegnern die Hälfte der freien Truppe aufgerundet für die Versorgung zurückhalten. Wachen erhalten verteilte Posten, sofern sie direkt erreichbar sind. In einem Duell beträgt die geplante Reserve ein Fünftel, mindestens drei und höchstens zwölf Einheiten. In beiden Fällen haben die Mindestgröße der Welle und die tatsächliche Verfügbarkeit geeigneter Wachen Vorrang.

Den vorgezogenen Bauauftrag gibt es pro Partie höchstens einmal. Nach Verlust des Außenlagers übernimmt die reguläre Ausbauplanung. In der Vorfassung bestellte die KI schon zwölf Sekunden nach dem ersten Wiederaufbauversuch erneut ein Lager am umkämpften Standort.

### Messwerte für die Schattenfront

Vergleich mit `8f5448f` einschließlich der Messprotokollierung. Die Angaben für Minute fünf und sechs stammen jeweils aus dem ersten KI-Zyklus nach der Minutenmarke. Die Abschlusswerte stammen aus dem Spielstatus bei 6:15. Pro Zelle steht zuerst der Ausgangswert und dann der neue Wert.

| KI-Seed | Einkommen 5:00 | Lager / Fahrer 6:00 | Einheiten / Gebäude 6:15 | Einkommen 6:15 |
| --- | ---: | ---: | ---: | ---: |
| 41 | 58.268 → 75.870 | 0 / 0 → 1 / 1 | 20 / 0 → 1 / 2 | 73.929 → 82.893 |
| 73 | 55.300 → 61.644 | 0 / 0 → 0 / 0 | 0 / 0 → 2 / 3 | 69.752 → 65.206 |

Beide Läufe hatten bei 4:00 zwei fertige Lager. Bei Seed 41 blieb die Versorgung länger bestehen, dafür gingen in der Schlussphase mehr Einheiten verloren. Bei Seed 73 wurde die Schattenfront zuvor bei 6:12 besiegt. Sie erreichte jetzt die Zeitgrenze, verlor aber erneut alle Fahrer und Lager. Die beiden Kurztests belegen weder einen Sieg noch eine verlässliche Erholung nach dem ersten Großangriff.

### Gegnerwahl im freien Gefecht

Bei mindestens zwei lebenden gegnerischen Spielern vergleicht jede KI den Bau- und Ausbildungswert der noch vorhandenen Gebäude und Einheiten. Ein zufälliger Faktor von 0,9 bis 1,1 kann bei ähnlich starken Gegnern den Ausschlag geben. Die KI verwendet die regulären Kosten aus den Definitionen. Die Bewertung schätzt den Gesamtbestand, berücksichtigt aber weder Restlebenspunkte noch verfügbare Credits. Bündnisse und die bisherige Prüfung auf Niederlage bleiben erhalten.

## Frühere Duellmessungen

Die zwölf freien KI-Duelle vergleichen `0ac593f` mit der neuen Mittelspiel-KI. Auf jeder Karte spielt die Schattenfront gegen beide anderen Parteien von beiden Startseiten. Schwierigkeit Mittel, Godot 4.7.2, KI-Seed 41, 30 feste Bilder pro Sekunde und achtfache Simulationsgeschwindigkeit sind in beiden Reihen gleich. Jede Partie beginnt mit dem regulären Aufbau. Gemessen wird von 5:00 bis zum tatsächlichen Spielende oder bis 15:00. Eine offene Partie zählt gesondert.

Die KI kann nach dem ersten Kradüberfall ab Minute fünf ein weiteres erreichbares, unbeanspruchtes Nachschubdepot auf der eigenen Kartenhälfte erschließen. Bei laufender Fahrzeugproduktion und genügend Mitteln kann sie eine zweite Werkstatt bauen. Sie lässt bei größeren Angriffswellen eine kleine Bodenreserve für die Versorgung zurück. Zwei gesunde Kräder bleiben für weitere Überfälle verfügbar, wenn es ein Wirtschaftsziel außerhalb der Reichweite gegnerischer Bodenabwehr gibt.

Bei Beschuss eines Sammlers können geeignete Einheiten in der Nähe ihren Vorstoß abbrechen. An einem weiter beschossenen Umschlagplatz wartet die KI mit dem nächsten Sammler, bis die unmittelbare Gefahr nachlässt.

Die Tabelle zeigt jeweils Referenz → Änderung. Bei Umschlagplätzen und Werkstätten zählt das gleichzeitige Maximum fertiggestellter Gebäude im Messfenster. Fahrzeuge sind neu beobachtete Einheiten aus der Schrottwerkstatt nach 5:00. Überfälle zählen ausgesandte Rotten. Kürzere Partien bieten entsprechend weniger Produktionszeit.

| Karte | Gegner | Start | Ergebnis und Spielzeit | Umschlagplätze | Werkstätten | Fahrzeuge | Überfälle |
|---|---|---|---|---:|---:|---:|---:|
| Südbrücke | Rote Allianz | Standard | Sieg 13:50 → Niederlage 11:27 | 2 → 2 | 1 → 1 | 51 → 12 | 2 → 1 |
| Südbrücke | Rote Allianz | getauscht | Sieg 9:21 → Sieg 10:21 | 1 → 2 | 1 → 1 | 18 → 31 | 2 → 2 |
| Südbrücke | Westbund | Standard | Sieg 10:06 → Sieg 8:56 | 2 → 2 | 1 → 2 | 40 → 25 | 3 → 3 |
| Südbrücke | Westbund | getauscht | offen 15:00 → Sieg 11:14 | 2 → 2 | 1 → 2 | 24 → 61 | 6 → 3 |
| Goldbucht | Rote Allianz | Standard | Niederlage 14:18 → Niederlage 8:21 | 2 → 2 | 1 → 1 | 29 → 12 | 2 → 2 |
| Goldbucht | Rote Allianz | getauscht | Sieg 7:03 → Sieg 6:52 | 2 → 2 | 1 → 2 | 15 → 27 | 1 → 1 |
| Goldbucht | Westbund | Standard | Sieg 7:32 → Sieg 7:54 | 2 → 2 | 1 → 2 | 9 → 23 | 1 → 2 |
| Goldbucht | Westbund | getauscht | offen 15:00 → Niederlage 9:36 | 1 → 1 | 1 → 1 | 3 → 4 | 0 → 0 |
| Weites Land | Rote Allianz | Standard | Sieg 7:24 → Sieg 7:49 | 2 → 2 | 1 → 1 | 15 → 24 | 1 → 1 |
| Weites Land | Rote Allianz | getauscht | Sieg 7:52 → Sieg 7:43 | 2 → 2 | 1 → 2 | 14 → 24 | 1 → 2 |
| Weites Land | Westbund | Standard | Niederlage 13:09 → Sieg 12:25 | 2 → 2 | 1 → 2 | 9 → 40 | 1 → 4 |
| Weites Land | Westbund | getauscht | Sieg 7:26 → Sieg 7:30 | 1 → 2 | 1 → 1 | 15 → 12 | 2 → 2 |

### Ergebnis

In der Referenz gewinnt die Schattenfront achtmal, verliert zweimal und zwei Partien laufen bei 15:00 noch. Nach der Änderung gewinnt sie neunmal und verliert dreimal. In sechs der zwölf Partien arbeiten zwei fertige Werkstätten gleichzeitig, zuvor in keiner. Zwei Umschlagplätze erreicht sie in elf statt neun Partien. Auf Weites Land gegen den Westbund dreht sie in Standardaufstellung die Niederlage in einen Sieg und produziert nach Minute fünf 40 statt neun Fahrzeuge. Auf der Südbrücke gegen die Rote Allianz verliert sie in Standardaufstellung einen zuvor gewonnenen Lauf. Auf der Goldbucht endet ihr Standardduell gegen die Rote Allianz früher mit einer Niederlage und das vorher offene Rückspiel gegen den Westbund geht verloren. Der einzelne Seed erlaubt keine Aussage über allgemeine Gewinnquoten.

### Einen Lauf wiederholen

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=30 --opening=land --opponent=west --aiseed=41 --speed=8 --midgame --verify-opening
```

Für die Südbrücke und die Goldbucht `--opening=bridge` bzw. `--opening=coast` mit `--map=41` verwenden. Die Südbrücke nutzt das Kampagnengelände im freien Duell. `--opponent=red` wählt die Rote Allianz, `--swap-starts` tauscht die Startpositionen. `MID_SAMPLE` meldet die Minutenwerte, `MIDGAME` den Endstand einschließlich Siegerstatus, Produktionsmix und Zeiten der Überfälle.

### Südbrücke gegen die Rote Allianz

Im freien Gefecht auf der Südbrücke traten beide KIs mit fünf Gefechtsseeds von beiden Startseiten an. Das Gelände blieb gleich (Karte aus Kapitel 4, Geländeseed 5404). Die Tabelle vergleicht `7e837c4` mit der geänderten Expansionsentscheidung, jeweils auf Mittel bei 30 festen Bildern pro Sekunde und achtfacher Spielgeschwindigkeit. „Offen“ bedeutet, dass bei 15:00 beide Parteien noch im Spiel waren.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 17 | Sieg 11:10 → Sieg 9:28 | Sieg 13:03 → Sieg 13:03 |
| 41 | Niederlage 11:27 → Sieg 10:06 | Sieg 10:21 → Sieg 11:36 |
| 73 | offen 15:00 → offen 15:00 | offen 15:00 → offen 15:00 |
| 101 | Niederlage 11:42 → Niederlage 13:03 | Sieg 11:29 → Sieg 11:29 |
| 137 | Sieg 11:12 → Sieg 11:12 | offen 15:00 → offen 15:00 |

Vor der Änderung gab es 5 Siege, 2 Niederlagen und 3 offene Spiele. Danach waren es 6 Siege, 1 Niederlage und 3 offene Spiele. In allen zehn Paaren waren die Truppen- und Wirtschaftswerte bei 5:00 gleich.

**Zwei zusätzliche Seeds.** Nach der Abstimmung liefen vier weitere Duelle mit zuvor unbenutzten Gefechtsseeds. Im Vergleichslauf spielte die Schattenfront mit der KI aus `7e837c4`.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 211 | Sieg 9:13 → Sieg 12:59 | Sieg 10:40 → Sieg 10:40 |
| 307 | offen 15:00 → offen 15:00 | Sieg 11:23 → Sieg 10:57 |

Über alle 14 Paarungen stieg die Zahl der Siege von acht auf neun. Alle acht zuvor gewonnenen Partien blieben Siege. Die einzige Niederlage nach der Änderung gab es bei Seed 101 auf der Standardseite. Bei Seed 211 brauchte die Schattenfront auf der Standardseite für den Sieg 3:46 länger.

**Was bei Seed 41 auf der Standardseite passierte.** Um 5:00 verfügte die Schattenfront über eine Werkstatt, vier Sammler und 81 Kampfeinheiten. Sie zog den zweiten Umschlagplatz rund 147 Welteinheiten vom ersten entfernt vor. Um 6:40 standen im Umkreis von 46 Einheiten um den neuen Platz elf bewaffnete Gegner und keine eigenen Kampftruppen. Zwischen 6:40 und 6:47 verlor sie sechs Pickups, um 6:51 den Umschlagplatz. Bei 8:00 standen 13 eigene Kampfeinheiten 32 gegnerischen gegenüber. Ein Kontrolllauf mit der früheren Fahrzeugauswahl bei gleicher Expansion endete ebenfalls mit einer Niederlage (11:10).

**Geänderte Bauentscheidung.** Die Schattenfront darf einen zweiten Umschlagplatz vorziehen, wenn die bestehende Versorgung höchstens 75 Welteinheiten entfernt ist. Das ist die Reichweite, in der die KI Einheiten als Eskorte zu Hilfe ruft. Weiter entfernte Standorte folgen zunächst der regulären Baufolge. Sobald zwei Stinger-Stellungen fertig sind, kann die KI auch einen Außenposten wieder vorziehen. Während sie mit der Expansion wartet, kann sie am Stammlager einen fünften Pickup für den Nachschub ausbilden. Für den erstmaligen Ausbau müssen nach dem Kauf noch genügend Credits für das nächste geplante Gebäude und zwei Skorpion-Panzer verfügbar sein. Ist die Stelle besetzt, ersetzt die KI Verluste nach den üblichen Regeln für Sammler.

Bei Seed 41 gewann bereits das isolierte Aufschieben der Expansion in 9:51. Mit der veröffentlichten Fassung verlor die Schattenfront zwischen 5:00 und 8:00 noch 3 Pickups (zuvor 14). Bei 8:00 standen 53 eigene Kampfeinheiten 20 gegnerischen gegenüber. Der Sieg folgte bei 10:06.

**Gegenprobe mit dem Westbund.** Die Schattenfront trat mit Seed 41 auf zwei Karten gegen den Westbund an.

| Karte | Startseite | Vorher → nachher |
|---|---|---|
| Südbrücke | Standard | Sieg 8:56 → Sieg 8:56 |
| Südbrücke | getauscht | Sieg 11:14 → Sieg 11:14 |
| Weites Land | Standard | Sieg 12:25 → Sieg 12:25 |
| Weites Land | getauscht | Sieg 7:30 → Sieg 7:26 |

Die Läufe lassen sich mit demselben Aufruf auf beiden Code-Ständen wiederholen. Im Projektverzeichnis startet diese Schleife vierzehn Südbrücken-Partien pro Stand.

```powershell
foreach ($gefechtsseed in 17, 41, 73, 101, 137, 211, 307) {
    foreach ($getauscht in $false, $true) {
        $seite = @()
        if ($getauscht) { $seite += '--swap-starts' }
        godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red "--aiseed=$gefechtsseed" --speed=8 --midgame --verify-opening @seite
    }
}
```

Der frühere Rückschritt lässt sich auf dem neuen Stand separat als automatischer Siegtest ausführen. Für Seed 41 auf der Standardseite muss der Prozess mit Code 0 enden. Eine Niederlage oder ein bei 15:00 noch offenes Duell liefert Code 1.

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red --aiseed=41 --speed=8 --verify-opening --verify-win
```

## Seed 101 auf der Südbrücke

Auf der Standardseite verlor die Schattenfront im Stand `5d6f93e` bei 13:03. Mit den Forschungs-Upgrades in `f853e73` lief die Partie bei 15:00 noch. Der Schattenfront blieben zu diesem Zeitpunkt drei Sammler, null Kampfeinheiten und keine Produktionsgebäude. Die Rote Allianz hatte 113 Kampfeinheiten. Im verlängerten Kontrolllauf verlor die Schattenfront bei 18:40.

Bei 2:31 setzte die Rote Allianz Sperrfeuer auf das Ausbildungslager ein. Die bisherige KI begann unter 60 Prozent Gebäudegesundheit mit der Reparatur und teilte höchstens einen Arbeiter zu. Bei 2:58 hatte das Lager noch 8 von 1.000 Trefferpunkten. Bei 3:00 war es zerstört. Bei 3:03 stand das Ersatzgerüst am selben Ort, bei 3:07 war auch dieses Gerüst verloren.

Die Schattenfront zieht nach ihrem ersten Kradüberfall freie Arbeiter zur Reparatur zusammen, wenn ein Ausbildungslager oder eine Schrottwerkstatt unter 80 Prozent fällt und mehrere nahe Gebäude gerade Schaden nehmen. Bei Seed 101 hatte das ursprüngliche Lager bei 2:58 noch 411 Trefferpunkte und war bei 3:22 vollständig repariert. Der erste Schuss der Kradräuber auf den gegnerischen Nachschub fiel in beiden Läufen bei 2:26.

Nach dem Verlust des letzten roten Gebäudes suchten die bisherigen Angriffswellen nur nach weiteren Gebäuden. Für den Sieg müssen auch die gegnerischen Einheiten ausgeschaltet sein. Die Schattenfront meldet ihren freien Angreifern jetzt Gegner, die eigene Einheiten oder Gebäude tatsächlich sehen. Dabei gelten die Sichtweite bei Tag und Nacht, die Tarnung des Gegners und die Zielbeschränkungen der jeweiligen Waffe. Fehlt ein passendes Ziel, suchen die Angreifer unterschiedliche Rohstoffvorkommen ab.

Mit der Reparatur allein standen bei 15:00 noch 77 Kampfeinheiten der Schattenfront neun roten gegenüber. Mit zusätzlichen Sichtmeldungen fiel die letzte rote Kampfeinheit vor 12:00, aber zwei Sammler blieben bis 15:00 unentdeckt. In einem weiteren Lauf suchten nur Flieger die Vorkommen ab und gewannen bei 16:51. Mit Boden- und Lufttruppen zusammen verlor die Rote Allianz ihre letzten beiden Sammler bei 13:56 und 13:58.

Für den Vergleich liefen alle sieben Gefechtsseeds von beiden Startseiten auf mittlerer Schwierigkeit mit aktiver Forschung. Karte, Gegner, Spielgeschwindigkeit und das Zeitlimit von 15:00 blieben gleich. Die Vorher-Werte stammen aus `f853e73`. Die Abnahme mit dem Fix enthält auch die zwischenzeitlichen Änderungen bis `c22d16b`. Der separate Kontrolllauf bis zur Entscheidung verwendete ein auf 30 Spielminuten verlängertes Zeitlimit.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 17 | Sieg 9:15 → Sieg 11:10 | Sieg 12:52 → Sieg 11:40 |
| 41 | offen 15:00 → Sieg 9:00 | Sieg 9:32 → Sieg 9:21 |
| 73 | offen 15:00 → offen 15:00 | offen 15:00 → offen 15:00 |
| 101 | offen 15:00 → Sieg 14:01 | Sieg 9:53 → Sieg 11:53 |
| 137 | Sieg 11:08 → Sieg 10:59 | Sieg 13:50 → Sieg 13:44 |
| 211 | offen 15:00 → Sieg 8:17 | Sieg 12:52 → Sieg 10:55 |
| 307 | offen 15:00 → offen 15:00 | Sieg 10:44 → Sieg 10:15 |

Bis 15:00 stieg die Zahl der Siege von acht auf elf. Alle acht bisherigen Siege blieben erhalten. Bei allen 14 Partien bestand die Schattenfront die Fünf-Minuten-Prüfung für Überleben, Werkstatt und den ersten Treffer gegen den Nachschub.

**Rückschritt bei Seed 73 auf der Standardseite.** Vorher standen bei 15:00 noch 61 Kampfeinheiten der Schattenfront 19 roten gegenüber, mit dem Fix waren es 0 gegen 40. Im verlängerten Vergleich blieb die alte Partie bei 30:00 offen. Mit dem Fix gewann die Rote Allianz bei 21:33.

Der Siegtest für Seed 101 verwendet denselben Spieleinstieg wie die oben gezeigte Schleife.

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red --aiseed=101 --speed=8 --verify-opening --verify-win
```

## Seed 73 auf der Südbrücke

Auf der Standardseite war die erste abweichende Arbeiterzuteilung bei 2:56 zu sehen. Im Stand `5dda21f` schickte die Schattenfront beide freien Arbeiter zum Ausbildungslager mit 619 von 1.000 Trefferpunkten. Auch das Hauptquartier war frisch getroffen und hatte noch 1.913 von 3.000 Trefferpunkten. Einer der Arbeiter war über 120 Welteinheiten vom Lager entfernt. Bei 3:10 war im Kontrolllauf mit der normalen Arbeitsverteilung bereits ein Arbeiter auf dem Weg zum Hauptquartier und der andere mit dem Bau des Schrottdepots beauftragt.

Im bisherigen Spiel wurde das Schrottdepot bei 4:05 fertig. Bei 7:30 standen 19 rote Kampfeinheiten und kein eigener Verteidiger im Umkreis von 46 Welteinheiten um den Umschlagplatz. Die Schattenfront verlor den Platz bei 7:59, das Hauptquartier bei 8:27 und die Schrottwerkstatt bei 8:42. Der letzte Sammler-Pickup fiel erst bei 21:30. Die Niederlage wurde bei 21:33 gewertet.

Die KI prüft jetzt vor einer gemeinsamen Reparatur, ob das eigene Hauptquartier oder ein Umschlagplatz in den vergangenen 14 Spielsekunden getroffen wurde und unter 70 Prozent seiner Trefferpunkte liegt. Dann verteilt die normale Bauplanung einzelne Arbeiter auf Reparaturen und Baustellen. Bei Seed 73 war das Schrottdepot dadurch bei 3:39 fertig. Bei 9:00 standen 65 eigene Kampfeinheiten 34 roten gegenüber, zuvor waren es 15 gegen 48. Im Kontrolllauf ohne gemeinsame Reparaturen gewann die Schattenfront diese Partie ebenfalls. Die Hilfe für eine schwer getroffene Produktionsstätte bleibt für andere Gefechtslagen verfügbar.

Für den Vergleich mit `5dda21f` gilt ein Zeitlimit von 30 Spielminuten. Die drei bei 15:00 offenen Paarungen liefen auch auf dem früheren Stand bis zur Entscheidung oder bis 30:00. Gespielt wurde auf mittlerer Schwierigkeit mit Forschung und denselben Startpositionen wie im vorausgegangenen Vergleich. Nach Übernahme der besetzbaren Häuser aus `73275a8` wurden alle 14 Paarungen mit dem Fix wiederholt. Ergebnisse, Endzeiten und die im Minutentakt erfassten Spielstände stimmten überein.

| Gefechtsseed | Standard vorher → nachher | Getauscht vorher → nachher |
|---:|---|---|
| 17 | Sieg 11:10 → Sieg 9:36 | Sieg 11:40 → Sieg 16:32 |
| 41 | Sieg 9:00 → Sieg 8:30 | Sieg 9:21 → Sieg 9:23 |
| 73 | Niederlage 21:33 → Sieg 18:00 | offen 30:00 → offen 30:00 |
| 101 | Sieg 14:01 → Sieg 13:09 | Sieg 11:53 → Sieg 12:05 |
| 137 | Sieg 10:59 → Sieg 10:59 | Sieg 13:44 → Sieg 13:50 |
| 211 | Sieg 8:17 → Sieg 10:25 | Sieg 10:55 → Sieg 11:08 |
| 307 | offen 30:00 → offen 30:00 | Sieg 10:15 → Sieg 9:51 |

Bis 30:00 stieg die Zahl der Siege von elf auf zwölf. Alle elf zuvor gewonnenen Paarungen blieben Siege. Auf der Gegenseite von Seed 17 brauchte die Schattenfront 4:52 länger. Entsprechend lagen die Siege innerhalb der ersten 15 Minuten bei zehn gegenüber vorher elf.

Die Schleife für alle sieben Seeds weiter oben lässt sich mit `--endgame` auf 30 Minuten verlängern. Für den Siegtest von Seed 73 auf der Standardseite genügt ein einzelner Aufruf.

```powershell
godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red --aiseed=73 --speed=8 --endgame --verify-opening --verify-win
```

## Endgefecht mit neutralen Anlagen

Mit den einnehmbaren Anlagen auf Stand `3be3f00` war Seed 101 von der Standardseite nach 30:00 offen. Bei 9:00 hatte keine Seite mehr ein Gebäude oder einen Bautrupp. Die Schattenfront hatte noch 69, die Rote Allianz 49 Einheiten. Am Zeitlimit suchten einzelne Schattenfront-Kämpfer verschiedene Rohstoffvorkommen ab, während die verbliebenen roten Panzer warteten. Eine neue Angriffswelle konnte keine Seite mehr produzieren.

Nach Verlust der eigenen und aller gegnerischen Gebäude bekommen jetzt auch freie Trupps auf dem Marsch die Sichtmeldungen der eigenen Einheiten. Waffenreichweite gegen Schiffe, Tarnung und die eigene Sicht gelten weiterhin. Während eines bestehenden Gefechts behält eine Einheit ihr Ziel. Die Regel gilt für alle drei Fraktionen im freien Gefecht.

| KI-Seed | Standardseite | Getauschte Seite |
|---:|---|---|
| 17 | Rot 17:57 | Schatten 9:17 |
| 41 | Schatten 14:01 | Schatten 10:21 |
| 73 | Schatten 9:15 | Schatten 9:55 |
| 101 | Schatten 25:15 | offen 30:00 |
| 137 | offen 30:00 | Rot 10:32 |
| 211 | Schatten 11:29 | Schatten 10:57 |
| 307 | Rot 10:42 | Rot 11:40 |

In allen 14 Läufen bestand die Schattenfront die Fünf-Minuten-Prüfung für Überleben, Werkstatt und einen Treffer gegen den Nachschub. Bis 30:00 gewann sie acht Gefechte, die Rote Allianz vier. Zwei blieben offen. Im direkten Vorher-Nachher-Vergleich mit denselben Anlagen wurde Seed 101 auf der Standardseite von offen zu einem Sieg in 25:15. Seed 73 auf der Standardseite blieb bei 9:15. Die älteren Testreihen weiter oben wurden vor Einführung der Anlagen gespielt.

## Sichtmeldungen nach dem Verlust der gegnerischen Basis

Bei Seed 137 von der getauschten Seite führte die Suche mit der gesamten mobilen Reserve zu einem offenen Gefecht nach 30:00. Auf Stand `5b7069f` übernimmt ein freier Angreifer die Meldung eines unbewachten Nachzüglers. Bei Sichtkontakt mit bewaffneten Gegnern gilt die Gefechtsplanung seiner Partei. Im erneuten Lauf gewann Rot bei Seed 137 von der getauschten Seite wieder in 10:32. Die Standardstarts von Seed 73 und 101 endeten mit einem Sieg der Schattenfront in 9:15 und 25:15. [Direkter Vergleich der KI-Fassungen und Feldtest mit Begleitschutz](vergleich-generals.md#nach-dem-fall-der-letzten-gegnerischen-basis)

Die vollständige Wiederholung auf `5b7069f` umfasste alle sieben Seeds von beiden Startseiten bei achtfachem Spieltempo. Alle 14 Partien bestanden die Eröffnungsprüfung bis Minute fünf und wiederholten Sieger und Spielzeiten der Tabelle im vorigen Abschnitt. Acht Siege gingen an die Schattenfront, vier an die Rote Allianz. Offen blieben Seed 101 von der getauschten Seite und Seed 137 von der Standardseite bei jeweils 30:00. Zum Wiederholen dient `godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --map=41 --opening=bridge --opponent=red --aiseed=101 --speed=8 --endgame --verify-opening`. Für den Rückkampf wird `--swap-starts` ergänzt.
