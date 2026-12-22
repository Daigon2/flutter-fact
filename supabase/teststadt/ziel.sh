# Wohin pruefen.sh sprechen darf (P75, D12): nur an eine Datenbank auf diesem
# Rechner. Eingebunden von pruefen.sh, geprüft von ziel_test.sh.
#
# pruefen.sh kennt keine Verbindungsadresse. Es ruft `docker exec` im Container
# der lokalen Supabase auf, und psql spricht dort über den Unix-Socket. Fremd
# werden kann das Ziel also nur auf zwei Wegen: ein anderer Container
# (FACT_DB_CONTAINER) oder ein entfernter Docker-Dienst (DOCKER_HOST, Docker-Kontext).
# Beides wird hier abgewiesen, bevor irgendein Docker-Befehl etwas anspricht.
# `docker context inspect` liest nur die Einstellung auf diesem Rechner.
#
# Erlaubt sind nur localhost, 127.0.0.1 und ::1, keine anderen Adressen.

# 0, wenn der Rechnername dieser Rechner ist.
teststadt_host_lokal() {
  case "$1" in
    localhost | 127.0.0.1 | ::1 | '[::1]') return 0 ;;
    *) return 1 ;;
  esac
}

# 0, wenn der Docker-Endpunkt auf diesem Rechner liegt. Leer heißt unbekannt.
teststadt_endpunkt_lokal() {
  local rest host
  case "$1" in
    unix://*) return 0 ;;
    # Named Pipes gehen auch über das Netz (//server/pipe/…), lokal ist nur ".".
    npipe:////./pipe/*) return 0 ;;
    tcp://* | http://* | https://*) rest="${1#*://}" ;;
    # ssh://, leer und alles Unbekannte.
    *) return 1 ;;
  esac
  rest="${rest%%/*}"
  # Zugangsdaten vor dem Rechnernamen verschieben das Ziel: 127.0.0.1@fremd.
  case "$rest" in *@*) return 1 ;; esac
  case "$rest" in
    '['*']'*) host="${rest%%]*}]" ;;
    *) host="${rest%%:*}" ;;
  esac
  teststadt_host_lokal "$host"
}

teststadt_abbruch() {
  echo "ABBRUCH: $1" >&2
  echo "pruefen.sh läuft nur an der lokalen Supabase-Datenbank (localhost, 127.0.0.1), nie am Live-Projekt (D12)." >&2
  return 3
}

# 0, wenn Container und Docker-Dienst lokal sind, sonst 3 mit Meldung.
teststadt_ziel_pruefen() {
  local container="$1" endpunkt
  case "$container" in
    supabase_db_*) ;;
    *) teststadt_abbruch "Container \"$container\" ist nicht der der lokalen Supabase (supabase_db_…)."; return 3 ;;
  esac
  case "$container" in
    *[!A-Za-z0-9_.-]*) teststadt_abbruch "Containername \"$container\" enthält unerlaubte Zeichen."; return 3 ;;
  esac
  # Zuerst die Umgebung, ohne Docker zu fragen.
  if [ -n "${DOCKER_HOST:-}" ] && ! teststadt_endpunkt_lokal "$DOCKER_HOST"; then
    teststadt_abbruch "DOCKER_HOST zeigt auf \"$DOCKER_HOST\", nicht auf diesen Rechner."
    return 3
  fi
  endpunkt="$(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null)" || endpunkt=""
  if ! teststadt_endpunkt_lokal "$endpunkt"; then
    teststadt_abbruch "Der Docker-Kontext zeigt auf \"${endpunkt:-unbekannt}\", nicht auf diesen Rechner."
    return 3
  fi
  return 0
}
