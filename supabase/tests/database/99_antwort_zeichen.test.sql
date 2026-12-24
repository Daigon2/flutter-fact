-- Apostrophe und Anführungszeichen in getippten Antworten (E-805).
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

-- Nur fact_runtime darf die Funktion ausführen.
set local role fact_runtime;
select is(private.puzzle_normalize('St George’s'), private.puzzle_normalize('St George''s'),
  'gerader und geschwungener Apostroph sind gleich');
select is(private.puzzle_normalize('St Georges'), private.puzzle_normalize('St George’s'),
  'ohne Apostroph gilt es auch');
select is(private.puzzle_normalize('„Zum Löwen“'), 'zum löwen', 'deutsche Anführungszeichen zählen nicht');
select is(private.puzzle_normalize('"Zum Löwen"'), 'zum löwen', 'gerade auch nicht');
select is(private.puzzle_normalize('’'), '', 'nur ein Zeichen ist keine Antwort');
select is(private.puzzle_normalize('  Drei   Türme! '), '3 türme', 'der Rest bleibt, wie er war');

reset role;
select * from finish();
rollback;
