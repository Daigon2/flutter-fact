#!/usr/bin/env bash
# Sichert die FACT-Datenbank verschlüsselt. Anleitung: docs/operations/sicherung.md.
#
#   bash tool/backup/sichern.sh <Zertifikat> <Ordner>
#
# Zugang nur aus der Umgebung: PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE, und
# FACT_DB_CA mit dem Text des Supabase-Zertifikats, damit niemand sich als Datenbank
# ausgeben kann. Fehlt es, muss PGSSLMODE ausdrücklich gesetzt sein.
#
# Im Ordner entstehen zwei Dateien: fact-<Zeit>.cms und loeschliste-<Zeit>.cms. Der
# Klartext bleibt in einem Wegwerf-Container und liegt nie auf diesem Rechner. Lesen
# kann die Dateien nur, wer den privaten Schlüssel zum Zertifikat hat.
#
# Exit 0 nur, wenn der Abzug vollständig ist und Zeile für Zeile zur Prüfliste passt.
set -euo pipefail
zertifikat="${1:?Aufruf: sichern.sh <Zertifikat> <Ordner>}"
ordner="${2:?Aufruf: sichern.sh <Zertifikat> <Ordner>}"
hier="$(cd "$(dirname "$0")" && pwd)"
bild="${FACT_PG_IMAGE:-public.ecr.aws/supabase/postgres:17.6.1.165}"
: "${PGHOST:?fehlt}" "${PGUSER:?fehlt}" "${PGPASSWORD:?fehlt}"
export PGHOST PGUSER PGPASSWORD PGPORT="${PGPORT:-5432}" PGDATABASE="${PGDATABASE:-postgres}"
if [ -n "${FACT_DB_CA:-}" ]; then
  export FACT_DB_CA PGSSLMODE=verify-full
else
  export FACT_DB_CA='' PGSSLMODE="${PGSSLMODE:?FACT_DB_CA fehlt}"
fi

mkdir -p "$ordner"
zeit="$(date -u +%Y-%m-%dT%H%MZ)"
daten="$ordner/fact-$zeit.cms"
liste="$ordner/loeschliste-$zeit.cms"
fertig=nein
trap '[ "$fertig" = ja ] || rm -f "$daten" "$liste"' EXIT
trap 'exit 1' INT TERM

# Befehl im Wegwerf-Container ausführen, Ausgabe verschlüsselt in eine Datei schreiben.
verschluesselt() {
  local ziel="$1" befehl="$2"
  MSYS_NO_PATHCONV=1 docker run --rm -i --init --entrypoint bash -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD \
    -e PGDATABASE -e PGSSLMODE -e FACT_DB_CA "$bild" -c "$anfang$befehl" |
    openssl cms -encrypt -binary -stream -aes-256-gcm -outform DER \
      -recip "$zertifikat" -keyopt rsa_padding_mode:oaep -out "$ziel"
}

anfang='
set -euo pipefail
mkdir /tmp/sicherung; cd /tmp/sicherung
if [ -n "$FACT_DB_CA" ]; then
  printf "%s\n" "$FACT_DB_CA" > /tmp/ca.pem; export PGSSLROOTCERT=/tmp/ca.pem
fi
sql() { psql -X -q -A -t -v ON_ERROR_STOP=1 "$@"; }
abbruch() { echo "FEHLER: $1" >&2; exit 1; }
'

# Prüfliste und Abzug sehen denselben Augenblick (--snapshot), auch wenn gerade jemand
# etwas einsammelt. fertig.txt entsteht nur, wenn pg_dump ohne Fehler endet.
read -r -d '' abzug <<'INNEN' || true
cat > pruefliste.sql
sql >&2 <<'SQL'
set statement_timeout = 0; set idle_in_transaction_session_timeout = 0;
begin isolation level repeatable read read only;
select pg_export_snapshot() as schnappschuss \gset
\setenv SCHNAPPSCHUSS :schnappschuss
\o stand.txt
select to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"');
\o migrationen.txt
select version from supabase_migrations.schema_migrations order by version;
\o fremd.txt
select c.oid::regclass from pg_class c join pg_namespace n on n.oid = c.relnamespace
where c.relkind in ('r', 'p') and pg_get_userbyid(c.relowner) = 'postgres'
  and n.nspname not in ('app', 'private', 'public', 'supabase_migrations');
\o pruefliste.txt
\i pruefliste.sql
\o
\! pg_dump -Fc --snapshot="$SCHNAPPSCHUSS" -n app -n private -n public -n auth -n storage -n supabase_migrations --exclude-table-data='supabase_migrations.*' --exclude-table-data=auth.schema_migrations --exclude-table-data=storage.migrations --exclude-table-data=storage.buckets_vectors --exclude-table-data=storage.vector_indexes -f daten.dump && touch fertig.txt
commit;
SQL
[ -e fertig.txt ] || abbruch 'pg_dump ist gescheitert.'
rm fertig.txt
[ ! -s fremd.txt ] || abbruch "Tabellen in einem Schema, das niemand sichert: $(tr '\n' ' ' < fremd.txt)"
rm fremd.txt
[ -s migrationen.txt ] || abbruch 'Die Datenbank hat keine Migrationen.'
for tabelle in auth.users app.facts; do
  grep -q "^$tabelle|[1-9]" pruefliste.txt || abbruch "$tabelle ist leer, das ist nicht die FACT-Datenbank."
done
# Den fertigen Abzug noch einmal lesen und seine Zeilen zählen.
pg_restore --data-only -f - daten.dump | awk '
  drin && $0 == "\\." { print name "|" n; drin = 0; next }
  drin { n++; next }
  /^COPY / { name = $2; n = 0; drin = 1 }' | sort > im_abzug.txt
cut -d'|' -f1,2 pruefliste.txt | sort | diff - im_abzug.txt >&2 || abbruch 'Abzug und Prüfliste passen nicht zusammen.'
rm im_abzug.txt
awk -F'|' -v byte="$(wc -c < daten.dump)" '{ z += $2 } END { print NR " Tabellen, " z " Zeilen, " byte " Byte" }' pruefliste.txt >&2
tar -cf - stand.txt migrationen.txt pruefliste.sql pruefliste.txt daten.dump
INNEN

# Wer sein Konto gelöscht hat, als fertige Befehle. Die letzte Zeile beweist, dass die
# Liste ganz ist, auch wenn noch niemand darauf steht.
read -r -d '' loeschliste <<'INNEN' || true
sql -c "select format('select private.close_account(%L, ''restore'', null, %L);', user_id, remove_stories)
    from private.account_closures order by closed_at" \
  -c "select '-- Ende ' || to_char(now() at time zone 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"')"
INNEN

verschluesselt "$daten" "$abzug" < "$hier/pruefliste.sql"
verschluesselt "$liste" "$loeschliste" < /dev/null

# OpenSSL verschlüsselt auch riesige Dateien, entschlüsselt aber keine über 1,5 GB
# (gemessen mit 3.5.6). Vorher aufhören, statt etwas Unlesbares aufzuheben.
if [ "$(wc -c < "$daten")" -gt 1400000000 ]; then
  echo 'FEHLER: Die Sicherung ist zu groß, um sie wieder zu entschlüsseln.' >&2
  exit 1
fi
fertig=ja
echo "GESICHERT: $daten und $liste"
