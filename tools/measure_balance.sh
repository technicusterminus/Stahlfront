#!/usr/bin/env bash
# Balance-Messreihe ohne PowerShell: KI gegen KI (drei Fraktionen je Partie), jede Fraktion einmal auf Startplatz 0.
# Aufruf:  bash tools/measure_balance.sh <godot_console.exe> "7,31,55" 900 [parallel=3] > ergebnis.txt
# Umgebungsvariable EXTRA: weitere Schalter, z. B. EXTRA="--noupgrades" oder EXTRA="--verbose" (zeigt Upgrades)
# Je Partie: wer überlebt, wann wer ausgeschieden ist, Abschüsse und Verluste. Am Ende eine Übersicht je Fraktion:
# Partien, überlebt (Siegquote = überlebt / Partien), mittlerer Ausscheidezeitpunkt, Abschüsse und Verluste im Schnitt.
G="$1"; SEEDS="${2:-7,31,55}"; QUIT="${3:-900}"; PAR="${4:-3}"
cd "$(dirname "$0")/.." || exit 1
TMP=$(mktemp -d)
i=0
for s in ${SEEDS//,/ }; do
  for f in west red shadow; do
    i=$((i+1))
    ( "$G" --headless --path . -- --demo --enemies=2 --seed=$s --faction=$f --speed=6 --quit=$QUIT $EXTRA 2>&1 \
        | grep -E "^P[0-9] |^BESIEGT|^UPGRADE|SCRIPT ERROR" > "$TMP/run_${s}_$f.txt" ) &
    if (( i % PAR == 0 )); then wait; fi
  done
done
wait
for r in "$TMP"/run_*.txt; do
  echo "== $(basename "$r" .txt)"
  cat "$r"
done
echo
echo "=== Übersicht je Fraktion ==="
cat "$TMP"/run_*.txt | awk '
  /^P[0-9] / { fac=$2; split($3,a,"="); n[fac]++; if (a[2]=="true") alive[fac]++;
               for (k=4;k<=NF;k++){ split($k,b,"="); if(b[1]=="kills") kills[fac]+=b[2]; if(b[1]=="losses") loss[fac]+=b[2]; } }
  /^BESIEGT/ { dead[$3]++; t[$3]+=$5 }
  /SCRIPT ERROR/ { err++ }
  END { for (f in n) printf "%-7s Partien %d  ueberlebt %d (%.0f%%)  ausgeschieden %d, im Schnitt nach %d s  Abschuesse %.0f  Verluste %.0f\n",
          f, n[f], alive[f], 100*alive[f]/n[f], dead[f], (dead[f]? t[f]/dead[f] : 0), kills[f]/n[f], loss[f]/n[f];
        printf "Skriptfehler: %d\n", err }'
rm -rf "$TMP"
