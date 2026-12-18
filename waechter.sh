#!/usr/bin/env bash
# Bricht CI-Läufe ab, deren Jobs zu lange auf einen eigenen Runner warten.
# Braucht GH_TOKEN (Actions lesen und schreiben) und ZIEL_REPO (besitzer/name).
# Dieses Repo ist öffentlich: nie Namen, Branches oder Titel aus dem Ziel-Repo ausgeben.
# PROBE=1 zählt nur und bricht nichts ab.
set -euo pipefail
: "${GH_TOKEN:?fehlt}" "${ZIEL_REPO:?fehlt}"
GRENZE_MIN="${GRENZE_MIN:-20}"
NACHPRUEFEN_S="${NACHPRUEFEN_S:-60}"

api() { gh api "$@" 2>/dev/null || { echo "GitHub-Abfrage gescheitert (Token abgelaufen?)" >&2; return 1; }; }

# Gibt die Läufe mit zu lange wartenden Jobs aus. Läuft irgendwo noch ein Job, arbeiten die Runner
# die Schlange ab: dann nichts.
haengende_laeufe() {
  local grenze laeufe status teil lauf jobs
  grenze=$(date -u -d "-${GRENZE_MIN} minutes" +%Y-%m-%dT%H:%M:%SZ)
  laeufe=""
  for status in queued in_progress; do
    teil=$(api "repos/$ZIEL_REPO/actions/runs?status=$status&per_page=100" --jq '.workflow_runs[].id') || return 1
    laeufe+="$teil"$'\n'
  done
  local haengend=""
  for lauf in $(sort -u <<<"$laeufe"); do
    jobs=$(api "repos/$ZIEL_REPO/actions/runs/$lauf/jobs?per_page=100" --jq '.jobs[] | [.status, .created_at] | @tsv') || return 1
    if grep -q '^in_progress' <<<"$jobs"; then return 0; fi
    if awk -F'\t' -v g="$grenze" '$1 == "queued" && $2 < g { f = 1 } END { exit !f }' <<<"$jobs"; then
      haengend+="$lauf"$'\n'
    fi
  done
  printf '%s' "$haengend"
}

erste=$(haengende_laeufe)
if [ -z "$erste" ]; then echo "Nichts hängt."; exit 0; fi

# Zwischen zwei Jobs ist kurz keiner aktiv: erst abbrechen, wenn es danach noch genauso aussieht.
sleep "$NACHPRUEFEN_S"
zweite=$(haengende_laeufe)
anzahl=0
for lauf in $zweite; do
  grep -qx "$lauf" <<<"$erste" || continue
  [ "${PROBE:-0}" = 1 ] || api -X POST "repos/$ZIEL_REPO/actions/runs/$lauf/cancel" >/dev/null
  anzahl=$((anzahl + 1))
done
if [ "$anzahl" -eq 0 ]; then echo "Nichts hängt mehr."; exit 0; fi

# Rot enden, damit GitHub die Mail „fehlgeschlagen“ schickt.
echo "::error::$anzahl Lauf/Läufe warteten über $GRENZE_MIN Minuten und wurden abgebrochen. Läuft die Runner-VM?"
exit 1
