begin;
-- 019 (P47, J24): Ein gelöstes Rätsel zahlt 10 Münzen, keine XP und keine Punkte.
-- Entschieden am 16.12.2026, Hintergrund in docs/rebuild/p13-raetsel-auswertung.md.
--
-- Nur eine Einstellung. Dass jedes Konto je Rätsel höchstens einmal bezahlt wird,
-- sichern die Schlüssel aus 20261216110000. Was vorher gelöst wurde, zahlt nicht
-- nach. Version 1 ist die ausgeschaltete Regel von dort; steht eine andere da, hat
-- jemand den Betrag schon von Hand gesetzt, und die Migration bricht ab.
select private.configure_puzzle_reward_rule(10,0,0,1,'J24: 10 coins per solved puzzle, no XP, no score (owner decision 2026-12-16)','70000000-0000-4000-8000-000000000047');
commit;
