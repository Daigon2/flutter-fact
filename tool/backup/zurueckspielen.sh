#!/usr/bin/env bash
# Spielt eine Sicherung in eine leere FACT-Datenbank zurück und vergleicht sie mit
# ihrer Prüfliste. Anleitung: docs/operations/sicherung.md.
#
#   bash tool/backup/zurueckspielen.sh <fact-….cms> <loeschliste-….cms> <privater Schlüssel>
#
# Das Ziel kommt aus der Umgebung wie bei sichern.sh. Es muss leer sein und genau die
# Migrationen haben, die auch in der Sicherung stehen. Nimm immer die neueste Löschliste:
# Sie schließt die Konten wieder, die nach der Sicherung gelöscht wurden.
#
# Alles läuft in einer Transaktion. Passt eine Zahl nicht, bleibt das Ziel, wie es war.
# Das Passwort des Schlüssels fragt OpenSSL ab, oder es steht in FACT_KEY_PASS.
set -euo pipefail
aufruf='Aufruf: zurueckspielen.sh <fact-….cms> <loeschliste-….cms> <privater Schlüssel>'
sicherung="${1:?$aufruf}"
liste="${2:?$aufruf}"
schluessel="${3:?$aufruf}"
bild="${FACT_PG_IMAGE:-public.ecr.aws/supabase/postgres:17.6.1.165}"
: "${PGHOST:?fehlt}" "${PGUSER:?fehlt}" "${PGPASSWORD:?fehlt}"
export PGHOST PGUSER PGPASSWORD PGPORT="${PGPORT:-5432}" PGDATABASE="${PGDATABASE:-postgres}"
if [ -n "${FACT_DB_CA:-}" ]; then
  export FACT_DB_CA PGSSLMODE=verify-full
else
  export FACT_DB_CA='' PGSSLMODE="${PGSSLMODE:?FACT_DB_CA fehlt}"
fi

# Der Klartext liegt nur so lange hier, bis der Container ihn hat.
umask 077
klar="$(mktemp -d)"
trap 'rm -rf "$klar"' EXIT
trap 'exit 1' INT TERM

# Ob die Datei verändert wurde, weiß OpenSSL erst am Ende. Deshalb zuerst ganz
# entschlüsseln und erst dann etwas damit tun.
entschluesseln() {
  openssl cms -decrypt -binary -inform DER -inkey "$schluessel" \
    ${FACT_KEY_PASS:+-passin env:FACT_KEY_PASS} -in "$1" -out "$2" && return
  echo "FEHLER: $1 ist beschädigt, oder der Schlüssel passt nicht. Nichts wurde eingespielt." >&2
  exit 1
}
entschluesseln "$sicherung" "$klar/sicherung.tar"
entschluesseln "$liste" "$klar/loeschliste.sql"
tail -n 1 "$klar/loeschliste.sql" | grep -q '^-- Ende 2' || {
  echo 'FEHLER: Die Löschliste ist nicht vollständig.' >&2
  exit 1
}

read -r -d '' einspielen <<'INNEN' || true
set -euo pipefail
mkdir /tmp/sicherung; cd /tmp/sicherung
tar -xf -; tar -xf sicherung.tar
if [ -n "$FACT_DB_CA" ]; then
  printf '%s\n' "$FACT_DB_CA" > /tmp/ca.pem; export PGSSLROOTCERT=/tmp/ca.pem
fi
sql() { psql -X -q -A -t -v ON_ERROR_STOP=1 "$@"; }
abbruch() { echo "FEHLER: $1" >&2; exit 1; }

ende="$(tail -n 1 loeschliste.sql)"
[[ "${ende#-- Ende }" < "$(cat stand.txt)" ]] && abbruch 'Die Löschliste ist älter als die Sicherung. Nimm die neueste.'
sql -c 'select version from supabase_migrations.schema_migrations order by version' |
  diff -U 0 migrationen.txt - >&2 || abbruch 'Das Ziel hat andere Migrationen als die Sicherung (- Sicherung, + Ziel).'
[ "$(sql -c 'select (select count(*) from auth.users) + (select count(*) from app.facts)')" = 0 ] ||
  abbruch 'Im Ziel gibt es schon Konten oder Geschichten. Zurückspielen geht nur in eine leere Datenbank.'

# Der Aufbau kommt aus den Migrationen. Hat jemand live von Hand etwas geändert, fehlt es im
# Ziel und steht nur in der Sicherung. Das hält nichts auf, soll aber jemand ansehen.
aufbau() { pg_restore -s -n app -n private -n public -n auth -n storage -f - "$1" | grep -vE '^(--|\\|$)' | sort; }
pg_dump -Fc -s -n app -n private -n public -n auth -n storage -f ziel.dump
diff -U 0 <(aufbau daten.dump) <(aufbau ziel.dump) > aufbau.txt ||
  { echo 'HINWEIS: Der Aufbau weicht ab (- Sicherung, + Ziel):'; head -n 40 aufbau.txt; } >&2

pg_restore --data-only -f daten.sql daten.dump
# Was die Migrationen selbst eintragen, steht auch in der Sicherung und muss vorher weg.
cut -d'|' -f1 pruefliste.txt | paste -sd, | sed 's/^/truncate /; s/$/;/' > leeren.sql
sql <<'SQL'
set statement_timeout = 0;
begin;
-- Schaltet Trigger und Fremdschlüssel ab. Die Fremdschlüssel prüft der Block weiter unten.
set local session_replication_role = replica;
\i leeren.sql
\o /dev/null
\i daten.sql
\o ist.txt
\i pruefliste.sql
\o
\! diff -U 0 pruefliste.txt ist.txt >&2 && touch gleich.txt
do $$
declare f record; v_lose bigint;
begin
  for f in
    select k.conname, k.conrelid::regclass as kind, k.confrelid::regclass as ziel,
      string_agg(format('k.%I = z.%I', a.attname, b.attname), ' and ') as paare,
      string_agg(format('k.%I is not null', a.attname), ' and ') as belegt
    from pg_constraint k
    cross join lateral unnest(k.conkey, k.confkey) as s(von, nach)
    join pg_attribute a on a.attrelid = k.conrelid and a.attnum = s.von
    join pg_attribute b on b.attrelid = k.confrelid and b.attnum = s.nach
    where k.contype = 'f' and k.connamespace::regnamespace::text in ('app', 'private', 'public', 'auth', 'storage')
    group by k.oid
  loop
    execute format('select count(*) from %s k where %s and not exists (select 1 from %s z where %s)',
      f.kind, f.belegt, f.ziel, f.paare) into v_lose;
    if v_lose > 0 then raise exception '% Zeilen in % zeigen ins Leere (%)', v_lose, f.kind, f.conname; end if;
  end loop;
end $$;
-- Ab hier mit scharfen Triggern: Wer seitdem gelöscht wurde, wird wieder geschlossen.
set local session_replication_role = origin;
\o konten.txt
\i loeschliste.sql
\o
\set gleich `[ -e gleich.txt ] && echo ja || echo nein`
select case when :'gleich' = 'ja' then 'commit' else 'rollback' end as schluss \gset
:schluss;
SQL
[ -e gleich.txt ] || abbruch 'Die Daten passen nicht zur Prüfliste (- Sicherung, + Ziel). Alles wurde zurückgenommen.'
echo "Zurückgespielt: Stand $(cat stand.txt), $(wc -l < pruefliste.txt) Tabellen stimmen mit der Prüfliste überein."
echo 'Löschliste angewendet:'; sort konten.txt | uniq -c
INNEN

tar -cf - -C "$klar" sicherung.tar loeschliste.sql |
  MSYS_NO_PATHCONV=1 docker run --rm -i --init --entrypoint bash -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD \
    -e PGDATABASE -e PGSSLMODE -e FACT_DB_CA "$bild" -c "$einspielen"
echo 'FERTIG. Es fehlen noch die Schritte von Hand, siehe docs/operations/sicherung.md.'
