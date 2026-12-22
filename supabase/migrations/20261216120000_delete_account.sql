begin;
-- 016 (P14): absichtlich leer seit P91 (22.12.2026).
--
-- Hier stand bis 21.12.2026 „Konto löschen aus der App“: die Rolle fact_eraser,
-- eine Ausnahme in fünfzehn Wächtern, private.delete_my_account und
-- public.delete_my_account, die direkt aus auth.* löschten. Dairen hat diesen
-- Weg für die Produktion abgelehnt (D10, PR #72). Die Datei war nie live; die
-- Produktion steht auf 20261212084716. Deshalb wurde sie an Ort und Stelle
-- geleert, statt den Weg später mit einer zweiten Migration zurückzubauen. Der
-- Dateiname bleibt, damit die Reihenfolge aller wartenden Dateien gleich bleibt.
--
-- Nichts von hier gibt es mehr: keine Rolle, keine Zeilenregeln, keine
-- gelockerten Spalten (published_by, created_by, planned_by bleiben Pflicht),
-- keine Ausnahme in einem Wächter. 60_konto_loeschen.test.sql prüft das.
--
-- Der neue Weg kommt über die Admin-API, sobald Dairen den Vertrag festlegt
-- (P79). Was der alte Entwurf gelernt hat, steht für ihn in
-- docs/rebuild/p91-einspielbarer-stand.md und docs/rebuild/p14-konto-loeschen.md.
commit;
