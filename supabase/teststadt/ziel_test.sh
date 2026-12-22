#!/usr/bin/env bash
# Prüft die Zielsperre aus ziel.sh (P75, D12), ohne Datenbank und ohne Docker.
#
# Aufruf aus dem Projektordner:
#   bash supabase/teststadt/ziel_test.sh
#
# Docker ist hier durch eine Shell-Funktion ersetzt, die jeden Aufruf mitschreibt
# und nichts anspricht. So ist belegt, dass ein fremdes Ziel abgewiesen wird,
# bevor pruefen.sh irgendeinen Docker-Befehl absetzt. Kein Fall hier kontaktiert
# einen Rechner; die fremden Namen enden auf .invalid und existieren nie.
# Exit 0 nur, wenn jeder Fall wie erwartet ausgeht.
set -uo pipefail
cd "$(dirname "$0")"
# shellcheck source=ziel.sh
. ./ziel.sh

protokoll="$(mktemp)"
trap 'rm -f "$protokoll"' EXIT
export TESTSTADT_PROTOKOLL="$protokoll"
export TESTSTADT_ENDPUNKT=""
docker() {
  printf '%s\n' "$*" >> "$TESTSTADT_PROTOKOLL"
  if [ "${1:-}" = context ] && [ "${2:-}" = inspect ]; then
    [ -n "$TESTSTADT_ENDPUNKT" ] || return 1
    printf '%s\n' "$TESTSTADT_ENDPUNKT"
    return 0
  fi
  echo "docker $* wurde im Test aufgerufen" >&2
  return 99
}
export -f docker

fehler=0
faelle=0

# fall <erwarteter Exit> <Container> <DOCKER_HOST oder -> <Kontext-Endpunkt> <Beschreibung>
fall() {
  local erwartet="$1" container="$2" host="$3" endpunkt="$4" was="$5" exit
  faelle=$((faelle + 1))
  : > "$protokoll"
  (
    if [ "$host" = - ]; then unset DOCKER_HOST; else export DOCKER_HOST="$host"; fi
    export TESTSTADT_ENDPUNKT="$endpunkt"
    teststadt_ziel_pruefen "$container" 2>/dev/null
  )
  exit=$?
  if [ "$exit" -ne "$erwartet" ]; then
    echo "not ok $faelle $was: Exit $exit statt $erwartet"
    fehler=$((fehler + 1))
  elif [ "$erwartet" -ne 0 ] && [ "$host" != - ] && [ -s "$protokoll" ]; then
    # Ein fremdes DOCKER_HOST wird abgewiesen, ohne Docker überhaupt zu fragen.
    echo "not ok $faelle $was: Docker wurde trotzdem gerufen: $(tr '\n' ' ' < "$protokoll")"
    fehler=$((fehler + 1))
  else
    echo "ok $faelle $was"
  fi
}

lokal=unix:///var/run/docker.sock
desktop=npipe:////./pipe/dockerDesktopLinuxEngine

# Zugelassen
fall 0 supabase_db_fact - "$lokal" "lokaler Socket, wie in der CI"
fall 0 supabase_db_fact - "$desktop" "Docker Desktop unter Windows"
fall 0 supabase_db_fact tcp://127.0.0.1:2375 tcp://127.0.0.1:2375 "DOCKER_HOST 127.0.0.1"
fall 0 supabase_db_fact tcp://localhost:2375 tcp://localhost:2375 "DOCKER_HOST localhost"
fall 0 supabase_db_fact 'tcp://[::1]:2375' 'tcp://[::1]:2375' "DOCKER_HOST ::1"
fall 0 supabase_db_other_worktree - "$lokal" "anderer lokaler Supabase-Container"

# Abgewiesen: fremder Docker-Dienst über die Umgebung
fall 3 supabase_db_fact tcp://db.example.invalid:5432 "$lokal" "fremder Rechner in DOCKER_HOST"
fall 3 supabase_db_fact postgresql://postgres@db.example.invalid:5432/postgres "$lokal" "Datenbank-URL in DOCKER_HOST"
fall 3 supabase_db_fact tcp://localhost.example.invalid:2375 "$lokal" "localhost als Vorsilbe eines fremden Namens"
fall 3 supabase_db_fact tcp://127.0.0.1@db.example.invalid:2375 "$lokal" "127.0.0.1 als Benutzername vor fremdem Rechner"
fall 3 supabase_db_fact 'tcp://[::1]@db.example.invalid:2375' "$lokal" "[::1] als Benutzername vor fremdem Rechner"
fall 3 supabase_db_fact 'tcp://db.example.invalid#@127.0.0.1' "$lokal" "Raute vor 127.0.0.1"
fall 3 supabase_db_fact tcp://127.0.0.2:2375 "$lokal" "andere Loopback-Adresse"
fall 3 supabase_db_fact ssh://janek@localhost "$lokal" "ssh, auch an localhost"
fall 3 supabase_db_fact npipe:////buildhost.invalid/pipe/docker_engine "$lokal" "Named Pipe auf fremdem Rechner"

# Abgewiesen: fremder Docker-Dienst über den Kontext
fall 3 supabase_db_fact - tcp://10.0.0.5:2375 "Kontext zeigt auf fremde Adresse"
fall 3 supabase_db_fact - ssh://ci@db.example.invalid "Kontext über ssh"
fall 3 supabase_db_fact - "" "Kontext unbekannt"

# Abgewiesen: falscher Container
fall 3 fact_live - "$lokal" "Container ohne supabase_db_"
fall 3 'supabase_db_fact;true' - "$lokal" "Containername mit Steuerzeichen"
fall 3 '' - "$lokal" "leerer Containername"

# Ganz durch pruefen.sh: das fremde Ziel endet mit Exit 3, und kein einziger
# Docker-Befehl ist abgesetzt worden, also auch kein docker exec.
faelle=$((faelle + 1))
: > "$protokoll"
DOCKER_HOST=tcp://db.example.invalid:5432 TESTSTADT_ENDPUNKT="$lokal" bash ./pruefen.sh > /dev/null 2>&1
exit=$?
if [ "$exit" -eq 3 ] && [ ! -s "$protokoll" ]; then
  echo "ok $faelle pruefen.sh weist fremdes DOCKER_HOST vor jedem Docker-Aufruf ab"
else
  echo "not ok $faelle pruefen.sh: Exit $exit, Docker-Aufrufe: $(tr '\n' ' ' < "$protokoll")"
  fehler=$((fehler + 1))
fi

faelle=$((faelle + 1))
: > "$protokoll"
FACT_DB_CONTAINER=fact_live TESTSTADT_ENDPUNKT="$lokal" bash ./pruefen.sh > /dev/null 2>&1
exit=$?
if [ "$exit" -eq 3 ] && ! grep -q '^exec' "$protokoll"; then
  echo "ok $faelle pruefen.sh weist fremden Container vor docker exec ab"
else
  echo "not ok $faelle pruefen.sh: Exit $exit, Docker-Aufrufe: $(tr '\n' ' ' < "$protokoll")"
  fehler=$((fehler + 1))
fi

echo "1..$faelle"
if [ "$fehler" -ne 0 ]; then
  echo "FEHLER: $fehler von $faelle Fällen falsch"
  exit 1
fi
echo "BESTANDEN: $faelle von $faelle"
