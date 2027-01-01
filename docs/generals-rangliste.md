# Stahlfront gegen Generäle: Punkt für Punkt

Ziel ist, in jedem Vergleich mindestens gleichauf zu sein. Diese Tabelle hält fest, wo das belegt ist. „Offen“ heißt: nicht gemessen oder nicht vergleichbar. Selbsteinschätzung ohne Spielerbefragung, Stand 14. Dezember 2026.

| Vergleich | Stand | Beleg oder Lücke | Nächster Nachweis |
|---|---|---|---|
| Karten, Schiffe, Wetter | vorn (Menge), offen (Qualität) | 43+ erzeugte Gefechtskarten und 3 Handkarten (`handmaps.gd`, punktsymmetrisch, Wegstrecken beider Seiten bis 4 % verschieden, `hand_map_fairness.gd`) gegen 23 Mehrspielerkarten, steuerbare Flotten | Handkarten von Spielern bewerten lassen |
| Fraktionen und Fähigkeiten | etwa gleich | je 3 Fraktionen, Generalsfähigkeiten und Upgrades | Spielerurteil, ob sie sich verschieden anfühlen |
| Bildrate in Großschlachten | hinten | Rund 32 Bilder/s bei 400 kämpfenden Einheiten und sonst freier Grafikkarte, Spieltempo 91 %. Frühere Läufe mit 13 bis 20 entstanden vermutlich, während andere Programme die Karte belegten. C++ rechnet den Großteil: Rechenschritt ohne Grafik seit dem 1.1.2027 rund 20 % kürzer, auf ruhigem Rechner im Median 4,4 statt 5,5 ms, die langsamsten 5 % ab 9,9 statt 12,1 ms. Die 32 Bilder/s stammen noch von davor: Ein Bild dauerte 29 ms, davon 18 ms Rechenschritte | Bildrate mit Grafik neu messen, danach die Rechenschritte weiter verkürzen |
| Befehlsreaktion | etwa gleich (nicht gegen das Original gemessen) | Marschbefehl an 200 Einheiten 10 ms (`command_latency_check.gd`) | Gefühl im Spiel |
| Gruppenbewegung | offen | alle 200 kommen an, 14 stehen mehr als 6 m neben dem Platz, 4 zucken noch (`group_march_check.gd`) | Engstellen mit 200 Einheiten |
| Balance | hinten | KI-Partien zeigen Vorteile einzelner Seiten, keine Menschenpartien | Partien zwischen Menschen |
| Gegner-KI | offen | KI-Wellen rechnen alle Wege in einem Takt | Spielerurteil, Rückzug und Wiederaufbau messen |
| Mehrspieler | hinten | LAN bis 8, keine Online-Spielersuche | braucht Server oder Store-Anbindung |
| Inszenierung, Filme, Ton | hinten (eigene Einschätzung) | Musik und Stimmen nicht im Hörvergleich geprüft | Außenstehende Hörer und Spieler |
| Spielspaß und Ersteinstieg | offen | keine Erstspieler beobachtet | [Spielertest](spielertest.md) durchführen |
