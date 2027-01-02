# D-01/D-02: lokaler Aufbau und Produktionsabgleich

Stand: 30.12.2026. Nur lesende Abfragen im Live-Projekt `ulnhwlynoecztcykbqtj`;
alle Schreibtests liefen in der lokalen Supabase. Der produktive Stand wurde
durch diese Prüfung nicht verändert.

## Nachweise

- `supabase@2.116.0 db start` und `db reset`: Exit 0; alle 42
  Migrationsdateien angewendet.
- `supabase@2.116.0 test db`: Exit 0; 36 Dateien und 1.692 Tests bestanden.
- `supabase/teststadt/ziel_test.sh`: 23/23, Exit 0.
- `supabase/teststadt/pruefen.sh`: 61/61, Exit 0.
- `tool/backup/sicherung_test.sh`: 26/26, Exit 0. Das sind Skripttests,
  kein produktiver Dump und kein Restore produktiver Daten.
- GitHub-Gates für `main` (`9bf8d0f0`, Lauf 52643461998): erfolgreich.
- Die lokale API samt Auth und Edge Runtime startete mit der CI-Konfiguration.
  Gate 5e wurde hier nicht nochmals ausgeführt, weil auf diesem Mac das
  Flutter-SDK fehlt; der oben genannte GitHub-Lauf enthält Gate 5e.
- Live-Migrationsliste: dieselben 42 Versionen wie im Repository, zuletzt
  `20261223119500_editorial_pictures`. Der Widerspruch zwischen `118000`
  und `119500` ist damit aufgelöst. PR #97 wurde als überholt geschlossen.
- Live-Zählung: 0 Auth-Konten, 0 Fakten, 0 Medien-Einträge, 0 Storage-Dateien,
  0 Kontoschließungen.

## Befunde und Freigaben vor weiteren Inhalten

1. **Bilder:** `20261223119500_editorial_pictures.sql` setzt den Bucket
   `published-media` auf öffentlich. Die frühere Entscheidung in
   `antworten-dairen-2026-12-21.md` verlangt private Dateien mit kurzlebigen
   signierten Links. Dairen hat am 30.12. die private Variante erneut bestätigt.
   Die Function `editor-pictures` ist noch nicht deployed; D-03 wartet auf eine
   neue Korrekturmigration und einen geänderten Auslieferungspfad per PR.
2. **Kontolöschung:** `20261223119000_account_deletion.sql` löscht in
   `clear_sign_in_log` aus Supabase-verwalteten Tabellen `auth.flow_state` und
   `auth.audit_log_entries`. Der übrige Login-Löschweg nutzt die Admin API.
   Vor echten Konten den Vertrag mit Supabase klären und den End-to-End-Test
   mit Storage API ergänzen; Gate 5e startet Storage derzeit ausdrücklich nicht.
3. **Story-Belohnung:** `20261222190000_story_reward.sql` aktiviert 50 Coins
   für eine redaktionell freigegebene eigene Geschichte. Die Zahlung ist
   versioniert. Dairen hat die 50 Coins am 30.12. ausdrücklich freigegeben.
4. **Advisors:** keine Security-Warnung. Der Performance-Advisor meldet zehn
   Mehrfach-Policies für `fact_runtime` (WARN), 17 nicht vollständig durch
   Indizes abgedeckte Fremdschlüssel (INFO) und 64 noch unbenutzte Indizes
   (INFO). Bei leerer Datenbank sind die unbenutzten Indizes kein Beleg für
   überflüssige Indizes. Die doppelten Policies sollten vor größerer Last in
   einer eigenen Migration zusammengeführt und mit pgTAP geprüft werden.
5. **Sicherung:** Ein direkter beziehungsweise Session-Pooler-Zugang für
   `pg_dump` und ein produktiver Restore sind noch nicht nachgewiesen. Für die
   nächtlichen verschlüsselten Dumps hat Dairen am 30.12. ein privates
   GitHub-Repository mit 30 Tagen Aufbewahrung gewählt. D-05 bleibt bis zur
   Einrichtung der Schlüssel, des Repositories und eines echten Restores offen.

Der neuere Entwurf P128 lässt finale Bilder über normale Editor-Aufrufe nicht
mit anderen Bytes überschreiben. Das `service_role` kann den Storage-Pfad
technisch per Upsert ändern; dies ist eine optionale Härtung des privilegierten
Upload-Pfads, kein nachgewiesener Editor-API-Angriff.
