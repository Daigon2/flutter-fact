-- TESTSTADT ENTFERNEN (P45). Anleitung: docs/rebuild/p45-teststadt.md
--
-- NIE GEGEN DAS LIVE-PROJEKT (D12, Dairen am 21.12.2026). Läuft nur über
-- supabase/teststadt/pruefen.sh an einer lokalen oder Wegwerf-Datenbank, dort in
-- einer Transaktion, die am Ende zurückgenommen wird. Nie als Migration, nie aus
-- der App. Wer es woanders einsetzen will, braucht erst eine neue Entscheidung
-- von Dairen und Janek; die Anleitung für das echte Projekt nach E4 gilt nicht mehr.
-- Braucht die Migrationen aus Frage D2.
--
-- Was es tut: löscht die Stadt teststadt-goettingen mit allem, was Konten dort
-- gesammelt, gemerkt, gelöst, gekauft und kommentiert haben. Münzen, XP und Punkte aus der
-- Teststadt werden abgezogen, dort bezahlte Hinweise erstattet. Wer Münzen aus
-- der Teststadt schon woanders ausgegeben hat, behält das Gekaufte und steht bei
-- null statt im Minus; der Rest steht als Korrektur im Münzjournal.
-- Was es nicht anfasst: jede andere Stadt, die Kategorien, die Konten und das
-- Protokoll private.audit_log.
--
-- Wie es an den Wächtern vorbeikommt: Veröffentlichtes ist unveränderlich und
-- Journale sind nur zum Anhängen. Das Skript schaltet genau die zwanzig Wächter
-- unten in v_waechter für die Dauer seiner eigenen Transaktion ab. Dabei sind die
-- Tabellen für andere Schreibende gesperrt, niemand sonst kommt also durch. Die
-- Fremdschlüssel bleiben an: zeigt noch etwas auf die Teststadt, das hier nicht
-- vorkommt, bricht das Skript ab. Neue Rechte entstehen nicht.
--
-- Zweimal ausführen schadet nicht. Das ganze Skript ist eine Anweisung: geht etwas
-- schief, ist nichts davon geschehen und jeder Wächter steht wie vorher.

do $teststadt$
declare
  v_city uuid; v_facts bigint[]; v_puzzles uuid[]; v_versions uuid[]; v_konten uuid[];
  v_claims uuid[]; v_sources uuid[]; v_cause_claims uuid[]; v_wallet bigint[];
  v_fehlt text; v_fremd text; v_vorher text; v_nachher text; r record;
  n_konten bigint; n_gesammelt bigint; n_geloest bigint; n_gekappt bigint;
  v_waechter constant text[][] := array[
    ['app.facts', 'fact_guard'], ['app.fact_texts', 'fact_text_guard'],
    ['app.fact_external_ids', 'fact_external_guard'], ['app.fact_sources', 'fact_source_guard'],
    ['app.fact_navigation_hints', 'fact_hint_guard'], ['private.fact_revisions', 'revision_append_only'],
    ['app.puzzles', 'puzzle_identity_guard'], ['app.puzzle_versions', 'puzzle_version_guard'],
    ['app.puzzle_texts', 'puzzle_text_guard'], ['app.puzzle_choices', 'puzzle_choice_guard'],
    ['private.puzzle_solutions', 'puzzle_solution_guard'], ['private.puzzle_hints', 'puzzle_hint_guard'],
    ['app.puzzle_attempts', 'puzzle_attempt_immutable'], ['app.puzzle_hint_purchases', 'puzzle_hint_purchase_immutable'],
    ['private.command_receipts', 'receipts_append_only'], ['private.reward_claims', 'reward_claim_immutable'],
    ['private.reward_sources', 'reward_sources_immutable'], ['private.reward_cause_claims', 'reward_cause_claims_immutable'],
    ['private.wallet_entries', 'wallet_journal_immutable'], ['private.progress_entries', 'progress_journal_immutable']];
begin
perform set_config('lock_timeout', '5s', true);
if current_user <> 'postgres' then
  raise exception 'Abbruch: bitte als Rolle postgres ausführen, nicht als %.', current_user;
end if;
perform pg_advisory_xact_lock(hashtextextended('fact.teststadt', 0));

select string_agg(name, ', ' order by name) into v_fehlt from (values
  ('20261216110000_puzzle_answers', to_regclass('app.puzzle_attempts') is not null),
  ('20261216130000_puzzle_hints', to_regclass('app.puzzle_hint_purchases') is not null),
  ('20261223120000_comments', to_regclass('app.fact_comments') is not null)
) m(name, da) where not da;
if v_fehlt is not null then
  raise exception 'Abbruch: diese Migrationen fehlen noch: %.', v_fehlt;
end if;

select id into v_city from app.cities where slug = 'teststadt-goettingen';
if v_city is null then
  raise notice 'Keine Teststadt da, nichts zu tun.';
  return;
end if;
if not exists (select 1 from private.audit_log where action = 'test_city_loaded' and entity_id = v_city::text) then
  raise exception 'Abbruch: die Stadt teststadt-goettingen stammt nicht aus laden.sql.';
end if;

-- Ab hier schreibt niemand mehr in diese Tabellen, bis das Skript fertig ist.
-- Wer gerade schreibt, wird abgewartet, höchstens fünf Sekunden.
lock table app.cities, app.city_texts, app.city_aliases, app.city_zones, app.account_preferences,
  app.facts, app.fact_texts, app.fact_external_ids, app.fact_sources, app.fact_navigation_hints, app.fact_media, private.fact_revisions,
  app.fact_submissions, app.medal_definitions, app.daily_stories, app.collected_facts, app.saved_facts,
  app.puzzles, app.puzzle_versions, app.puzzle_texts, app.puzzle_choices, private.puzzle_solutions, private.puzzle_hints,
  app.puzzle_attempts, app.puzzle_hint_purchases, private.command_receipts,
  private.reward_claims, private.reward_sources, private.reward_cause_claims, private.wallet_entries, private.progress_entries,
  app.wallet_balances, app.progress_totals, app.user_medals, app.user_medal_showcase,
  app.fact_comments, app.fact_likes, app.comment_news_seen in share row exclusive mode;

-- Was gehört zur Teststadt? Alles Weitere unten hängt nur an diesen Listen.
select coalesce(array_agg(id), '{}') into v_facts from app.facts where city_id = v_city;
select coalesce(array_agg(id), '{}') into v_puzzles from app.puzzles where fact_id = any(v_facts);
select coalesce(array_agg(id), '{}') into v_versions from app.puzzle_versions where puzzle_id = any(v_puzzles);
select coalesce(array_agg(id), '{}') into v_claims from private.reward_claims where fact_id = any(v_facts);
select coalesce(array_agg(id), '{}') into v_sources from private.reward_sources where puzzle_id = any(v_puzzles) or comment_fact_id = any(v_facts);
select coalesce(array_agg(id), '{}') into v_cause_claims from private.reward_cause_claims where source_id = any(v_sources);
-- Verdientes, dort bezahlte Hinweise und deren Erstattungen.
select coalesce(array_agg(w.id), '{}') into v_wallet from private.wallet_entries w
  where w.claim_id = any(v_claims) or w.cause_claim_id = any(v_cause_claims)
    or w.id in (select wallet_entry_id from app.puzzle_hint_purchases where puzzle_id = any(v_puzzles));
select v_wallet || coalesce(array_agg(w.id), '{}') into v_wallet from private.wallet_entries w where w.reversal_of = any(v_wallet);

-- Hat jemand eigenen Inhalt in die Teststadt gelegt? Darüber entscheidet ein
-- Mensch und nicht dieses Skript.
select string_agg(anzahl || ' ' || was, ', ') into v_fremd from (
  select count(*) as anzahl, 'Fakten, die nicht aus laden.sql stammen' as was from app.facts f
    where f.id = any(v_facts) and not exists (select 1 from app.fact_external_ids x where x.fact_id = f.id and x.source_system = 'fact_teststadt')
  union all select count(*), 'Einreichungen' from app.fact_submissions s
    where s.target_fact_id = any(v_facts) or s.draft_payload ->> 'city_id' = v_city::text
      or s.id in (select submission_id from private.fact_revisions where fact_id = any(v_facts))
  union all select count(*), 'Medaillen' from app.medal_definitions where city_id = v_city
  union all select count(*), 'Tagesgeschichten' from app.daily_stories where city_id = v_city or fact_id = any(v_facts)
  union all select count(*), 'Bilder an Fakten' from app.fact_media where fact_id = any(v_facts)
) x where anzahl > 0;
if v_fremd is not null then
  raise exception 'Abbruch: an der Teststadt hängt fremder Inhalt: %. Bitte mit Dairen klären.', v_fremd;
end if;

select coalesce(array_agg(distinct user_id), '{}') into v_konten from (
  select user_id from app.collected_facts where fact_id = any(v_facts)
  union all select user_id from app.saved_facts where fact_id = any(v_facts)
  union all select user_id from app.puzzle_attempts where puzzle_id = any(v_puzzles)
  union all select user_id from app.puzzle_hint_purchases where puzzle_id = any(v_puzzles)) k;
n_konten := cardinality(v_konten);
select count(*) into n_geloest from app.puzzle_attempts where puzzle_id = any(v_puzzles) and correct;

-- Wächter aus ------------------------------------------------------------------
select string_agg(tgrelid::text || tgname || tgenabled::text, ',' order by tgrelid, tgname) into v_vorher from pg_trigger
  where not tgisinternal;
for i in 1 .. array_length(v_waechter, 1) loop
  execute format('alter table %s disable trigger %I', v_waechter[i][1], v_waechter[i][2]);
end loop;

-- Münzen, XP und Punkte ----------------------------------------------------------
-- Abgezogen wird genau die Summe der Buchungen, die gleich verschwinden. Danach
-- sind Guthaben und Journal wieder gleich, als hätte es die Teststadt nie gegeben.
n_gekappt := 0;
for r in select w.user_id, sum(w.coin_delta)::bigint as delta from private.wallet_entries w where w.id = any(v_wallet) group by w.user_id loop
  -- Der Ausgleich zuerst, solange der alte Stand noch dasteht.
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reason)
  select r.user_id, 'adjustment', 'teststadt_entfernt:' || v_city, r.delta - b.coin_balance,
    'Teststadt entfernt: Münzen von dort waren schon ausgegeben'
  from app.wallet_balances b where b.user_id = r.user_id and b.coin_balance < r.delta;
  if found then n_gekappt := n_gekappt + 1; end if;
  update app.wallet_balances set coin_balance = greatest(coin_balance - r.delta, 0), version = version + 1, updated_at = clock_timestamp()
  where user_id = r.user_id and r.delta <> 0;
end loop;
update app.progress_totals t set xp = t.xp - d.xp, score = t.score - d.score, version = t.version + 1, updated_at = clock_timestamp()
from (select p.user_id, sum(p.xp_delta)::bigint as xp, sum(p.score_delta)::bigint as score from private.progress_entries p
      where p.claim_id = any(v_claims) or p.cause_claim_id = any(v_cause_claims) group by p.user_id) d
where d.user_id = t.user_id;

-- Spielstände, Kinder vor Eltern ---------------------------------------------------
delete from app.puzzle_hint_purchases where puzzle_id = any(v_puzzles);
delete from private.wallet_entries where id = any(v_wallet) and reversal_of is not null;
delete from private.wallet_entries where id = any(v_wallet);
delete from private.progress_entries where claim_id = any(v_claims) or cause_claim_id = any(v_cause_claims);
delete from private.reward_claims where id = any(v_claims);
delete from private.reward_cause_claims where id = any(v_cause_claims);
delete from private.reward_sources where id = any(v_sources);
delete from app.puzzle_attempts where puzzle_id = any(v_puzzles);
delete from app.collected_facts where fact_id = any(v_facts);
get diagnostics n_gesammelt = row_count;
delete from app.saved_facts where fact_id = any(v_facts);
-- Kommentare, Herzen und Meldungen dazu gehen unten mit dem Fakt (cascade).
-- Medaillen (P23): genau das, was ohne die Teststadt noch verdient ist. Eine
-- Medaille, die nur aus der Teststadt kam, geht samt Vitrinenplatz. Fehlt die
-- Migration 20261218100000 noch, gibt es auch keine Stufen nachzurechnen.
if to_regprocedure('private.sync_medals(uuid,boolean)') is not null then
  perform private.sync_medals(u, true) from unnest(v_konten) u;
end if;
-- Quittungen sind gespeicherte Antworten. Bliebe eine liegen, bekäme eine App mit
-- wiederholter Anfrage weiter „gesammelt“ zu hören.
delete from private.command_receipts where result -> 'data' ->> 'fact_id' = any(v_facts::text[])
  or result -> 'data' ->> 'puzzle_id' = any(v_puzzles::text[]);
update app.account_preferences set hometown_city_id = null, version = version + 1, updated_at = clock_timestamp() where hometown_city_id = v_city;

-- Inhalte --------------------------------------------------------------------------
update app.puzzles set current_version_id = null where id = any(v_puzzles);
delete from private.puzzle_hints where puzzle_version_id = any(v_versions);
delete from private.puzzle_solutions where puzzle_version_id = any(v_versions);
delete from app.puzzle_choices where puzzle_version_id = any(v_versions);
delete from app.puzzle_texts where puzzle_version_id = any(v_versions);
delete from app.puzzle_versions where id = any(v_versions);
delete from app.puzzles where id = any(v_puzzles);
delete from app.fact_navigation_hints where fact_id = any(v_facts);
delete from app.fact_sources where fact_id = any(v_facts);
delete from app.fact_external_ids where fact_id = any(v_facts);
delete from app.fact_texts where fact_id = any(v_facts);
delete from private.fact_revisions where fact_id = any(v_facts);
delete from app.facts where id = any(v_facts);
delete from app.city_aliases where city_id = v_city;
delete from app.city_zones where city_id = v_city;
delete from app.city_texts where city_id = v_city;
delete from app.cities where id = v_city;

-- Wächter wieder an ------------------------------------------------------------------
-- Vorher alle aufgeschobenen Prüfungen, sonst lehnt Postgres das Umschalten ab.
set constraints all immediate;
for i in 1 .. array_length(v_waechter, 1) loop
  execute format('alter table %s enable trigger %I', v_waechter[i][1], v_waechter[i][2]);
end loop;
select string_agg(tgrelid::text || tgname || tgenabled::text, ',' order by tgrelid, tgname) into v_nachher from pg_trigger
  where not tgisinternal;
if v_nachher is distinct from v_vorher then raise exception 'Abbruch: nicht jeder Wächter steht wieder wie vorher.'; end if;

insert into private.audit_log (action, entity_type, entity_id, reason, changes)
values ('test_city_removed', 'city', v_city::text, 'P45: Teststadt Göttingen', jsonb_build_object(
  'fakten', cardinality(v_facts), 'raetsel', cardinality(v_puzzles), 'konten', n_konten,
  'gesammelt', n_gesammelt, 'geloest', n_geloest, 'konten_auf_null_gesetzt', n_gekappt));
end
$teststadt$;

select case when exists (select 1 from app.cities where slug = 'teststadt-goettingen') then 'noch da' else 'keine Teststadt mehr da' end as ergebnis,
  l.occurred_at as zuletzt_entfernt, l.changes as was
from (select 1) e left join lateral (select occurred_at, changes from private.audit_log where action = 'test_city_removed' order by id desc limit 1) l on true;
