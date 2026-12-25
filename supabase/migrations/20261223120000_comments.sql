begin;
-- P129f (D48): Kommentare und Herzen unter einer Geschichte. VORSCHLAG an Dairen,
-- noch nicht angenommen. Was er bringt, was offen ist und wie man ihn ausprobiert:
-- docs/rebuild/p129f-vorschlag-kommentare.md. Verhalten und Testnummern (F1 bis
-- F23): docs/rebuild/nv1-kommentare-faelle.md.
--
-- Nach dem Einspielen ist beides aus. Einschalten ist eine Zeile:
--   update private.comment_settings set comments_enabled=true,likes_enabled=true;
--
-- Muster wie überall: Tabellen unter RLS ohne Recht für eine API-Rolle, Zugriff
-- nur über Funktionen, die als fact_runtime laufen, Quittungen über command_begin
-- und command_finish. In keiner Quittung und in keiner Protokollzeile steht ein
-- Text, denn beide lassen sich nicht löschen (E-446).
--
-- Rückweg: die Rümpfe von report_content, block_user und list_open_reports aus
-- 20261222120000 und die von validate_reward_source und
-- reward_cause_activation_pending aus 20261222190000 wieder einspielen, dann die
-- neuen Funktionen und Tabellen löschen. Sobald Coins gebucht sind, bleiben Anlass
-- und Quelle stehen wie bei jedem anderen Journal.

-- 1. Tabellen ------------------------------------------------------------------------

create table app.fact_comments (
 id uuid primary key default gen_random_uuid(),
 fact_id bigint not null references app.facts on delete cascade,
 author_id uuid not null references app.profiles on delete restrict,
 language_code app.language_code not null,
 body text check(char_length(body) between 1 and 500),
 state text not null check(state in ('pending','visible','rejected','removed','deleted')),
 -- Beim Abschicken festgelegt: zahlt dieser Kommentar, wenn er erscheint? Hinge es
 -- am Tag der Freigabe, kostete eine langsame Prüfung Coins.
 coin_slot boolean not null,
 created_at timestamptz not null default clock_timestamp(),
 -- Erschienen, von einem Menschen angesehen, abgelehnt oder entfernt. Die drei
 -- bleiben nach dem Löschen stehen: Vertrauen und Schreibpause zählen sie weiter.
 visible_at timestamptz, approved_at timestamptz, refused_at timestamptz,
 decision_reason text check(decision_reason in ('offensive','sexual','violence','spam','personal_data','impersonation','off_topic','outdated','spoiler','other')),
 -- Liest die Person. Deshalb kürzer als die Notizen der Redaktion.
 decision_note text check(char_length(decision_note) between 1 and 500),
 check((state='deleted')=(body is null)),
 check((refused_at is null)=(decision_reason is null)),
 check(decision_note is null or state in ('rejected','removed')),
 check(case state when 'pending' then visible_at is null and refused_at is null
  when 'visible' then visible_at is not null and refused_at is null
  when 'rejected' then visible_at is null and refused_at is not null
  when 'removed' then visible_at is not null and refused_at is not null else true end)
);
-- Rückwärts gelesen ist das die Seite, mit author_id auch die Zahl ohne Blockierte.
create index fact_comments_page on app.fact_comments(fact_id,visible_at,id) include(author_id) where state='visible';
create index fact_comments_fact on app.fact_comments(fact_id);
create index fact_comments_author on app.fact_comments(author_id,created_at,id);
create index fact_comments_pending on app.fact_comments(created_at) where state='pending';
create index fact_comments_refused on app.fact_comments(refused_at) where refused_at is not null;

create table app.fact_likes (
 user_id uuid not null references app.profiles on delete restrict,
 fact_id bigint not null references app.facts on delete cascade,
 created_at timestamptz not null default clock_timestamp(), primary key(user_id,fact_id)
);
create index fact_likes_fact on app.fact_likes(fact_id);

-- Bis wann eine Verfasserin die Kommentare dieser einen Geschichte gesehen hat.
create table app.comment_news_seen (
 user_id uuid not null references app.profiles on delete restrict,
 fact_id bigint not null references app.facts on delete cascade,
 seen_at timestamptz not null, primary key(user_id,fact_id)
);
create index comment_news_seen_fact on app.comment_news_seen(fact_id);

-- Eine Zeile. J153 (wer wann etwas sieht) und J154 (wer schreiben darf) sind Werte
-- hier, keine Migration.
create table private.comment_settings (
 id boolean primary key default true check(id),
 comments_enabled boolean not null default false,
 likes_enabled boolean not null default false,
 review_mode text not null default 'trusted' check(review_mode in ('all','trusted','none')),
 write_rule text not null default 'collected' check(write_rule in ('collected','account'))
);
insert into private.comment_settings default values;

-- Wörter, die einen Kommentar in die Prüfung schicken, auch bei einem vertrauten
-- Konto. Verglichen wird mit ganzen Wörtern, anders als bei Benutzernamen: dort
-- träfe „1488“ die Jahreszahl und „porn“ den Ansporn (E-424). Die Liste ist
-- vorläufig. Nichts aus der Geschichte gehört hinein, auch kein „nazi“.
create table private.comment_review_terms (
 term text primary key check(term ~ '^[a-zäöüß]{3,24}$'),
 is_prefix boolean not null default false
);
insert into private.comment_review_terms(term,is_prefix) values
 ('arsch',false),('arschgesicht',true),('arschloch',true),('arschlöcher',true),('drecksau',true),('dreckschwein',true),('dummkopf',true),
 ('fick',false),('ficken',false),('fickt',false),('gefickt',false),('fotze',true),('hurensohn',true),('hurensöhne',true),
 ('idiot',true),('kanake',true),('kanacke',true),('missgeburt',true),('neger',false),('nutte',true),('scheißkerl',true),('schlampe',true),
 ('schwachkopf',false),('schwuchtel',true),('spast',false),('spasti',false),('trottel',true),('verpiss',true),('vollidiot',true),
 ('volldepp',true),('wichser',true),('wixer',true),('wixxer',true),
 ('asshole',true),('bitch',true),('cunt',true),('dickhead',true),('faggot',true),('fuck',true),('moron',false),('morons',false),
 ('motherfuck',true),('nigga',true),('nigger',true),('retard',false),('retards',false),('slut',false),('sluts',false),('twat',true),
 ('wanker',true),('whore',true);

alter table app.content_reports add column comment_id uuid references app.fact_comments on delete cascade,
 -- Der Wortlaut beim Melden. Löscht die Person ihn danach, liest ihn die Moderation noch.
 add column reported_text text;
alter table app.content_reports drop constraint content_reports_target_type_check;
alter table app.content_reports add constraint content_reports_target_type_check check(target_type in ('fact','player','comment'));
alter table app.content_reports drop constraint content_reports_check;
alter table app.content_reports add constraint content_reports_check check(num_nonnulls(fact_id,player_id,comment_id)=1 and
 case target_type when 'fact' then fact_id is not null when 'player' then player_id is not null else comment_id is not null end);
alter table app.content_reports add constraint content_reports_text_check check(reported_text is null or target_type='comment');
create unique index content_reports_open_comment on app.content_reports(reporter_id,comment_id) where status='open' and comment_id is not null;
create index content_reports_comment on app.content_reports(comment_id) where comment_id is not null;

alter table app.fact_comments enable row level security;
alter table app.fact_likes enable row level security;
alter table app.comment_news_seen enable row level security;
alter table private.comment_settings enable row level security;
alter table private.comment_review_terms enable row level security;
revoke all on app.fact_comments,app.fact_likes,app.comment_news_seen,private.comment_settings,private.comment_review_terms from public,anon,authenticated,service_role;
grant select,insert,delete,update(body,state,visible_at,approved_at,refused_at,decision_reason,decision_note) on app.fact_comments to fact_runtime;
grant select,insert,delete on app.fact_likes to fact_runtime;
grant select,insert,delete,update(seen_at) on app.comment_news_seen to fact_runtime;
grant select on private.comment_settings,private.comment_review_terms to fact_runtime;
create policy runtime_comments on app.fact_comments to fact_runtime using(true) with check(true);
create policy runtime_likes on app.fact_likes to fact_runtime using(true) with check(true);
create policy runtime_comment_news on app.comment_news_seen to fact_runtime using(true) with check(true);
create policy runtime_comment_settings on private.comment_settings for select to fact_runtime using(true);
create policy runtime_comment_terms on private.comment_review_terms for select to fact_runtime using(true);

-- 2. Coins ---------------------------------------------------------------------------
-- Der Weg aus 20261209115139 und 20261222190000. Zwei Dinge sind hier anders als bei
-- der Geschichte. Die Quelle ist das Paar aus Konto und Fakt, nicht der Kommentar:
-- löschen und neu schreiben zahlt nicht noch einmal. Und zwei Befehle können zahlen,
-- post_comment beim vertrauten Konto und decide_comment bei der Freigabe. Ein Anlass
-- trägt aber nur einen command_name, deshalb heißt er nach dem Ereignis
-- (show_comment, wie reach_level). Die Quelle zeigt weiter auf die echte Quittung.
alter table private.reward_causes drop constraint reward_causes_source_kind_check;
alter table private.reward_causes add constraint reward_causes_source_kind_check check(source_kind in ('submission','puzzle','level','comment'));
alter table private.reward_causes drop constraint reward_causes_command_name_check;
alter table private.reward_causes add constraint reward_causes_command_name_check check(
 (source_kind='submission' and command_name in ('save_submission','transition_submission','approve_new_fact_submission')) or
 (source_kind='puzzle' and command_name='submit_puzzle_answer') or
 (source_kind='level' and command_name='reach_level' and code ~ '^level_[0-9]{1,3}$') or
 (source_kind='comment' and command_name='show_comment' and code='comment_visible'));
alter table private.reward_causes drop constraint reward_causes_enabled_check;
alter table private.reward_causes add constraint reward_causes_enabled_check check(
 not enabled or source_kind in ('puzzle','level','comment') or (code='story_approved' and command_name='approve_new_fact_submission'));

alter table private.reward_sources add column comment_user_id uuid references app.profiles on delete restrict,
 add column comment_fact_id bigint references app.facts on delete restrict;
alter table private.reward_sources drop constraint reward_sources_source_kind_check;
alter table private.reward_sources add constraint reward_sources_source_kind_check check(
 (source_kind='submission' and submission_id is not null and puzzle_id is null and level is null and command_operation is not null) or
 (source_kind='puzzle' and submission_id is null and puzzle_id is not null and level is null and command_operation is not null) or
 (source_kind='level' and submission_id is null and puzzle_id is null and level is not null and command_operation is null) or
 (source_kind='comment' and submission_id is null and puzzle_id is null and level is null and command_operation is not null));
alter table private.reward_sources add constraint reward_sources_comment_check check(
 num_nonnulls(comment_user_id,comment_fact_id)=case when source_kind='comment' then 2 else 0 end);
create unique index reward_source_comment_once on private.reward_sources(comment_user_id,comment_fact_id) where source_kind='comment';
create index reward_source_comment_fact_fk on private.reward_sources(comment_fact_id) where comment_fact_id is not null;

alter table private.reward_cause_versions drop constraint reward_cause_versions_active_check;
alter table private.reward_cause_versions add constraint reward_cause_versions_active_check check(
 not active or (cause_code='puzzle_solved' and (coins>0 or xp>0 or score>0)) or (cause_code ~ '^level_[0-9]{1,3}$' and coins>0)
 or (cause_code in ('story_approved','comment_visible') and coins>0));
alter table private.reward_cause_versions add constraint reward_cause_versions_comment_coins_only check(cause_code<>'comment_visible' or (xp=0 and score=0));

insert into private.reward_causes(code,source_kind,command_name,description,enabled)
values('comment_visible','comment','show_comment','First comment of an account at a fact became visible, once per account and fact',true);

-- Wie configure_story_reward_rule. Nur vertrauenswürdiges SQL, 0 schaltet aus.
create function private.configure_comment_reward_rule(p_coins bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c private.reward_cause_current; new_rule private.reward_cause_versions; next_version bigint; args jsonb; args_hash text; previous private.reward_config_commands; result jsonb;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_coins is null or p_coins<0 then raise exception using errcode='22023',message='nonnegative coins required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='configuration reason required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 args:=jsonb_build_object('cause','comment_visible','coins',p_coins,'xp',0,'score',0,'expected_version',p_expected_version,'reason',p_reason);
 args_hash:=encode(sha256(convert_to(args::text,'UTF8')),'hex');
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.config.comment_visible',0));
 select * into previous from private.reward_config_commands where operation_id=p_operation;
 if found then
  if previous.payload_hash is distinct from args_hash then raise exception using errcode='22023',message='configuration operation payload conflict'; end if;
  return previous.result;
 end if;
 select * into c from private.reward_cause_current where cause_code='comment_visible' for update;
 if (found and c.version is distinct from p_expected_version) or (not found and p_expected_version is distinct from 0::bigint) then
  raise exception using errcode='40001',message='reward configuration version conflict'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code='comment_visible';
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active) values('comment_visible',next_version,p_coins,0,0,p_coins>0) returning * into new_rule;
 insert into private.reward_cause_current(cause_code,rule_version_id,version) values('comment_visible',new_rule.id,1)
 on conflict(cause_code) do update set rule_version_id=excluded.rule_version_id,version=reward_cause_current.version+1 returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,jsonb_build_object('reason','comment_visible','rule_version',new_rule.version,'config_version',c.version,'coins',p_coins,'xp',0,'score',0,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,'config_version',c.version,'coins',new_rule.coins,'xp',0,'score',0,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;
revoke execute on function private.configure_comment_reward_rule(bigint,bigint,text,uuid) from public,anon,authenticated,service_role,fact_runtime;
select private.configure_comment_reward_rule(2,0,'P129f: 2 coins per comment as in the PWA','70000000-0000-4000-8000-000000000129');

-- Beide Rümpfe aus 20261222190000; neu ist nur je der Zweig comment_visible.
create or replace function private.validate_reward_source() returns trigger language plpgsql security invoker set search_path='' as $$
declare receipt private.command_receipts;
begin
 if new.cause_code='comment_visible' then
  if current_user<>'fact_runtime' then raise exception using errcode='42501',message='comment sources come from posting or deciding only'; end if;
  -- Die Quittung nennt einen Kommentar dieses Kontos an diesem Fakt, er ist sichtbar
  -- und zählt. Sichtbar wurde er durch die Person selbst oder durch jemand anderen
  -- aus der Moderation, nie durch die eigene Freigabe.
  if not exists(select 1 from private.command_receipts r join app.fact_comments k on k.id=(r.result #>> '{data,comment_id}')::uuid
   where r.actor_id=new.command_actor and r.operation_id=new.command_operation and r.command in ('post_comment','decide_comment')
    and k.author_id=new.comment_user_id and k.fact_id=new.comment_fact_id and k.state='visible' and k.coin_slot
    and (r.command='post_comment')=(k.author_id=new.command_actor)) then
   raise exception using errcode='23514',message='source must match a visible comment of this account'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if new.cause_code='story_approved' then
  if current_user<>'fact_runtime' then raise exception using errcode='42501',message='story sources come from the approval only'; end if;
  -- Dieselbe Quittung, die Einreichung ist von genau diesem Konto freigegeben und
  -- von einem anderen geschrieben.
  if not exists(select 1 from private.command_receipts r join app.fact_submissions s on s.id=new.submission_id
   where r.actor_id=new.command_actor and r.operation_id=new.command_operation and r.command=new.command_name
    and r.result->'data'->>'submission_id'=new.submission_id::text
    and s.state='approved' and s.target_fact_id is null and s.reviewer_id=new.command_actor
    and s.author_id<>new.command_actor) then
   raise exception using errcode='23514',message='source must match the approval of this submission'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if new.source_kind='level' then
  -- Die Laufzeitrolle zahlt beim XP-Zuwachs, postgres in der Nachzahlung unten.
  if current_user not in ('fact_runtime','postgres') then raise exception using errcode='42501',message='level sources come from the server only'; end if;
  if new.command_name is distinct from 'reach_level' or new.cause_code is distinct from 'level_'||new.level::text then
   raise exception using errcode='23514',message='level source must name its own level'; end if;
  if not exists(select 1 from app.progress_totals t join private.levels l on l.level=new.level where t.user_id=new.command_actor and t.xp>=l.min_xp) then
   raise exception using errcode='23514',message='source must match a level the account has reached'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if new.source_kind='puzzle' then
  if current_user<>'fact_runtime' then raise exception using errcode='42501',message='puzzle sources come from submit_puzzle_answer only'; end if;
  if not exists(select 1 from app.puzzle_attempts a where a.user_id=new.command_actor and a.puzzle_id=new.puzzle_id and a.operation_id=new.command_operation and a.correct) then
   raise exception using errcode='23514',message='source must match a solved puzzle of the same command'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted source registration only'; end if;
 select * into receipt from private.command_receipts where actor_id=new.command_actor and operation_id=new.command_operation;
 if not found or receipt.command is distinct from new.command_name or
 receipt.result->'data'->>'submission_id' is distinct from new.submission_id::text then
  raise exception using errcode='23514',message='source must match a server receipt and concrete submission';
 end if;
 new.created_at:=clock_timestamp(); return new;
end $$;
create or replace function private.reward_cause_activation_pending() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if new.cause_code='comment_visible' then
  perform 1 from private.reward_sources r where r.id=new.source_id and r.cause_code=new.cause_code and r.comment_user_id=new.user_id;
  if not found then raise exception using errcode='23514',message='claim must belong to the author of the comment'; end if;
 elsif new.cause_code='story_approved' then
  perform 1 from private.reward_sources r join app.fact_submissions s on s.id=r.submission_id
  where r.id=new.source_id and r.cause_code=new.cause_code and s.author_id=new.user_id;
  if not found then raise exception using errcode='23514',message='claim must belong to the author of the story'; end if;
 else
  if new.cause_code is distinct from 'puzzle_solved' and not private.is_level_cause(new.cause_code) then
   raise exception using errcode='0A000',message='new reward causes require an explicitly approved domain validator and activation'; end if;
  perform 1 from private.reward_sources s where s.id=new.source_id and s.cause_code=new.cause_code and s.command_actor=new.user_id;
  if not found then raise exception using errcode='23514',message='claim must belong to the account that solved the puzzle'; end if;
 end if;
 perform 1 from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.cause_code=new.cause_code and c.rule_version_id=new.rule_version_id and r.active for share of c;
 if not found then raise exception using errcode='23514',message='claim must bind the current active rule'; end if;
 new.created_at:=clock_timestamp(); return new;
end $$;

-- Den Betrag prüft guard_story_journal, das nur Anspruch und Regel vergleicht.
create function private.is_comment_claim(p_claim uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select p_claim is not null and exists(select 1 from private.reward_cause_claims c where c.id=p_claim and c.cause_code='comment_visible')
$$;
-- Das Guthaben einer Person, deren Kommentar dieses Konto freigegeben hat.
create function private.approved_comment_of(p_user uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from private.reward_cause_claims c join private.reward_sources s on s.id=c.source_id
  where c.user_id=p_user and c.cause_code='comment_visible' and s.command_actor=private.request_actor())
$$;
revoke execute on function private.is_comment_claim(uuid),private.approved_comment_of(uuid) from public,anon,authenticated,service_role;
grant execute on function private.is_comment_claim(uuid),private.approved_comment_of(uuid) to fact_runtime;
drop trigger wallet_cause_writer_pending on private.wallet_entries;
create trigger wallet_cause_writer_pending before insert on private.wallet_entries for each row
 when (not private.is_story_claim(new.cause_claim_id) and not private.is_comment_claim(new.cause_claim_id)) execute function private.guard_cause_journal();
create trigger wallet_comment_writer before insert on private.wallet_entries for each row
 when (private.is_comment_claim(new.cause_claim_id)) execute function private.guard_story_journal();
-- Lesen über alle Konten: ob schon gezahlt wurde, darf nicht davon abhängen, wer
-- damals freigegeben hat.
create policy runtime_comment_source_read on private.reward_sources for select to fact_runtime using(cause_code='comment_visible');
create policy runtime_comment_source on private.reward_sources for insert to fact_runtime
 with check(cause_code='comment_visible' and source_kind='comment' and command_actor=(select private.request_actor()));
create policy runtime_comment_claim on private.reward_cause_claims to fact_runtime
 using(cause_code='comment_visible' and exists(select 1 from private.reward_sources s where s.id=source_id and s.command_actor=(select private.request_actor())))
 with check(cause_code='comment_visible' and exists(select 1 from private.reward_sources s where s.id=source_id and s.command_actor=(select private.request_actor())));
create policy runtime_comment_journal on private.wallet_entries for insert to fact_runtime
 with check(kind='reward' and private.is_comment_claim(cause_claim_id));
create policy runtime_comment_balance on app.wallet_balances to fact_runtime
 using(private.approved_comment_of(user_id)) with check(private.approved_comment_of(user_id));

grant create on schema private to fact_runtime;
set local role fact_runtime;
-- 3. Bausteine -----------------------------------------------------------------------
-- Alle ohne eigene Rechte, sie laufen in den Funktionen unten als fact_runtime.

-- Aufräumen wie cleanCommentText in der App, dazu NFC. Beide laufen gegen
-- test/features/comments/domain/comment_text_examples.json: die App im Unit-Test,
-- der Server in Gate 5e. U+200D bleibt, sonst zerfallen Emojis.
create function private.clean_comment(p_text text) returns text language sql immutable security invoker set search_path='' as $$
 select regexp_replace(regexp_replace(regexp_replace(replace(regexp_replace(normalize(coalesce(p_text,'')),
  '\r\n|[\r\u2028\u2029]',E'\n','g'),E'\t',' '),
  '[\u0001-\u0009\u000B-\u001F\u007F-\u009F\u200B\u2060\uFEFF\u202A-\u202E\u2066-\u2069]','','g'),
  '\n[ \u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]*\n[\n \u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]*\n|\n[ \u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]+\n',E'\n\n','g'),
  '^[\n \u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]+|[\n \u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]+$','','g')
$$;
-- Steht nach dem Aufräumen etwas Sichtbares da?
create function private.comment_is_blank(p_text text) returns boolean language sql immutable security invoker set search_path='' as $$
 select regexp_replace(p_text,'[\s\u00A0\u00AD\u034F\u115F\u1160\u17B4\u17B5\u2000-\u200F\u202F\u205F\u3000\u3164\uFFA0\uFE00-\uFE0F]','','g')=''
$$;
-- Nur, was sicher ein Link ist. „St.Peter“ geht durch, eine Mailadresse geht in die Prüfung.
create function private.comment_has_link(p_text text) returns boolean language sql immutable security invoker set search_path='' as $$
 select p_text ~* 'https?://|(?<![a-z0-9_])www\.'
  or regexp_replace(p_text,'\S+@\S+',' ','g') ~ '(?<![[:alnum:]])[a-zäöüß0-9][a-zäöüß0-9.-]*\.(?:com|net|org|info|eu|de|app|shop|io)(?![[:alnum:]-])'
$$;
-- Was einen Kommentar in die Prüfung schickt: Wörter der Liste, alles mit @ und
-- Telefonnummern (+ oder 0, dann mindestens sieben Ziffern; ein Punkt beendet sie,
-- sonst wäre „01.05.1945“ eine). Die Person erfährt nicht, was es war.
create function private.comment_hits(p_text text) returns text[] language sql stable security invoker set search_path='' as $$
 select coalesce(array_agg(distinct h.hit),'{}') from (
  select w.word as hit from regexp_split_to_table(lower(coalesce(p_text,'')),'[^[:alpha:]]+') w(word)
   where exists(select 1 from private.comment_review_terms t where w.word=t.term or (t.is_prefix and starts_with(w.word,t.term)))
  union all select m[1] from regexp_matches(p_text,'(\S*@\S*)','g') m
  union all select m[1] from regexp_matches(p_text,'(?<![0-9.,])((?:\+|0)[0-9](?:[ ()/-]*[0-9]){6,})','g') m) h
$$;
-- Ein Grund, der Vertrauen kostet. „Überholt“ und „verrät ein Rätsel“ tun es nicht.
create function private.comment_reason_serious(p_reason text) returns boolean language sql immutable security invoker set search_path='' as $$
 select p_reason is not null and p_reason not in ('outdated','spoiler')
$$;

-- Zeiger einer Liste: Sortierwert und Kennung, für die App undurchsichtig.
create function private.comment_key(p_at timestamptz) returns bigint language sql stable security invoker set search_path='' as $$
 select (extract(epoch from p_at)*1000000)::bigint
$$;
create function private.read_comment_cursor(p_cursor text,out at_key bigint,out at_id uuid) language plpgsql immutable security invoker set search_path='' as $$
begin
 if p_cursor is null then return; end if;
 if p_cursor !~ '^-?[0-9]{1,17}_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
  raise exception using errcode='22023',message='comment cursor not readable'; end if;
 at_key:=split_part(p_cursor,'_',1)::bigint; at_id:=split_part(p_cursor,'_',2)::uuid;
end $$;

-- Ist die Geschichte für das Konto aus dem Token zu lesen? Eine archivierte nur für
-- die, die sie gesammelt oder geschrieben haben.
create function private.comments_readable(p_fact bigint) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from app.facts f join app.cities c on c.id=f.city_id and c.status='live'
  where f.id=p_fact and not private.story_blocked(f.id) and (f.status='published' or (f.status='archived' and
   ((f.origin='community' and f.author_id=private.request_actor())
    or exists(select 1 from app.collected_facts k where k.fact_id=f.id and k.user_id=private.request_actor())))))
$$;
-- Vertraut: drei Freigaben durch Menschen und seit 90 Tagen keine ernste Ablehnung.
-- Schreibpause: 30 Tage ab der drittletzten ernsten Ablehnung.
create function private.comment_standing(p_user uuid,out trusted boolean,out paused_until timestamptz) language sql stable security invoker set search_path='' as $$
 select count(*) filter(where c.approved_at is not null)>=3
  and count(*) filter(where private.comment_reason_serious(c.decision_reason) and c.refused_at>statement_timestamp()-interval '90 days')=0,
  (select p.until from (select r.refused_at+interval '30 days' as until from app.fact_comments r
    where r.author_id=p_user and private.comment_reason_serious(r.decision_reason) order by r.refused_at desc offset 2 limit 1) p where p.until>statement_timestamp())
 from app.fact_comments c where c.author_id=p_user
$$;
-- Was dagegen spricht, dass das Konto aus dem Token hier schreibt; null: nichts. Die
-- App liest den Grund in can_comment und dieselben Worte in der Meldung von post_comment.
create function private.comment_refusal(p_fact bigint,out reason text,out until timestamptz) language plpgsql stable security invoker set search_path='' as $$
declare actor uuid:=private.request_actor(); s private.comment_settings;
begin
 select * into strict s from private.comment_settings;
 if not private.is_registered() then reason:='registered account required'; return; end if;
 if not s.comments_enabled then reason:='comments disabled'; return; end if;
 if not exists(select 1 from app.profiles where id=actor and username is not null) then reason:='username required'; return; end if;
 if exists(select 1 from app.facts where id=p_fact and status='archived') then reason:='fact archived'; return; end if;
 if s.write_rule='collected' and not exists(select 1 from app.collected_facts where user_id=actor and fact_id=p_fact)
  and not exists(select 1 from app.facts where id=p_fact and origin='community' and author_id=actor) then reason:='fact not collected'; return; end if;
 if (select count(*) from app.fact_comments where author_id=actor and fact_id=p_fact and state in ('pending','visible'))>=3 then reason:='comment limit per fact'; return; end if;
 select created_at+interval '24 hours' into until from app.fact_comments
 where author_id=actor and created_at>statement_timestamp()-interval '24 hours' order by created_at desc offset 9 limit 1;
 if found then reason:='comment limit per day'; return; end if;
 select paused_until into until from private.comment_standing(actor);
 if until is not null then reason:='comments paused'; end if;
end $$;
-- Coins für den nächsten Kommentar des Kontos an diesem Fakt. 0, wenn der Server den
-- Besuch nie geprüft hat (E-445), schon einmal gezahlt hat oder in 24 Stunden fünf zählten.
create function private.comment_coins(p_user uuid,p_fact bigint) returns bigint language sql stable security invoker set search_path='' as $$
 select coalesce((select r.coins from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id and r.active
  where c.cause_code='comment_visible'
   and exists(select 1 from app.collected_facts k where k.user_id=p_user and k.fact_id=p_fact and k.confirmed_at is not null)
   and not exists(select 1 from private.reward_sources s where s.cause_code='comment_visible' and s.comment_user_id=p_user and s.comment_fact_id=p_fact)
   and (select count(*) from app.fact_comments k where k.author_id=p_user and k.coin_slot and k.created_at>statement_timestamp()-interval '24 hours')<5),0)
$$;
-- Bucht die Coins eines eben sichtbar gewordenen Kommentars. Läuft nach der Quittung,
-- an der die Quelle hängt. Sperren wie überall: Regel, dann Konto.
create function private.pay_comment_reward(p_comment app.fact_comments,p_operation uuid) returns void language plpgsql security invoker set search_path='' as $$
declare rule private.reward_cause_versions; v_rule uuid; v_source uuid; v_claim uuid;
begin
 if not p_comment.coin_slot then return; end if;
 select rule_version_id into v_rule from private.reward_cause_current where cause_code='comment_visible' for share;
 select * into rule from private.reward_cause_versions where id=v_rule and active;
 if not found then return; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||p_comment.author_id::text,0));
 if exists(select 1 from private.reward_sources where cause_code='comment_visible' and comment_user_id=p_comment.author_id and comment_fact_id=p_comment.fact_id) then return; end if;
 insert into private.reward_sources(cause_code,source_kind,comment_user_id,comment_fact_id,command_name,command_actor,command_operation)
 values('comment_visible','comment',p_comment.author_id,p_comment.fact_id,'show_comment',private.request_actor(),p_operation) returning id into v_source;
 insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(p_comment.author_id,'comment_visible',v_source,rule.id) returning id into v_claim;
 insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(p_comment.author_id,'reward','comment_visible:'||v_claim::text,v_claim,rule.coins);
 insert into app.wallet_balances(user_id,coin_balance) values(p_comment.author_id,rule.coins)
 on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
end $$;
-- Sechs Monate nach der Entscheidung ist der Text weg, und mit ihm der Widerspruch.
-- Läuft bei jeder Entscheidung mit, bis es einen geplanten Lauf gibt (P105).
create function private.forget_old_comment_decisions() returns void language sql security invoker set search_path='' as $$
 update app.fact_comments set state='deleted',body=null,decision_note=null
 where id in (select id from app.fact_comments where state in ('rejected','removed') and refused_at<clock_timestamp()-interval '6 months' for update skip locked);
 update app.content_reports set reported_text=null
 where id in (select id from app.content_reports where reported_text is not null and resolved_at<clock_timestamp()-interval '6 months' for update skip locked);
$$;
-- Alles, was ein Konto hier hinterlassen hat, für das Löschen aus P105: Kommentare
-- samt den Meldungen dazu, Herzen und den Gesehen-Stand. Prüft nicht, ob das Konto
-- geschlossen ist, das tut der Aufrufer. Beliebig oft wiederholbar.
create function private.erase_account_comments(p_user uuid) returns void language plpgsql security invoker set search_path='' as $$
begin
 -- Erst die Zeilen, dann das Konto, wie decide_comment.
 perform 1 from app.fact_comments where author_id=p_user order by id for update;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||p_user::text,0));
 delete from app.fact_comments where author_id=p_user;
 delete from app.fact_likes where user_id=p_user;
 delete from app.comment_news_seen where user_id=p_user;
end $$;

-- 4. Lesen ---------------------------------------------------------------------------

-- Ein Kommentar für die App, mit Benutzernamen und nie mit einer Kontonummer. Steht
-- der Name inzwischen auf der Verbotsliste, fehlt er. p_credited ist die Verfasserin
-- der Geschichte, wenn ihr Name dort steht.
create function private.comment_row(c app.fact_comments,p_actor uuid,p_credited uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('id',c.id,'text',c.body,'language',c.language_code,'state',c.state,'created_at',c.created_at,'visible_at',c.visible_at,
  'is_mine',coalesce(c.author_id=p_actor,false),'username',(select p.username from app.profiles p where p.id=c.author_id and private.username_allowed(p.username)),
  'is_author',coalesce(c.author_id=p_credited,false),'reason',c.decision_reason,'note',c.decision_note)
$$;
create function private.get_fact_comments(p_fact_id bigint,p_cursor text,p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); s private.comment_settings; cur record; refusal record; v_credited uuid; v_before timestamptz; v_before_id uuid;
 v_items jsonb:='[]'::jsonb; v_mine jsonb:='[]'::jsonb; v_next text; v_count bigint:=0;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception using errcode='22023',message='comment page limit 1-50 required'; end if;
 cur:=private.read_comment_cursor(p_cursor);
 if not private.comments_readable(p_fact_id) then raise exception using errcode='22023',message='published fact required'; end if;
 select * into strict s from private.comment_settings;
 if s.comments_enabled then
  select f.author_id into v_credited from app.facts f where f.id=p_fact_id and private.story_author_name(f.id) is not null;
  -- Immer ein Vergleich mit einem festen Wert, damit der Index auch tief in der Liste trägt.
  v_before:=coalesce(timestamptz 'epoch'+cur.at_key*interval '1 microsecond','infinity'); v_before_id:=coalesce(cur.at_id,'ffffffff-ffff-ffff-ffff-ffffffffffff');
  with page as materialized (
   select c.*,row_number() over(order by c.visible_at desc,c.id desc) as n from app.fact_comments c
   where c.fact_id=p_fact_id and c.state='visible' and (c.visible_at,c.id)<(v_before,v_before_id)
    and not exists(select 1 from app.user_blocks b where b.blocker_id=actor and b.blocked_id=c.author_id and b.scope='player')
   order by c.visible_at desc,c.id desc limit p_limit+1)
  select coalesce(jsonb_agg(private.comment_row(c,actor,v_credited) order by p.n),'[]'::jsonb),
   max(private.comment_key(p.visible_at)::text||'_'||p.id::text) filter(where p.n=p_limit and (select count(*) from page)>p_limit)
  into v_items,v_next from page p join app.fact_comments c on c.id=p.id where p.n<=p_limit;
  -- Die Zahl ist die derer, die dieselbe Person öffnen kann.
  select count(*) into v_count from app.fact_comments c where c.fact_id=p_fact_id and c.state='visible'
   and not exists(select 1 from app.user_blocks b where b.blocker_id=actor and b.blocked_id=c.author_id and b.scope='player');
  if p_cursor is null and actor is not null then
   select coalesce(jsonb_agg(private.comment_row(c,actor,v_credited) order by c.created_at desc,c.id desc),'[]'::jsonb) into v_mine
   from app.fact_comments c where c.author_id=actor and c.fact_id=p_fact_id and c.state in ('pending','rejected','removed');
  end if;
 end if;
 refusal:=private.comment_refusal(p_fact_id);
 return jsonb_build_object('comments_enabled',s.comments_enabled,'likes_enabled',s.likes_enabled,'server_time',statement_timestamp(),
  'comment_count',v_count,
  -- Zählt auch die Herzen Blockierter: sonst verriete die Zahl vor und nach dem Block, ob die Person eins gab.
  'like_count',case when s.likes_enabled then (select count(*) from app.fact_likes l where l.fact_id=p_fact_id) else 0 end,
  'liked',exists(select 1 from app.fact_likes l where l.user_id=actor and l.fact_id=p_fact_id),
  'can_comment',jsonb_build_object('ok',refusal.reason is null,'reason',refusal.reason,'until',refusal.until),
  'coins_possible',refusal.reason is null and private.comment_coins(actor,p_fact_id)>0,
  'mine',v_mine,'items',v_items,'next_cursor',v_next);
end $$;

create function private.get_my_comments(p_cursor text,p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); cur record; v_items jsonb; v_next text; v_before timestamptz; v_before_id uuid;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if p_limit is null or p_limit not between 1 and 50 then raise exception using errcode='22023',message='comment page limit 1-50 required'; end if;
 cur:=private.read_comment_cursor(p_cursor);
 v_before:=coalesce(timestamptz 'epoch'+cur.at_key*interval '1 microsecond','infinity'); v_before_id:=coalesce(cur.at_id,'ffffffff-ffff-ffff-ffff-ffffffffffff');
 with page as materialized (
  select c.*,row_number() over(order by c.created_at desc,c.id desc) as n from app.fact_comments c
  where c.author_id=actor and c.state<>'deleted' and (c.created_at,c.id)<(v_before,v_before_id)
  order by c.created_at desc,c.id desc limit p_limit+1)
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'fact_id',p.fact_id,'text',p.body,'state',p.state,'created_at',p.created_at,
   'reason',p.decision_reason,'note',p.decision_note,
   -- Hinter einem Block bleibt der eigene Text, der Titel der Geschichte fehlt.
   'titles',case when private.story_blocked(p.fact_id) then '{}'::jsonb else coalesce((select jsonb_object_agg(t.language_code,t.title)
     from app.fact_texts t where t.fact_id=p.fact_id and t.translation_status='approved' and t.title is not null),'{}'::jsonb) end) order by p.n),'[]'::jsonb),
  max(private.comment_key(p.created_at)::text||'_'||p.id::text) filter(where p.n=p_limit and (select count(*) from page)>p_limit)
 into v_items,v_next from page p where p.n<=p_limit;
 return jsonb_build_object('items',v_items,'next_cursor',v_next);
end $$;

-- Neues je eigener Geschichte: erschienen, seit sie zuletzt offen war. Zählte die
-- Schreibzeit, fehlte jeder Kommentar, der einen Tag auf die Prüfung wartet.
create function private.get_comment_news() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); v_stories jsonb;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('fact_id',f.id,'count',n.fresh,
   'submission_id',(select r.submission_id from private.fact_revisions r where r.fact_id=f.id and r.submission_id is not null order by r.revision_no limit 1)) order by f.id),'[]'::jsonb)
 into v_stories from app.facts f
 left join app.comment_news_seen seen on seen.user_id=actor and seen.fact_id=f.id
 cross join lateral (select count(*) as fresh from app.fact_comments c where c.fact_id=f.id and c.state='visible'
  and c.visible_at>coalesce(seen.seen_at,'-infinity') and c.author_id<>actor
  and not exists(select 1 from app.user_blocks b where b.blocker_id=actor and b.blocked_id=c.author_id and b.scope='player')) n
 where f.author_id=actor and f.origin='community' and f.status in ('published','archived') and n.fresh>0
  and (select comments_enabled from private.comment_settings);
 return jsonb_build_object('server_time',statement_timestamp(),'stories',v_stories);
end $$;
-- Ohne Quittung: der Stand geht nur vorwärts, eine Wiederholung ändert nichts.
create function private.mark_comment_news_seen(p_fact_id bigint,p_until timestamptz) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); v_seen timestamptz;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if p_until is null or not isfinite(p_until) then raise exception using errcode='22023',message='seen time required'; end if;
 if not exists(select 1 from app.facts where id=p_fact_id and author_id=actor and origin='community') then raise exception using errcode='42501',message='story not accessible'; end if;
 insert into app.comment_news_seen(user_id,fact_id,seen_at) values(actor,p_fact_id,least(p_until,clock_timestamp()))
 on conflict(user_id,fact_id) do update set seen_at=greatest(comment_news_seen.seen_at,excluded.seen_at) returning seen_at into v_seen;
 return jsonb_build_object('data',jsonb_build_object('fact_id',p_fact_id,'seen_at',v_seen));
end $$;

-- 5. Schreiben -------------------------------------------------------------------------

create function private.post_comment(p_fact_id bigint,p_text text,p_language text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor(); refusal record; v_text text; v_mode text; v_coins bigint; v_paid bigint; c app.fact_comments;
begin
 args:=jsonb_build_object('fact_id',p_fact_id,'text',p_text,'language',p_language);
 cached:=private.command_begin(p_operation,'post_comment',args); if cached is not null then return cached; end if;
 -- Regel, dann Konto. Ab hier zählt niemand sonst für dieses Konto, auch kein zweites Gerät.
 perform 1 from private.reward_cause_current where cause_code='comment_visible' for share;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 refusal:=private.comment_refusal(p_fact_id);
 if refusal.reason in ('comments disabled','username required') then raise exception using errcode='55000',message=refusal.reason; end if;
 -- Auch hinter einem Block: dieselbe Antwort wie bei einer Geschichte, die es nicht gibt.
 if not private.comments_readable(p_fact_id) then raise exception using errcode='22023',message='published fact required'; end if;
 if refusal.reason in ('fact archived','fact not collected') then raise exception using errcode='55000',message=refusal.reason; end if;
 if octet_length(p_text)<=16384 then v_text:=private.clean_comment(p_text); end if;
 if v_text is null or private.comment_is_blank(v_text) or char_length(v_text)>500 then
  raise exception using errcode='22023',message='comment text must be 1 to 500 characters'; end if;
 if p_language is null or p_language<>all(private.app_languages()) then raise exception using errcode='22023',message='comment language must be an app language'; end if;
 if private.comment_has_link(v_text) then raise exception using errcode='22023',message='links not allowed'; end if;
 if exists(select 1 from app.fact_comments where author_id=actor and created_at>clock_timestamp()-interval '24 hours' and body=v_text) then
  raise exception using errcode='23505',message='comment repeats a recent one'; end if;
 if refusal.reason is not null then
  raise exception using errcode=case when refusal.reason='comments paused' then '55000' else '54000' end,message=refusal.reason,
   detail=coalesce(to_char(refusal.until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),''); end if;
 select review_mode into strict v_mode from private.comment_settings;
 v_coins:=private.comment_coins(actor,p_fact_id);
 insert into app.fact_comments(fact_id,author_id,language_code,body,state,coin_slot,visible_at)
 select p_fact_id,actor,p_language,v_text,case when v.shown then 'visible' else 'pending' end,v_coins>0,case when v.shown then clock_timestamp() end
 from (select cardinality(private.comment_hits(v_text))=0 and (v_mode='none' or (v_mode='trusted' and st.trusted)) as shown from private.comment_standing(actor) st) v
 returning * into c;
 v_paid:=case when c.state='visible' then v_coins else 0 end;
 result:=private.command_finish(p_operation,'post_comment',args,1,jsonb_build_object('comment_id',c.id,'fact_id',p_fact_id,'state',c.state,'credited_coins',v_paid,
  'coin_balance',coalesce((select coin_balance from app.wallet_balances where user_id=actor),0)+v_paid));
 if v_paid>0 then perform private.pay_comment_reward(c,p_operation); end if;
 return result;
end $$;

-- Geht immer, auch bei comments_enabled=false und in der Schreibpause. Fremd und
-- unbekannt sind dieselbe Antwort; schon gelöscht ist ein Erfolg.
create function private.delete_comment(p_comment_id uuid,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb;
begin
 args:=jsonb_build_object('comment_id',p_comment_id);
 cached:=private.command_begin(p_operation,'delete_comment',args); if cached is not null then return cached; end if;
 update app.fact_comments set state='deleted',body=null,decision_note=null where id=p_comment_id and author_id=private.request_actor();
 if not found then raise exception using errcode='42501',message='comment not accessible'; end if;
 return private.command_finish(p_operation,'delete_comment',args,1,jsonb_build_object('comment_id',p_comment_id,'state','deleted'));
end $$;

create function private.set_fact_like(p_fact_id bigint,p_liked boolean,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor();
begin
 args:=jsonb_build_object('fact_id',p_fact_id,'liked',p_liked);
 cached:=private.command_begin(p_operation,'set_fact_like',args); if cached is not null then return cached; end if;
 if p_liked is null then raise exception using errcode='22023',message='liked boolean required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.like.user:'||actor::text,0));
 if not p_liked then
  -- Wegnehmen geht immer, auch an einer archivierten Geschichte.
  delete from app.fact_likes where user_id=actor and fact_id=p_fact_id;
 elsif not exists(select 1 from app.fact_likes where user_id=actor and fact_id=p_fact_id) then
  if not (select likes_enabled from private.comment_settings) or not private.comments_readable(p_fact_id)
   or not exists(select 1 from app.facts where id=p_fact_id and status='published') then
   raise exception using errcode='22023',message='published fact required'; end if;
  -- Nur gegen Automaten.
  if (select count(*) from app.fact_likes where user_id=actor and created_at>clock_timestamp()-interval '24 hours')>=500 then
   raise exception using errcode='54000',message='like limit per day'; end if;
  insert into app.fact_likes(user_id,fact_id) values(actor,p_fact_id);
 end if;
 return private.command_finish(p_operation,'set_fact_like',args,null,jsonb_build_object('fact_id',p_fact_id,'liked',p_liked,
  'like_count',(select count(*) from app.fact_likes where fact_id=p_fact_id)));
end $$;

-- 6. Moderation ------------------------------------------------------------------------

-- Vier Listen: wartend, gemeldet, sichtbar und noch nicht angesehen, abgelehnt oder
-- entfernt. Jede bringt ihre Reihenfolge in eine Zahl: älteste zuerst, bei unchecked
-- Konten mit frischer Ablehnung davor, bei refused die jüngste Entscheidung zuerst.
-- Eigene Blocks der Moderation gelten hier nicht.
create function private.list_comments_for_review(p_queue text,p_cursor text,p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare cur record; v_items jsonb; v_next text;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 if p_queue is null or p_queue not in ('pending','reported','unchecked','refused') then raise exception using errcode='22023',message='queue pending, reported, unchecked or refused required'; end if;
 if p_limit is null or p_limit not between 1 and 50 then raise exception using errcode='22023',message='comment page limit 1-50 required'; end if;
 cur:=private.read_comment_cursor(p_cursor);
 with fresh as materialized (
  select author_id from app.fact_comments where p_queue='unchecked' and refused_at>statement_timestamp()-interval '90 days' and private.comment_reason_serious(decision_reason)
 ), queue as (
  select id,private.comment_key(created_at) as k from app.fact_comments where p_queue='pending' and state='pending'
  union all select id,-private.comment_key(refused_at) from app.fact_comments where p_queue='refused' and refused_at is not null and state in ('rejected','removed')
  union all select id,private.comment_key(created_at)-case when author_id in (select author_id from fresh) then 90000000000000000 else 0 end
   from app.fact_comments where p_queue='unchecked' and state='visible' and approved_at is null
  union all select id,private.comment_key(created_at) from app.fact_comments
   where p_queue='reported' and id in (select comment_id from app.content_reports where status='open' and comment_id is not null)
 ), page as materialized (
  select q.id,q.k,row_number() over(order by q.k,q.id) as n from queue q where cur.at_key is null or (q.k,q.id)>(cur.at_key,cur.at_id) order by q.k,q.id limit p_limit+1
 )
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'text',c.body,'reported_text',r.reported_text,'language',c.language_code,'state',c.state,'created_at',c.created_at,
   'fact_id',c.fact_id,'fact_title',(select t.title from app.fact_texts t where t.fact_id=c.fact_id and t.language_code='de'),
   'username',(select p.username from app.profiles p where p.id=c.author_id),'hits',to_jsonb(private.comment_hits(coalesce(c.body,r.reported_text))),
   'recent_refusals',(select count(*) from app.fact_comments o where o.author_id=c.author_id and o.refused_at>statement_timestamp()-interval '90 days' and private.comment_reason_serious(o.decision_reason)),
   'open_reports',r.open_reports) order by page.n),'[]'::jsonb),
  max(page.k::text||'_'||page.id::text) filter(where page.n=p_limit and (select count(*) from page)>p_limit)
 into v_items,v_next from page join app.fact_comments c on c.id=page.id
 cross join lateral (select count(*) as open_reports,(array_agg(o.reported_text order by o.created_at))[1] as reported_text
  from app.content_reports o where o.comment_id=c.id and o.status='open') r
 where page.n<=p_limit;
 return jsonb_build_object('items',v_items,'next_cursor',v_next);
end $$;

create function private.decide_comment(p_comment_id uuid,p_decision text,p_reason text,p_note text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor(); c app.fact_comments; v_from text; v_note text:=nullif(btrim(p_note),''); v_reported boolean;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 args:=jsonb_build_object('comment_id',p_comment_id,'decision',p_decision,'reason',p_reason,'note',p_note);
 cached:=private.command_begin(p_operation,'decide_comment',args); if cached is not null then return cached; end if;
 if p_decision is null or p_decision not in ('approve','reject','remove','restore','check') then raise exception using errcode='22023',message='decision approve, reject, remove, restore or check required'; end if;
 if p_decision in ('reject','remove') then
  if p_reason is null or p_reason not in ('offensive','sexual','violence','spam','personal_data','impersonation','off_topic','outdated','spoiler','other') then
   raise exception using errcode='22023',message='refusal reason not in list'; end if;
  if (p_reason='other' and v_note is null) or char_length(v_note)>500 then raise exception using errcode='22023',message='refusal note up to 500 characters, required for other'; end if;
 end if;
 perform private.forget_old_comment_decisions();
 select * into c from app.fact_comments where id=p_comment_id for update;
 if not found then raise exception using errcode='42501',message='comment not accessible'; end if;
 v_from:=c.state;
 v_reported:=exists(select 1 from app.content_reports where comment_id=c.id and status='open');
 if not (case p_decision when 'approve' then v_from='pending' when 'reject' then v_from='pending' when 'restore' then v_from in ('rejected','removed')
  -- Gemeldet und dann gelöscht: wegräumen rettet kein Vertrauen.
  else v_from='visible' or (v_from='deleted' and v_reported) end) then raise exception using errcode='40001',message='comment state conflict'; end if;
 if p_decision in ('approve','restore') then
  update app.fact_comments set state='visible',visible_at=coalesce(visible_at,clock_timestamp()),approved_at=clock_timestamp(),refused_at=null,decision_reason=null,decision_note=null
  where id=c.id returning * into c;
 elsif p_decision in ('reject','remove') then
  update app.fact_comments set state=case when v_from='deleted' then 'deleted' when p_decision='reject' then 'rejected' else 'removed' end,
   refused_at=clock_timestamp(),decision_reason=p_reason,decision_note=case when v_from<>'deleted' then v_note end where id=c.id returning * into c;
 elsif v_from='visible' then
  update app.fact_comments set approved_at=clock_timestamp() where id=c.id returning * into c;
 end if;
 if v_reported and p_decision in ('remove','check') then
  update app.content_reports set status=case when p_decision='remove' then 'resolved' else 'dismissed' end,resolved_at=clock_timestamp(),resolved_by=actor,
   resolution_note='decide_comment: '||concat_ws(' ',p_decision,case when p_decision='remove' then p_reason end) where comment_id=c.id and status='open';
 end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(actor,p_decision||'_comment','comment',c.id::text,c.decision_reason,p_operation,jsonb_build_object('fact_id',c.fact_id,'from',v_from,'to',c.state,'closed_reports',v_reported and p_decision in ('remove','check')));
 result:=private.command_finish(p_operation,'decide_comment',args,1,jsonb_build_object('comment_id',c.id,'state',c.state));
 -- Wer den eigenen freigibt, bekommt nichts.
 if p_decision in ('approve','restore') and c.author_id<>actor then perform private.pay_comment_reward(c,p_operation); end if;
 return result;
end $$;

-- 7. Melden und Blockieren -----------------------------------------------------------------
-- Drei Rümpfe aus 20261222120000. Neu ist das Ziel comment und in den ersten beiden
-- eine Sperre je Konto: ohne sie zählten zwei Geräte zugleich beide neun Meldungen und
-- legten beide die zehnte an (E-485, mit zwei Verbindungen gemessen: 11 statt 10).
create or replace function private.report_content(p_target_type text,p_target_id text,p_reason text,p_details text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_fact bigint; v_player uuid; v_comment uuid; v_text text; v_details text:=nullif(btrim(p_details),'');
 v_id uuid; v_duplicate boolean:=false;
begin
 args:=jsonb_build_object('target_type',p_target_type,'target_id',p_target_id,'reason',p_reason,'details',p_details);
 cached:=private.command_begin(p_operation,'report_content',args); if cached is not null then return cached; end if;
 if not private.report_reason_valid(p_reason) then raise exception using errcode='22023',message='report reason not in list'; end if;
 if v_details is not null and length(v_details)>500 then raise exception using errcode='22023',message='report details at most 500 characters'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.moderation.user:'||actor::text,0));
 if p_target_type='fact' then
  if p_target_id is null or p_target_id !~ '^[0-9]{1,18}$' then raise exception using errcode='22023',message='fact id required'; end if;
  select f.id into v_fact from app.facts f where f.id=p_target_id::bigint and f.status='published';
  if v_fact is null then raise exception using errcode='22023',message='published fact required'; end if;
  select r.id into v_id from app.content_reports r where r.reporter_id=actor and r.fact_id=v_fact and r.status='open';
 elsif p_target_type='player' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='player handle required'; end if;
  select p.id into v_player from app.profiles p where p.public_handle=p_target_id::uuid and p.username is not null;
  if v_player is null then raise exception using errcode='22023',message='player with username required'; end if;
  if v_player=actor then raise exception using errcode='22023',message='own account cannot be reported'; end if;
  select r.id into v_id from app.content_reports r where r.reporter_id=actor and r.player_id=v_player and r.status='open';
 elsif p_target_type='comment' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='comment id required'; end if;
  -- Gesperrt, damit die Abschrift und ein gleichzeitiges Löschen nacheinander kommen.
  select c.id,c.body into v_comment,v_text from app.fact_comments c where c.id=p_target_id::uuid and c.state='visible' and c.author_id<>actor for share;
  if v_comment is null then raise exception using errcode='22023',message='visible comment of another account required'; end if;
  select r.id into v_id from app.content_reports r where r.reporter_id=actor and r.comment_id=v_comment and r.status='open';
 else
  raise exception using errcode='22023',message='target type fact, player or comment required';
 end if;
 if v_id is not null then
  v_duplicate:=true;
 else
  if (select count(*) from app.content_reports r where r.reporter_id=actor and r.created_at>clock_timestamp()-interval '24 hours')>=10 then
   raise exception using errcode='54000',message='report limit reached: 10 per 24 hours';
  end if;
  insert into app.content_reports(reporter_id,target_type,fact_id,player_id,comment_id,reported_text,reason,details)
  values(actor,p_target_type,v_fact,v_player,v_comment,v_text,p_reason,v_details) returning id into v_id;
 end if;
 return private.command_finish(p_operation,'report_content',args,1,jsonb_build_object('report_id',v_id,'status','open','duplicate',v_duplicate));
end $$;

create or replace function private.block_user(p_target_type text,p_target_id text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_blocked uuid; v_scope text; v_fact bigint; b app.user_blocks;
begin
 args:=jsonb_build_object('target_type',p_target_type,'target_id',p_target_id);
 cached:=private.command_begin(p_operation,'block_user',args); if cached is not null then return cached; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.moderation.user:'||actor::text,0));
 if p_target_type='player' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='player handle required'; end if;
  select p.id into v_blocked from app.profiles p where p.public_handle=p_target_id::uuid and p.username is not null;
  v_scope:='player';
 elsif p_target_type='fact' then
  if p_target_id is null or p_target_id !~ '^[0-9]{1,18}$' then raise exception using errcode='22023',message='fact id required'; end if;
  select f.id,f.author_id into v_fact,v_blocked from app.facts f where f.id=p_target_id::bigint and f.status='published' and f.origin='community';
  v_scope:='stories';
 elsif p_target_type='comment' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='comment id required'; end if;
  -- Wer einmal zu lesen war, lässt sich blockieren, auch wenn der Text inzwischen weg
  -- ist. Der Name stand dabei, der Block verrät also nichts Neues.
  select c.author_id into v_blocked from app.fact_comments c where c.id=p_target_id::uuid and c.visible_at is not null;
  v_scope:='player';
 else
  raise exception using errcode='22023',message='target type fact, player or comment required';
 end if;
 if v_blocked is null then raise exception using errcode='22023',message='nobody to block behind this target'; end if;
 if v_blocked=actor then raise exception using errcode='22023',message='own account cannot be blocked'; end if;
 select * into b from app.user_blocks where blocker_id=actor and blocked_id=v_blocked and scope=v_scope;
 if not found then
  if (select count(*) from app.user_blocks where blocker_id=actor)>=500 then raise exception using errcode='54000',message='block limit reached: 500'; end if;
  insert into app.user_blocks(blocker_id,blocked_id,scope,via_fact_id) values(actor,v_blocked,v_scope,v_fact)
  on conflict (blocker_id,blocked_id,scope) do nothing returning * into b;
  if b.id is null then select * into b from app.user_blocks where blocker_id=actor and blocked_id=v_blocked and scope=v_scope; end if;
 end if;
 return private.command_finish(p_operation,'block_user',args,1,jsonb_build_object('block_id',b.id,'scope',b.scope));
end $$;

-- Neu sind comment_id und seine Bedingung in open_on_target. Ohne sie gälten alle
-- gemeldeten Kommentare als ein Ziel, denn fact_id und player_id sind dort leer.
create or replace function private.list_open_reports(p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 if p_limit is null or p_limit not between 1 and 200 then raise exception using errcode='22023',message='limit 1..200 required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('report_id',r.id,'target_type',r.target_type,'reason',r.reason,'details',r.details,
   'created_at',r.created_at,'fact_id',r.fact_id,
   'fact_title',(select t.title from app.fact_texts t where t.fact_id=r.fact_id and t.language_code='de'),
   'fact_origin',(select f.origin from app.facts f where f.id=r.fact_id),
   'player_handle',p.public_handle,'player_username',p.username,'comment_id',r.comment_id,
   'open_on_target',(select count(*) from app.content_reports o where o.status='open'
     and o.target_type=r.target_type and o.fact_id is not distinct from r.fact_id and o.player_id is not distinct from r.player_id
     and o.comment_id is not distinct from r.comment_id))
  order by r.created_at,r.id)
  from (select * from app.content_reports where status='open' order by created_at,id limit p_limit) r
  left join app.profiles p on p.id=r.player_id),'[]'::jsonb);
end $$;

-- 8. Rechte ------------------------------------------------------------------------------------
-- fact_runtime legt an, und neue Funktionen darf ab Werk jeder ausführen.
revoke execute on function private.clean_comment(text),private.comment_is_blank(text),private.comment_has_link(text),private.comment_hits(text),
 private.comment_reason_serious(text),private.comment_key(timestamptz),private.read_comment_cursor(text),private.comments_readable(bigint),
 private.comment_standing(uuid),private.comment_refusal(bigint),private.comment_coins(uuid,bigint),private.pay_comment_reward(app.fact_comments,uuid),
 private.forget_old_comment_decisions(),private.erase_account_comments(uuid),private.comment_row(app.fact_comments,uuid,uuid),
 private.get_fact_comments(bigint,text,integer),private.get_my_comments(text,integer),private.get_comment_news(),private.mark_comment_news_seen(bigint,timestamptz),
 private.post_comment(bigint,text,text,uuid),private.delete_comment(uuid,uuid),private.set_fact_like(bigint,boolean,uuid),
 private.list_comments_for_review(text,text,integer),private.decide_comment(uuid,text,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function private.get_fact_comments(bigint,text,integer) to anon,authenticated;
grant execute on function private.get_my_comments(text,integer),private.get_comment_news(),private.mark_comment_news_seen(bigint,timestamptz),
 private.post_comment(bigint,text,text,uuid),private.delete_comment(uuid,uuid),private.set_fact_like(bigint,boolean,uuid),
 private.list_comments_for_review(text,text,integer),private.decide_comment(uuid,text,text,text,uuid) to authenticated;
-- erase_closed_account (P79) läuft als postgres. Ohne dieses Recht scheitert jede Kontolöschung (E-968).
grant execute on function private.erase_account_comments(uuid) to postgres;
set local role postgres;
revoke create on schema private from fact_runtime;

create function public.get_fact_comments(p_fact_id bigint,p_cursor text,p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_fact_comments(p_fact_id,p_cursor,p_limit) $$;
comment on function public.get_fact_comments(bigint,text,integer) is 'P129: Kommentare und Herzen einer Geschichte, neueste zuerst, 1 bis 50 je Seite, auch für Gäste. can_comment.reason nennt dieselben Worte wie die Fehler von post_comment. mine sind die eigenen wartenden, abgelehnten und entfernten, nur auf der ersten Seite. Nicht lesbar oder kaputter Zeiger: 22023.';
create function public.get_my_comments(p_cursor text,p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_comments(p_cursor,p_limit) $$;
comment on function public.get_my_comments(text,integer) is 'P129: alle eigenen Kommentare außer gelöschten, mit Zustand, Grund und Titeln. Geht auch, wenn Kommentare ausgeschaltet sind. Nur mit Konto.';
create function public.get_comment_news() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_comment_news() $$;
comment on function public.get_comment_news() is 'P129: je eigener Geschichte die Zahl der Kommentare, die seit dem letzten Öffnen erschienen sind, ohne eigene und ohne Blockierte. Nur mit Konto.';
create function public.mark_comment_news_seen(p_fact_id bigint,p_until timestamptz) returns jsonb language sql security invoker set search_path='' as $$ select private.mark_comment_news_seen(p_fact_id,p_until) $$;
comment on function public.mark_comment_news_seen(bigint,timestamptz) is 'P129: die eigene Geschichte gilt bis p_until (server_time einer Antwort) als gesehen. Geht nur vorwärts, darum ohne operation_id. Fremd oder unbekannt: 42501.';
create function public.post_comment(p_fact_id bigint,p_text text,p_language text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.post_comment(p_fact_id,p_text,p_language,p_operation) $$;
comment on function public.post_comment(bigint,text,text,uuid) is 'P129: schreibt einen Kommentar. data: comment_id, fact_id, state (pending oder visible), credited_coins, coin_balance, nie der Text. Fehler in dieser Reihenfolge: 42501 registered account required; 55000 comments disabled, username required; 22023 published fact required; 55000 fact archived, fact not collected; 22023 comment text must be 1 to 500 characters, comment language must be an app language, links not allowed; 23505 comment repeats a recent one; 54000 comment limit per fact, comment limit per day; 55000 comments paused. Bei den letzten beiden steht im detail, ab wann es wieder geht.';
create function public.delete_comment(p_comment_id uuid,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.delete_comment(p_comment_id,p_operation) $$;
comment on function public.delete_comment(uuid,uuid) is 'P129: löscht den Text eines eigenen Kommentars, jederzeit und beliebig oft. Fremd oder unbekannt: 42501.';
create function public.set_fact_like(p_fact_id bigint,p_liked boolean,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.set_fact_like(p_fact_id,p_liked,p_operation) $$;
comment on function public.set_fact_like(bigint,boolean,uuid) is 'P129: setzt oder nimmt das eigene Herz. data: fact_id, liked, like_count. Setzen verlangt eine veröffentlichte Geschichte (22023), höchstens 500 neue in 24 Stunden (54000); Wegnehmen geht immer.';
create function public.list_comments_for_review(p_queue text,p_cursor text,p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.list_comments_for_review(p_queue,p_cursor,p_limit) $$;
comment on function public.list_comments_for_review(text,text,integer) is 'P129, Moderation: die Listen pending, reported, unchecked und refused, 1 bis 50 je Seite. Mit Benutzernamen, ohne E-Mail und ohne die Meldenden. Verlangt moderator oder admin.';
create function public.decide_comment(p_comment_id uuid,p_decision text,p_reason text,p_note text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.decide_comment(p_comment_id,p_decision,p_reason,p_note,p_operation) $$;
comment on function public.decide_comment(uuid,text,text,text,uuid) is 'P129, Moderation: approve, reject, remove, restore oder check. reject und remove verlangen einen Grund, other auch eine Notiz; beides liest die Person. Passt der Zustand nicht (mehr): 40001. data: comment_id, state.';
revoke execute on function public.get_fact_comments(bigint,text,integer),public.get_my_comments(text,integer),public.get_comment_news(),public.mark_comment_news_seen(bigint,timestamptz),
 public.post_comment(bigint,text,text,uuid),public.delete_comment(uuid,uuid),public.set_fact_like(bigint,boolean,uuid),
 public.list_comments_for_review(text,text,integer),public.decide_comment(uuid,text,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.get_fact_comments(bigint,text,integer) to anon,authenticated;
grant execute on function public.get_my_comments(text,integer),public.get_comment_news(),public.mark_comment_news_seen(bigint,timestamptz),
 public.post_comment(bigint,text,text,uuid),public.delete_comment(uuid,uuid),public.set_fact_like(bigint,boolean,uuid),
 public.list_comments_for_review(text,text,integer),public.decide_comment(uuid,text,text,text,uuid) to authenticated;
comment on function public.report_content(text,text,text,text,uuid) is 'P84: meldet eine veröffentlichte Geschichte (target_type fact, target_id die Fakt-ID), eine Spielerin (player, die öffentliche Kennung) oder einen sichtbaren Kommentar (comment, seine Kennung, P129). Grund aus offensive, sexual, violence, spam, personal_data, impersonation, other; Begründung höchstens 500 Zeichen. Nur mit Konto. Je Konto und Ziel eine offene Meldung (duplicate true), höchstens 10 neue in 24 Stunden (54000). data: report_id, status, duplicate.';
comment on function public.block_user(text,text,uuid) is 'P84: blockiert eine Spielerin (target_type player, öffentliche Kennung), wer einen Kommentar schrieb (comment, seine Kennung, P129) oder die Verfasserin einer veröffentlichten Geschichte (fact, Fakt-ID). player und comment blenden Rangliste, Spielerkarte und Kommentare aus, fact die Geschichten in public.facts. Beides getrennt, kein Block verrät den Namen hinter einer Geschichte. Nur mit Konto, höchstens 500 Blocks. data: block_id, scope (player oder stories).';
commit;
