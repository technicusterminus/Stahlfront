"""Fasst zurückgeschickte Spielertest-Pakete zusammen.

Aufruf: python -I tools/spielertest_auswerten.py <Ordner mit ZIP-Dateien>
Liest die Pakete nur und entpackt nichts auf die Platte. Gleiche Berichte aus mehreren Paketen zählen einmal.
"""
import json
import sys
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

LIMIT = 20_000_000
NAMES = {"west": "Westbund", "red": "Rote Allianz", "shadow": "Schattenfront"}
QUESTIONS = {"spass": "Spaß", "staerke": "Gegner", "fluessig": "Flüssig", "klar": "Klarheit"}


def load(folder):
    reports = {}
    for package in sorted(Path(folder).glob("*.zip")):
        try:
            with zipfile.ZipFile(package) as z:
                for info in z.infolist():
                    if info.filename.startswith("spielertest/") and info.filename.endswith(".json") and info.file_size < LIMIT:
                        raw = z.read(info)
                        report = json.loads(raw)
                        # Rückmeldungen können später ergänzt worden sein: das jüngere Paket gewinnt.
                        # Der Rechner gehört zum Schlüssel, damit gleichzeitige Partien zweier Tester getrennt bleiben.
                        machine = json.dumps(report.get("rechner", {}), sort_keys=True)
                        reports[(info.filename, machine)] = (package.name, report)
        except (zipfile.BadZipFile, json.JSONDecodeError, UnicodeDecodeError) as error:
            print(f"Übersprungen: {package.name} ({error})")
    return list(reports.values())


def main(folder):
    sys.stdout.reconfigure(encoding="utf-8")
    reports = load(folder)
    print(f"{len(reports)} Partien aus {len({name for name, _ in reports})} Paketen")
    results = defaultdict(Counter)
    answers = defaultdict(Counter)
    for _, r in reports:
        game = r["partie"]
        sides = [NAMES.get(p["fraktion"], p["fraktion"]) for p in game["parteien"]]
        me = int(game["spieler"])
        # Geladene Spielstände sind Fortsetzungen und keine eigenen Partien
        if game["art"] == "Freies Gefecht" and not game["geladen"]:
            rivals = " + ".join(s for i, s in enumerate(sides) if i != me)
            results[(game["schwierigkeit"], f"{sides[me]} gegen {rivals}")][r["ausgang"]] += 1
        for key, value in r["rueckmeldung"].items():
            if key in QUESTIONS and value:
                answers[key][value] += 1
    print("\nFreie Gefechte")
    for (difficulty, matchup), outcome in sorted(results.items()):
        print(f"  {difficulty:7} {matchup}: " + ", ".join(f"{n}x {k}" for k, n in outcome.most_common()))
    print("\nAntworten")
    for key, title in QUESTIONS.items():
        print(f"  {title}: " + (", ".join(f"{n}x {k}" for k, n in sorted(answers[key].items())) or "keine"))
    print("\nBildrate (schwächster 20-Sekunden-Abschnitt je Partie)")
    for name, r in sorted(reports, key=lambda x: min((w["fps"] for w in x[1]["bildrate"]), default=1e9)):
        if r["bildrate"]:
            worst = min(r["bildrate"], key=lambda w: w["fps"])
            print(f"  {worst['fps']:6.1f} Bilder/s bei {worst['einheiten']:.0f} Einheiten, 99 % unter {worst['ms_99']} ms · {r['rechner']['grafik']} · {name}")
    print("\nFreitexte")
    for name, r in reports:
        note = r["rueckmeldung"].get("notiz", "").strip()
        if note:
            print(f"  [{name} · {r['partie']['karte']} · {r['ausgang']}] {note}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
