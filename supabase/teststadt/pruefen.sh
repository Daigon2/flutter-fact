#!/usr/bin/env bash
# Prüft laden.sql und entfernen.sql an der lokalen Datenbank (P45).
#
# Aufruf aus dem Projektordner, mit laufendem `supabase db start`:
#   bash supabase/teststadt/pruefen.sh
#
# Spricht nur mit dem Docker-Container der lokalen Supabase, kennt also keine
# andere Datenbank. Seit P75 läuft es auch in der CI, an deren Wegwerf-Datenbank
# (Job `schema` in .github/workflows/gates.yml, D12).
#
# Nie am Live-Projekt (D12). Drei Sperren, siehe docs/rebuild/p45-teststadt.md:
# ziel.sh weist jeden Container außer supabase_db_* und jeden Docker-Dienst außer
# localhost, 127.0.0.1 und ::1 ab, bevor Docker etwas anspricht (Exit 3). psql
# läuft im Container ohne PGHOST und Verwandte. pruefen.sql bricht ab, wenn der
# Server nicht über Socket oder Loopback erreicht wurde.
#
# Exit 0 nur, wenn jede geplante Prüfung lief und bestanden hat. Exit 3: fremdes Ziel.
set -euo pipefail
cd "$(dirname "$0")"
container="${FACT_DB_CONTAINER:-supabase_db_fact}"
# shellcheck source=ziel.sh
. ./ziel.sh
teststadt_ziel_pruefen "$container" || exit 3
# Sonst übersetzt Git Bash /tmp in einen Windows-Pfad.
export MSYS_NO_PATHCONV=1

# Überschreibt die drei Kopien im Container, räumt sie aber nicht weg.
docker exec "$container" mkdir -p /tmp/teststadt
for file in laden.sql entfernen.sql pruefen.sql; do
  docker exec -i "$container" sh -c "cat > /tmp/teststadt/$file" < "${TESTSTADT_DIR:-.}/$file"
done
status=0
# Ohne diese Variablen spricht psql über den Socket im Container und nirgends sonst.
output="$(docker exec "$container" env -u PGHOST -u PGHOSTADDR -u PGPORT -u PGSERVICE -u PGSERVICEFILE -u PGDATABASE \
  psql -U postgres -d postgres -X -q -f /tmp/teststadt/pruefen.sql 2>&1)" || status=$?
printf '%s\n' "$output" | grep -E '^(ok|not ok|1\.\.|#|psql|ERROR)|DETAIL|CONTEXT' || true

planned="$(printf '%s\n' "$output" | sed -n 's/^1\.\.\([0-9]*\)$/\1/p')"
passed="$(printf '%s\n' "$output" | grep -c '^ok ' || true)"
if [ "$status" -ne 0 ] || [ -z "$planned" ] || [ "$planned" != "$passed" ]; then
  echo "FEHLER: ${passed:-0} von ${planned:-?} Prüfungen bestanden, psql-Exit $status"
  exit 1
fi
echo "BESTANDEN: $passed von $planned"
