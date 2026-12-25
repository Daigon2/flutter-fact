#!/usr/bin/env bash
# Prüft sichern.sh und zurueckspielen.sh ohne Datenbank und ohne Docker.
#
#   bash tool/backup/sicherung_test.sh
#
# Docker ist durch eine Shell-Funktion ersetzt, die ihren Aufruf mitschreibt und nichts
# anspricht. Verschlüsselt wird echt, mit einem Wegwerf-Schlüssel. Die Probe mit einer
# echten Datenbank steht in docs/operations/sicherung.md.
# Exit 0 nur, wenn jeder Fall wie erwartet ausgeht.
set -uo pipefail
hier="$(cd "$(dirname "$0")" && pwd)"
ort="$(mktemp -d)"
trap 'rm -rf "$ort"' EXIT
cd "$ort"
mkdir tmp
export TMPDIR="$ort/tmp" FACT_TEST_ORT="$ort"
export PGHOST=db.example.invalid PGUSER=postgres PGPASSWORD=streng-geheim PGSSLMODE=require
export FACT_KEY_PASS=probe
unset FACT_DB_CA

for name in echt fremd; do
  MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:2048 -keyout $name.key -out $name.pem \
    -days 2 -subj /CN=Probe -passout pass:probe 2>/dev/null
done

# Der zweite Aufruf holt die Löschliste. FACT_TEST_FEHLER sagt, welcher Aufruf mittendrin stirbt.
docker() {
  printf '%s\n' "$*" >> "$FACT_TEST_ORT/aufrufe"
  local nummer
  nummer="$(grep -c '^run ' "$FACT_TEST_ORT/aufrufe")"
  cat > "$FACT_TEST_ORT/eingang$nummer"
  if [ "$nummer" = 2 ]; then echo '-- Ende 2026-12-25T03:00:00Z'; else echo Daten; fi
  [ "$nummer" != "${FACT_TEST_FEHLER:-0}" ]
}
export -f docker

fehler=0
faelle=0
# pruefe <Beschreibung> <Befehl …>: besteht, wenn der Befehl 0 liefert.
pruefe() {
  local was="$1"
  shift
  faelle=$((faelle + 1))
  if "$@"; then
    echo "ok $faelle $was"
  else
    echo "not ok $faelle $was"
    fehler=$((fehler + 1))
  fi
}
neu() { rm -rf aufrufe eingang* aus; }
sichern() { bash "$hier/sichern.sh" echt.pem aus > ausgabe 2>&1; }
zurueck() { bash "$hier/zurueckspielen.sh" "$@" > ausgabe 2>&1; }
nicht() { ! "$@"; }
dateien() { [ "$(find aus -type f 2>/dev/null | wc -l)" -eq "$1" ]; }
ohne_docker() { [ ! -e aufrufe ]; }
nichts_offen() { [ -z "$(ls -A tmp)" ]; }

neu
pruefe 'Sichern gelingt' sichern
pruefe 'und legt genau zwei Dateien ab' dateien 2
pruefe 'das Passwort steht in keinem Aufruf' nicht grep -q streng-geheim aufrufe
pruefe 'und in keiner Ausgabe' nicht grep -q streng-geheim ausgabe
pruefe 'die Dateien sind verschlüsselt' nicht grep -rq 'Daten\|Ende' aus
cp aus/fact-*.cms gut.cms
cp aus/loeschliste-*.cms liste.cms

for nummer in 1 2; do
  neu
  export FACT_TEST_FEHLER=$nummer
  pruefe "Bricht Aufruf $nummer mittendrin ab, endet das Sichern mit Fehler" nicht sichern
  pruefe 'und es bleibt keine Datei liegen' dateien 0
done
unset FACT_TEST_FEHLER

neu
pruefe 'Ohne Zertifikat der Datenbank und ohne PGSSLMODE läuft nichts' \
  nicht env -u PGSSLMODE bash "$hier/sichern.sh" echt.pem aus 2> /dev/null
pruefe 'auch kein Docker' ohne_docker

neu
pruefe 'Zurückspielen gelingt' zurueck gut.cms liste.cms echt.key
pruefe 'und übergibt Sicherung und Löschliste' \
  test "$(tar -tf eingang1 2>/dev/null | tr '\n' ' ')" = 'sicherung.tar loeschliste.sql '
pruefe 'der Klartext ist danach weg' nichts_offen

groesse="$(wc -c < gut.cms)"
head -c $((groesse - 5)) gut.cms > kurz.cms
{ head -c $((groesse - 1)) gut.cms; printf 'x'; } > anders.cms
abgelehnt() {
  neu
  pruefe "$1 wird abgelehnt" nicht zurueck "$2" "$3" "$4"
  pruefe 'bevor Docker etwas bekommt' ohne_docker
  pruefe 'und der Klartext ist weg' nichts_offen
}
abgelehnt 'Eine abgeschnittene Sicherung' kurz.cms liste.cms echt.key
abgelehnt 'Eine veränderte Sicherung' anders.cms liste.cms echt.key
abgelehnt 'Ein fremder Schlüssel' gut.cms liste.cms fremd.key
abgelehnt 'Eine unvollständige Löschliste' gut.cms gut.cms echt.key

echo "1..$faelle"
if [ "$fehler" -ne 0 ]; then
  echo "FEHLER: $fehler von $faelle Fällen falsch"
  exit 1
fi
echo "BESTANDEN: $faelle von $faelle"
