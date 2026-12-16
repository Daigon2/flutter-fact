#!/usr/bin/env bash
# Prüft laden.sql und entfernen.sql an der lokalen Datenbank (P45).
#
# Aufruf aus dem Projektordner, mit laufendem `supabase db start`:
#   bash supabase/teststadt/pruefen.sh
#
# Spricht nur mit dem Docker-Container auf diesem Rechner, kennt also keine andere
# Datenbank. Läuft absichtlich nicht in der CI, siehe docs/rebuild/p45-teststadt.md.
# Exit 0 nur, wenn jede geplante Prüfung lief und bestanden hat.
set -euo pipefail
cd "$(dirname "$0")"
container="${FACT_DB_CONTAINER:-supabase_db_fact}"
# Sonst übersetzt Git Bash /tmp in einen Windows-Pfad.
export MSYS_NO_PATHCONV=1

# Überschreibt die drei Kopien im Container, räumt sie aber nicht weg.
docker exec "$container" mkdir -p /tmp/teststadt
for file in laden.sql entfernen.sql pruefen.sql; do
  docker exec -i "$container" sh -c "cat > /tmp/teststadt/$file" < "${TESTSTADT_DIR:-.}/$file"
done
status=0
output="$(docker exec "$container" psql -U postgres -d postgres -X -q -f /tmp/teststadt/pruefen.sql 2>&1)" || status=$?
printf '%s\n' "$output" | grep -E '^(ok|not ok|1\.\.|#|psql|ERROR)|DETAIL|CONTEXT' || true

planned="$(printf '%s\n' "$output" | sed -n 's/^1\.\.\([0-9]*\)$/\1/p')"
passed="$(printf '%s\n' "$output" | grep -c '^ok ' || true)"
if [ "$status" -ne 0 ] || [ -z "$planned" ] || [ "$planned" != "$passed" ]; then
  echo "FEHLER: ${passed:-0} von ${planned:-?} Prüfungen bestanden, psql-Exit $status"
  exit 1
fi
echo "BESTANDEN: $passed von $planned"
