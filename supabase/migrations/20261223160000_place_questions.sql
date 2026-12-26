begin;
-- P130d (D49): Ortsfragen an eine KI, der Teil in der Datenbank. VORSCHLAG an
-- Dairen, noch nicht angenommen. Was er bringt, was offen ist und wie man ihn
-- ausprobiert: docs/rebuild/p130d-vorschlag-ortsfragen.md. Verhalten und
-- Testnummern (I1 bis I15): docs/rebuild/nv1-kommentare-faelle.md.
--
-- Nach dem Einspielen ist alles aus, und ohne freigegebene Ortsblätter bliebe es
-- auch danach unsichtbar. Einschalten ist eine Zeile:
--   update private.place_question_settings set enabled=true;
--
-- Muster wie überall: Tabellen unter RLS ohne Recht für eine API-Rolle, Zugriff nur
-- über Funktionen, die als fact_runtime laufen. Zwei Funktionen gehören der Edge
-- Function ask-place und niemandem sonst: begin_place_question und
-- finish_place_question. Wer sie aufrufen dürfte, läse damit alle Ortsblätter aus.
--
-- Eine Frage oder eine Antwort steht nur in einer Meldung. In keiner anderen
-- Tabelle, keiner Quittung und keiner Protokollzeile liegt der Wortlaut oder eine
-- Prüfsumme davon, denn kurze Fragen ließen sich daraus erraten.
--
-- Rückweg: erst select private.retire_place_questions('Grund',gen_random_uuid()), dann die
-- Funktionen und Tabellen dieser Datei löschen. Es ändert sich keine bestehende
-- Tabelle und keine bestehende Funktion.

-- 1. Tabellen ------------------------------------------------------------------------

-- Unser geprüfter Hintergrundtext zu einem Fakt. Er gilt nur für die Fassung, zu der
-- er geschrieben ist: nach einer Korrektur widerspräche die KI sonst dem neuen Text.
create table private.place_sheets (
 fact_id bigint not null references app.facts on delete cascade,
 language_code app.language_code not null,
 fact_revision bigint not null check(fact_revision>0),
 -- [{heading,text,source_name,source_url}], geprüft in save_editor_place_sheet. Name
 -- und Link stehen hier und nicht als Verweis auf fact_sources: ein Ortsblatt nutzt
 -- auch Quellen, die der Fakt nicht nennt, und bei Community-Fakten stammt die
 -- Quellenangabe von der Person.
 sections jsonb not null check(jsonb_typeof(sections)='array' and jsonb_array_length(sections) between 1 and 20),
 status text not null default 'draft' check(status in ('draft','published')),
 version bigint not null default 1 check(version>0),
 updated_at timestamptz not null default clock_timestamp(),
 primary key(fact_id,language_code)
);

-- Wer wann zu welchem Fakt gefragt hat, ohne Wortlaut. 60 Tage.
create table private.place_questions (
 operation_id uuid primary key,
 user_id uuid not null references app.profiles on delete restrict,
 fact_id bigint not null references app.facts on delete cascade,
 kind text not null check(kind in ('free','extra')),
 -- repeating: schon beantwortet, dieselbe Kennung holt die verlorene Antwort noch einmal.
 state text not null check(state in ('reserved','answered','unanswered','failed','repeating')),
 attempt integer not null check(attempt>0),
 repeated boolean not null default false,
 -- Beginn der Woche, zu der die Frage zählt.
 week timestamptz not null,
 -- Beginn des letzten Versuchs. Zwei Minuten danach gilt er als gescheitert.
 started_at timestamptz not null,
 -- Welches Ortsblatt geantwortet hat. Eine Meldung nimmt genau dieses zurück.
 sheet_language app.language_code not null, sheet_version bigint not null,
 check(not repeated or state='answered')
);
create index place_questions_owner on private.place_questions(user_id,week);
create index place_questions_age on private.place_questions(started_at);
create index place_questions_fact on private.place_questions(fact_id);

-- Was die Versuche gekostet haben, in Millionstel Dollar. Ohne Konto und ohne
-- Fremdschlüssel: die Zeilen überleben das Löschen eines Kontos, sonst sänke damit
-- das verbrauchte Budget. 13 Monate.
create table private.place_question_attempts (
 operation_id uuid not null, attempt integer not null check(attempt>0),
 started_at timestamptz not null, ended_at timestamptz,
 outcome text check(outcome in ('answered','unanswered','failed','unknown','blocked')),
 input_tokens integer check(input_tokens>=0), output_tokens integer check(output_tokens>=0),
 reserved_micro bigint not null check(reserved_micro>0), cost_micro bigint check(cost_micro>=0),
 primary key(operation_id,attempt),
 check((ended_at is null)=(outcome is null) and (ended_at is null)=(cost_micro is null))
);
create index place_question_attempts_budget on private.place_question_attempts(started_at) include(reserved_micro,cost_micro);

-- Gekaufte Fragen. Das Guthaben ist die Summe von questions_left. Eine zweite
-- Tabelle mit derselben Zahl könnte nur davon abweichen.
create table private.place_question_purchases (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references app.profiles on delete restrict,
 bought_at timestamptz not null default clock_timestamp(),
 questions integer not null check(questions>0), coins bigint not null check(coins>0),
 questions_left integer not null check(questions_left between 0 and questions)
);
create index place_question_purchases_owner on private.place_question_purchases(user_id,bought_at);

-- Eine Zeile. Preise in Millionstel Dollar je Million Token: 0,10 $ sind 100000.
create table private.place_question_settings (
 id boolean primary key default true check(id),
 enabled boolean not null default false,
 -- Steigt, sobald sich Anbieter oder Wortlaut der Einwilligung ändert.
 consent_version integer not null default 1 check(consent_version>0),
 timezone text not null default 'Europe/Berlin',
 questions_per_week integer not null default 5 check(questions_per_week between 0 and 100),
 pack_size integer not null default 5 check(pack_size between 1 and 100),
 pack_price bigint not null default 300 check(pack_price>0),
 packs_per_week integer not null default 2 check(packs_per_week between 0 and 20),
 model text not null default 'claude-haiku-5-5' check(btrim(model)<>''),
 input_price_micro bigint not null default 100000 check(input_price_micro>0),
 output_price_micro bigint not null default 500000 check(output_price_micro>0),
 max_input_tokens integer not null default 8000 check(max_input_tokens>0),
 max_output_tokens integer not null default 1500 check(max_output_tokens>0),
 daily_budget_micro bigint not null default 2000000 check(daily_budget_micro>=0),
 monthly_budget_micro bigint not null default 20000000 check(monthly_budget_micro>=0),
 paused_until timestamptz, paused_reason text check(btrim(paused_reason)<>'')
);
insert into private.place_question_settings default values;

-- Der einzige Ort mit Frage und Antwort im Wortlaut. Er geht sechs Monate nach der
-- Entscheidung weg, spätestens nach zwölf, und mit ihm das Konto.
create table private.place_answer_reports (
 id uuid primary key default gen_random_uuid(),
 user_id uuid references app.profiles on delete restrict,
 fact_id bigint not null references app.facts on delete cascade,
 question_id uuid not null unique,
 sheet_language app.language_code not null, sheet_version bigint not null,
 question text check(char_length(question) between 1 and 300),
 answer text check(char_length(answer) between 1 and 2000),
 reason text not null check(reason in ('untrue','source_mismatch','inappropriate','other')),
 details text check(char_length(details) between 1 and 500),
 state text not null default 'open' check(state in ('open','sheet_wrong','answer_wrong','no_issue')),
 created_at timestamptz not null default clock_timestamp(), decided_at timestamptz,
 check((state='open')=(decided_at is null)),
 check(num_nonnulls(user_id,question,answer) in (0,3) and (question is not null or details is null))
);
create index place_answer_reports_owner on private.place_answer_reports(user_id);
create index place_answer_reports_fact on private.place_answer_reports(fact_id);
create index place_answer_reports_text on private.place_answer_reports(created_at) where question is not null;

-- Jede Einwilligung ist eine eigene Zeile, damit sich nachweisen lässt, welchem
-- Wortlaut jemand wann zugestimmt hat und bis wann das galt.
create table app.account_consents (
 id bigint generated always as identity primary key,
 user_id uuid not null references app.profiles on delete restrict,
 kind text not null check(kind in ('place_questions')), version integer not null check(version>0),
 given_at timestamptz not null default clock_timestamp(), withdrawn_at timestamptz,
 check(withdrawn_at>=given_at)
);
create unique index account_consents_open on app.account_consents(user_id,kind,version) where withdrawn_at is null;
create index account_consents_owner on app.account_consents(user_id);

alter table private.place_sheets enable row level security;
alter table private.place_questions enable row level security;
alter table private.place_question_attempts enable row level security;
alter table private.place_question_purchases enable row level security;
alter table private.place_question_settings enable row level security;
alter table private.place_answer_reports enable row level security;
alter table app.account_consents enable row level security;
revoke all on private.place_sheets,private.place_questions,private.place_question_attempts,private.place_question_purchases,
 private.place_question_settings,private.place_answer_reports,app.account_consents from public,anon,authenticated,service_role;
grant select,insert,update,delete on private.place_sheets to fact_runtime;
grant select,insert,update,delete on private.place_questions,private.place_question_attempts,private.place_question_purchases,private.place_answer_reports to fact_runtime;
grant select,insert,delete,update(withdrawn_at) on app.account_consents to fact_runtime;
grant select,update(paused_until,paused_reason) on private.place_question_settings to fact_runtime;
create policy runtime_place_sheets on private.place_sheets to fact_runtime using(true) with check(true);
create policy runtime_place_questions on private.place_questions to fact_runtime using(true) with check(true);
create policy runtime_place_attempts on private.place_question_attempts to fact_runtime using(true) with check(true);
create policy runtime_place_purchases on private.place_question_purchases to fact_runtime using(true) with check(true);
create policy runtime_place_settings on private.place_question_settings to fact_runtime using(true) with check(true);
create policy runtime_place_reports on private.place_answer_reports to fact_runtime using(true) with check(true);
create policy runtime_consents on app.account_consents to fact_runtime using(true) with check(true);

-- Schon in anderen Vorschlägen (P127, P128). Zweimal schadet nicht.
grant usage on schema private to service_role;
grant create on schema private to fact_runtime;
set local role fact_runtime;

-- 2. Bausteine -----------------------------------------------------------------------
-- Wo es auf die Zeit ankommt, ist sie ein Parameter. So prüfen die Tests Mitternacht,
-- ohne die Uhr zu stellen. Die Funktionen für die Function und die App nehmen immer
-- die Uhr des Servers.

-- Montag 0 Uhr bis Montag 0 Uhr Ortszeit, wie ranking_week. Eigene Funktion, weil
-- jene fact_public_reader gehört.
create function private.place_question_week(p_zone text,p_at timestamptz) returns tstzrange language sql stable security invoker set search_path='' as $$
 select tstzrange(date_trunc('week',p_at at time zone p_zone) at time zone p_zone,
  (date_trunc('week',p_at at time zone p_zone)+interval '7 days') at time zone p_zone)
$$;
-- Ein Zeitpunkt, wie ihn die Function im Detail von 54000 liest.
create function private.place_question_time(p_at timestamptz) returns text language sql stable security invoker set search_path='' as $$
 select to_char(p_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
$$;
create function private.place_question_price(s private.place_question_settings,p_input bigint,p_output bigint) returns bigint language sql stable security invoker set search_path='' as $$
 select ceil((p_input::numeric*s.input_price_micro+p_output::numeric*s.output_price_micro)/1000000)::bigint
$$;
-- closed_at kommt erst mit P105. So gilt die Regel vorher und nachher, egal in
-- welcher Reihenfolge die beiden Migrationen laufen.
create function private.place_question_account_open(p_user uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from app.profiles p where p.id=p_user and to_jsonb(p)->>'closed_at' is null)
$$;
-- Das Ortsblatt, aus dem geantwortet würde: in p_language, sonst in der Grundsprache
-- des Fakts. Leer, wenn keines gilt.
create function private.place_sheet_for(p_fact bigint,p_language text) returns private.place_sheets language sql stable security invoker set search_path='' as $$
 select s from private.place_sheets s join app.facts f on f.id=s.fact_id join app.cities c on c.id=f.city_id
 where s.fact_id=p_fact and s.status='published' and f.status='published' and f.published_revision=s.fact_revision and c.status='live'
  and s.language_code in (p_language,f.default_language) order by s.language_code<>p_language limit 1
$$;
-- Verbraucht seit p_from. Laufende und verfallene Versuche zählen mit dem Höchstpreis.
create function private.place_question_spent(p_from timestamptz) returns bigint language sql stable security invoker set search_path='' as $$
 select coalesce(sum(coalesce(a.cost_micro,a.reserved_micro)),0)::bigint from private.place_question_attempts a where a.started_at>=p_from
$$;
-- Kann gerade niemand fragen? Aus, Pause, oder das Budget reicht nicht mehr für den
-- Höchstpreis eines Versuchs. Tag und Monat beginnen in derselben Zeitzone wie die Woche.
create function private.place_questions_paused(s private.place_question_settings,p_at timestamptz) returns boolean language sql stable security invoker set search_path='' as $$
 select not s.enabled or coalesce(s.paused_until>p_at,false)
  or private.place_question_spent(date_trunc('day',p_at at time zone s.timezone) at time zone s.timezone)+private.place_question_price(s,s.max_input_tokens,s.max_output_tokens)>s.daily_budget_micro
  or private.place_question_spent(date_trunc('month',p_at at time zone s.timezone) at time zone s.timezone)+private.place_question_price(s,s.max_input_tokens,s.max_output_tokens)>s.monthly_budget_micro
$$;
-- Der Vorrat ist gerechnet. Eine Reservierung, die zwei Minuten alt ist, zählt nicht
-- mehr, ohne dass dafür etwas laufen müsste.
create function private.place_question_stock(p_user uuid,s private.place_question_settings,p_at timestamptz,out free_left integer,out extra_left integer)
language sql stable security invoker set search_path='' as $$
 with mine as (
  select q.kind,q.state,q.week,q.state='reserved' and q.started_at>p_at-interval '2 minutes' as running from private.place_questions q where q.user_id=p_user
 )
 select greatest(0,s.questions_per_week-(select count(*) from mine
   where kind='free' and week=lower(private.place_question_week(s.timezone,p_at)) and (running or state in ('answered','repeating'))))::integer,
  greatest(0,coalesce((select sum(b.questions_left) from private.place_question_purchases b where b.user_id=p_user),0)
   -(select count(*) from mine where kind='extra' and running))::integer
$$;
create function private.place_question_packs_left(p_user uuid,s private.place_question_settings,p_at timestamptz) returns integer language sql stable security invoker set search_path='' as $$
 select greatest(0,s.packs_per_week-(select count(*) from private.place_question_purchases b
  where b.user_id=p_user and b.bought_at<@private.place_question_week(s.timezone,p_at)))::integer
$$;
create function private.place_question_consent(p_user uuid,p_version integer) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from app.account_consents c where c.user_id=p_user and c.kind='place_questions' and c.version=p_version and c.withdrawn_at is null)
$$;
-- Der Stand, wie ihn die App liest. p_user null ist ein Gast: ohne Zahlen.
create function private.place_question_status(p_user uuid,p_fact bigint,p_at timestamptz) returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare s private.place_question_settings; v_free integer; v_extra integer; v_renews timestamptz; v_packs integer; paused boolean;
begin
 select * into strict s from private.place_question_settings;
 paused:=private.place_questions_paused(s,p_at);
 if p_user is not null then
  select free_left,extra_left into v_free,v_extra from private.place_question_stock(p_user,s,p_at);
  v_renews:=upper(private.place_question_week(s.timezone,p_at));
  v_packs:=case when paused then 0 else private.place_question_packs_left(p_user,s,p_at) end;
 end if;
 return jsonb_build_object(
  -- Ein Blatt nur in einer anderen Sprache als der Grundsprache reicht nicht.
  'available',s.enabled and (p_fact is null or ((private.place_sheet_for(p_fact,'')).fact_id is not null
   and not exists(select 1 from app.facts f join app.user_blocks b on b.blocked_id=f.author_id where f.id=p_fact and b.blocker_id=p_user and b.scope='stories'))),
  'paused',paused,'consent_version',s.consent_version,'consent_given',p_user is not null and private.place_question_consent(p_user,s.consent_version),
  'collected',exists(select 1 from app.collected_facts c where c.user_id=p_user and c.fact_id=p_fact),
  'free_left',v_free,'extra_left',v_extra,'renews_at',v_renews,'pack_size',s.pack_size,'pack_price',s.pack_price,'packs_left',v_packs,'server_time',p_at);
end $$;

-- 3. Aufräumen und Konto löschen -------------------------------------------------------
-- Läuft bei jeder Frage, jeder Meldung und jeder Entscheidung mit, für alle Konten: wer
-- nie wieder fragt, dessen Zeilen blieben sonst liegen. Ein geplanter Lauf (D48) darf
-- sie zusätzlich aufrufen. skip locked, damit zwei Läufe nicht aufeinander warten.
create function private.forget_old_place_questions(p_at timestamptz) returns void language plpgsql security definer set search_path='' as $$
begin
 delete from private.place_questions where operation_id in (
  select operation_id from private.place_questions where started_at<p_at-interval '60 days' limit 500 for update skip locked);
 delete from private.place_question_purchases where id in (
  select id from private.place_question_purchases where questions_left=0 and bought_at<p_at-interval '60 days' limit 500 for update skip locked);
 delete from private.place_question_attempts where (operation_id,attempt) in (
  select operation_id,attempt from private.place_question_attempts where started_at<p_at-interval '13 months' limit 500 for update skip locked);
 update private.place_answer_reports set user_id=null,question=null,answer=null,details=null where id in (
  select id from private.place_answer_reports where question is not null and (decided_at<p_at-interval '6 months' or created_at<p_at-interval '12 months')
  limit 500 for update skip locked);
end $$;
-- Baustein für erase_closed_account (P79). Danach verweist hier keine Zeile mehr auf
-- die Person. Läuft gerade eine Frage, findet finish nur noch den Versuch und bucht
-- dessen Preis. Das Budget ändert sich nicht. Nimmt die Person ihre veröffentlichten
-- Geschichten mit, gehen deren Ortsblätter auch: Der Fakt bleibt als leere Nummer
-- stehen, das Löschen in seiner Zeile räumt sie also nicht weg.
create function private.erase_account_place_questions(p_user uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||p_user::text,0));
 delete from private.place_answer_reports where user_id=p_user;
 delete from private.place_questions where user_id=p_user;
 delete from private.place_question_purchases where user_id=p_user;
 delete from app.account_consents where user_id=p_user;
 delete from private.place_sheets s using app.facts f where f.id=s.fact_id and f.author_id=p_user and private.story_is_removed(f.id);
end $$;

-- 4. Fragen: nur für die Edge Function ----------------------------------------------------
-- Sperren immer in dieser Reihenfolge: Pause, Konto, Budget oder Coins. Alles, was
-- zählt, wird erst nach der Sperre gelesen (E-485).

create function private.place_question_begin_at(p_user uuid,p_fact_id bigint,p_language text,p_operation uuid,p_at timestamptz) returns jsonb
language plpgsql volatile security invoker set search_path='' as $$
declare
 v_at timestamptz; s private.place_question_settings; f app.facts; sheet private.place_sheets; q private.place_questions;
 stock record; tries timestamptz[]; v_free_at timestamptz; v_kind text; v_attempt integer; documents jsonb:='[]'; tx app.fact_texts;
begin
 if p_fact_id is null or p_operation is null or p_language is null or p_language<>all(private.app_languages()) then
  raise exception using errcode='22023',message='fact, app language and operation_id required';
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||coalesce(p_user::text,''),0));
 if not private.place_question_account_open(p_user) then raise exception using errcode='42501',message='registered account required'; end if;
 v_at:=coalesce(p_at,clock_timestamp());
 perform private.forget_old_place_questions(v_at);
 select * into strict s from private.place_question_settings;
 if not s.enabled or s.paused_until>v_at then raise exception using errcode='55000',message='paused'; end if;
 sheet:=private.place_sheet_for(p_fact_id,p_language);
 if sheet.fact_id is null then raise exception using errcode='55000',message='no sheet'; end if;
 if not exists(select 1 from app.collected_facts where user_id=p_user and fact_id=p_fact_id) then raise exception using errcode='55000',message='fact not collected'; end if;
 if not private.place_question_consent(p_user,s.consent_version) then raise exception using errcode='55000',message='consent required'; end if;

 select * into q from private.place_questions where operation_id=p_operation;
 if found then
  -- Dieselben Worte, ob die Kennung einer anderen Person gehört oder zu einem anderen Fakt.
  if q.user_id<>p_user or q.fact_id<>p_fact_id then raise exception using errcode='22023',message='operation_id belongs to another question'; end if;
  if q.state in ('reserved','repeating') and q.started_at>v_at-interval '2 minutes' then raise exception using errcode='55000',message='still running'; end if;
  if q.repeated then raise exception using errcode='55000',message='already answered'; end if;
 end if;

 -- Zehn Versuche je Stunde, zwanzig in 24 Stunden, auch die ohne Antwort.
 select array_agg(a.started_at order by a.started_at desc) into tries
 from private.place_question_attempts a join private.place_questions mine using(operation_id) where mine.user_id=p_user and a.started_at>v_at-interval '24 hours';
 v_free_at:=greatest(case when tries[10]>v_at-interval '1 hour' then tries[10]+interval '1 hour' end,tries[20]+interval '24 hours');
 if v_free_at is not null then raise exception using errcode='54000',message='too many questions',detail=private.place_question_time(v_free_at); end if;

 -- Eine Wiederholung nach einer Antwort kostet die Person nichts und behält ihre Woche.
 if q.state in ('answered','repeating') then v_kind:=q.kind;
 else
  stock:=private.place_question_stock(p_user,s,v_at);
  v_kind:=case when stock.free_left>0 then 'free' when stock.extra_left>0 then 'extra' end;
  if v_kind is null then raise exception using errcode='55000',message='no questions left'; end if;
 end if;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.budget',0));
 if private.place_questions_paused(s,v_at) then raise exception using errcode='55000',message='paused'; end if;

 -- Nummern laufen je Kennung weiter, auch wenn deren Zeile nach 60 Tagen weg ist.
 select coalesce(max(attempt),0)+1 into v_attempt from private.place_question_attempts where operation_id=p_operation;
 insert into private.place_question_attempts(operation_id,attempt,started_at,reserved_micro)
 values(p_operation,v_attempt,v_at,private.place_question_price(s,s.max_input_tokens,s.max_output_tokens));
 if q.operation_id is null then
  insert into private.place_questions(operation_id,user_id,fact_id,kind,state,attempt,week,started_at,sheet_language,sheet_version)
  values(p_operation,p_user,p_fact_id,v_kind,'reserved',v_attempt,lower(private.place_question_week(s.timezone,v_at)),v_at,sheet.language_code,sheet.version);
 else
  update private.place_questions set kind=v_kind,attempt=v_attempt,started_at=v_at,sheet_language=sheet.language_code,sheet_version=sheet.version,
   state=case when q.state in ('answered','repeating') then 'repeating' else 'reserved' end,
   week=case when q.state in ('answered','repeating') then q.week else lower(private.place_question_week(s.timezone,v_at)) end
  where operation_id=p_operation;
 end if;

 -- Der Text einer Geschichte aus der Community geht nie an die KI: ein darin
 -- versteckter Befehl träfe alle anderen.
 select * into f from app.facts where id=p_fact_id;
 if f.origin='editorial' then
  select * into tx from app.fact_texts t where t.fact_id=p_fact_id and t.translation_status='approved' and t.language_code in (p_language,f.default_language)
  order by t.language_code<>p_language limit 1;
  if btrim(coalesce(tx.title,''))<>'' and btrim(coalesce(tx.body,''))<>'' then
   documents:=documents||jsonb_build_object('kind','fact','heading',btrim(tx.title),'text',private.place_story_text(tx),'language',tx.language_code,'source_name',null,'source_url',null);
  end if;
 end if;
 documents:=documents||(select jsonb_agg(jsonb_build_object('kind','sheet','heading',e.v->>'heading','text',e.v->>'text','language',sheet.language_code,
   'source_name',e.v->>'source_name','source_url',e.v->>'source_url') order by e.n) from jsonb_array_elements(sheet.sections) with ordinality e(v,n));
 return jsonb_build_object('attempt',v_attempt,'model',s.model,'max_output_tokens',s.max_output_tokens,'documents',documents);
exception when unique_violation then
 -- Eine andere Person nahm im selben Moment dieselbe Kennung.
 raise exception using errcode='22023',message='operation_id belongs to another question';
end $$;
create function private.place_story_text(t app.fact_texts) returns text language sql stable security invoker set search_path='' as $$
 select concat_ws(E'\n\n',nullif(btrim(t.body),''),nullif(btrim(t.body_extra),''),nullif(btrim(t.body_background),''),nullif(btrim(t.body_today),''))
$$;

create function private.place_question_finish_at(p_operation uuid,p_attempt integer,p_outcome text,p_input_tokens integer,p_output_tokens integer,p_at timestamptz) returns jsonb
language plpgsql volatile security invoker set search_path='' as $$
declare s private.place_question_settings; a private.place_question_attempts; q private.place_questions; v_at timestamptz; v_user uuid; v_late boolean; v_state text;
begin
 if p_operation is null or p_attempt is null or p_outcome is null or p_outcome not in ('answered','unanswered','failed','unknown','blocked') or p_input_tokens<0 or p_output_tokens<0 then
  raise exception using errcode='22023',message='operation_id, attempt, outcome and token counts required';
 end if;
 select * into a from private.place_question_attempts where operation_id=p_operation and attempt=p_attempt;
 if not found then raise exception using errcode='22023',message='unknown attempt'; end if;
 -- Der Anbieter lehnt uns ab. Vor der Sperre für das Konto, denn retire_place_questions
 -- nimmt beides in derselben Reihenfolge.
 if p_outcome='blocked' and a.ended_at is null then
  v_at:=coalesce(p_at,clock_timestamp());
  update private.place_question_settings set paused_until=greatest(coalesce(paused_until,v_at),v_at+interval '15 minutes'),paused_reason='provider refused the request';
 end if;
 select user_id into v_user from private.place_questions where operation_id=p_operation;
 if found then perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||v_user::text,0)); end if;
 v_at:=coalesce(p_at,clock_timestamp());
 select * into strict s from private.place_question_settings;
 select * into a from private.place_question_attempts where operation_id=p_operation and attempt=p_attempt for update;
 if a.ended_at is null then
  update private.place_question_attempts set ended_at=v_at,outcome=p_outcome,input_tokens=p_input_tokens,output_tokens=p_output_tokens,
   cost_micro=case when p_outcome in ('failed','blocked') then 0 when p_outcome='unknown' or p_input_tokens is null or p_output_tokens is null then reserved_micro
    else private.place_question_price(s,p_input_tokens,p_output_tokens) end
  where operation_id=p_operation and attempt=p_attempt;
  -- Ein spätes Ergebnis des ersten Versuchs lässt den zweiten in Ruhe.
  select * into q from private.place_questions where operation_id=p_operation and attempt=p_attempt;
  if q.state in ('reserved','repeating') then
   -- Nach zwei Minuten ist der Vorrat schon wieder frei. Nur der Preis steht jetzt fest.
   v_late:=a.started_at<=v_at-interval '2 minutes';
   v_state:=case when q.state='repeating' then 'answered' when v_late or p_outcome not in ('answered','unanswered') then 'failed' else p_outcome end;
   update private.place_questions set state=v_state,repeated=q.state='repeating' and not v_late and p_outcome in ('answered','unanswered') where operation_id=p_operation;
   -- Die älteste zuerst. Ist inzwischen nichts mehr übrig (retire), bleibt die Antwort umsonst.
   if q.state='reserved' and v_state='answered' and q.kind='extra' then
    update private.place_question_purchases set questions_left=questions_left-1 where id=(
     select id from private.place_question_purchases where user_id=q.user_id and questions_left>0 order by bought_at,id limit 1);
   end if;
  end if;
 end if;
 -- Nach dem Löschen des Kontos gibt es keinen Stand mehr.
 select user_id,fact_id into q.user_id,q.fact_id from private.place_questions where operation_id=p_operation;
 return case when q.user_id is not null then private.place_question_status(q.user_id,q.fact_id,v_at) end;
end $$;

create function private.begin_place_question(p_user uuid,p_fact_id bigint,p_language text,p_operation uuid) returns jsonb language sql volatile security definer set search_path='' as $$
 select private.place_question_begin_at(p_user,p_fact_id,p_language,p_operation,null)
$$;
create function private.finish_place_question(p_operation uuid,p_attempt integer,p_outcome text,p_input_tokens integer,p_output_tokens integer) returns jsonb language sql volatile security definer set search_path='' as $$
 select private.place_question_finish_at(p_operation,p_attempt,p_outcome,p_input_tokens,p_output_tokens,null)
$$;

-- 5. Für die App --------------------------------------------------------------------------
create function private.get_place_question_status(p_fact_id bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select private.place_question_status(case when private.is_registered() then private.request_actor() end,p_fact_id,clock_timestamp())
$$;

create function private.set_consent(p_kind text,p_version integer,p_given boolean,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); s private.place_question_settings;
begin
 args:=jsonb_build_object('kind',p_kind,'version',p_version,'given',p_given);
 cached:=private.command_begin(p_operation,'set_consent',args); if cached is not null then return cached; end if;
 if p_kind is distinct from 'place_questions' or p_version is null or p_given is null then raise exception using errcode='22023',message='consent kind, version and decision required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||actor::text,0));
 select * into strict s from private.place_question_settings;
 if p_given then
  if not s.enabled then raise exception using errcode='55000',message='paused'; end if;
  if p_version<>s.consent_version then raise exception using errcode='40001',message='consent version changed',detail=s.consent_version::text; end if;
  insert into app.account_consents(user_id,kind,version) values(actor,p_kind,p_version) on conflict do nothing;
 else
  -- Widerrufen geht immer, auch abgeschaltet, und gilt für jede Fassung.
  update app.account_consents set withdrawn_at=greatest(clock_timestamp(),given_at) where user_id=actor and kind=p_kind and withdrawn_at is null;
 end if;
 return private.command_finish(p_operation,'set_consent',args,null,jsonb_build_object('kind',p_kind,'consent_version',s.consent_version,'consent_given',p_given));
end $$;

create function private.buy_place_questions(p_shown_price bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); s private.place_question_settings; v_at timestamptz; stock record; balance bigint;
begin
 args:=jsonb_build_object('shown_price',p_shown_price);
 cached:=private.command_begin(p_operation,'buy_place_questions',args); if cached is not null then return cached; end if;
 if p_shown_price is null then raise exception using errcode='22023',message='shown price required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||actor::text,0));
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 v_at:=clock_timestamp();
 if not private.place_question_account_open(actor) then raise exception using errcode='42501',message='registered account required'; end if;
 select * into strict s from private.place_question_settings;
 -- Wer nicht fragen kann oder will, dem verkaufen wir nichts.
 if private.place_questions_paused(s,v_at) then raise exception using errcode='55000',message='paused'; end if;
 if not private.place_question_consent(actor,s.consent_version) then raise exception using errcode='55000',message='consent required'; end if;
 if s.pack_price<>p_shown_price then raise exception using errcode='40001',message='pack price changed',detail=s.pack_price::text; end if;
 if private.place_question_packs_left(actor,s,v_at)<1 then
  raise exception using errcode='54000',message='weekly pack limit reached',detail=private.place_question_time(upper(private.place_question_week(s.timezone,v_at)));
 end if;
 -- Journal vor Guthaben, wie buy_cosmetic_item. Reicht es nicht, rollt die Ausnahme alles zurück.
 insert into private.wallet_entries(user_id,kind,source_key,coin_delta) values(actor,'purchase','place_questions:'||p_operation::text,-s.pack_price);
 update app.wallet_balances set coin_balance=coin_balance-s.pack_price,version=version+1,updated_at=clock_timestamp() where user_id=actor and coin_balance>=s.pack_price returning coin_balance into balance;
 if not found then raise exception using errcode='55000',message='not enough coins',detail=coalesce((select coin_balance from app.wallet_balances where user_id=actor),0)::text; end if;
 insert into private.place_question_purchases(user_id,bought_at,questions,coins,questions_left) values(actor,v_at,s.pack_size,s.pack_price,s.pack_size);
 stock:=private.place_question_stock(actor,s,v_at);
 return private.command_finish(p_operation,'buy_place_questions',args,null,jsonb_build_object('questions',s.pack_size,'paid_coins',s.pack_price,'coin_balance',balance,
  'extra_left',stock.extra_left,'packs_left',private.place_question_packs_left(actor,s,v_at)));
end $$;

create function private.report_place_answer(p_question uuid,p_text text,p_answer text,p_reason text,p_details text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); q private.place_questions; v_id uuid; v_details text:=nullif(btrim(p_details),'');
begin
 -- Ohne die drei Texte: die Quittung lässt sich nie löschen, und aus ihrer Prüfsumme
 -- ließe sich eine kurze Frage erraten.
 args:=jsonb_build_object('question',p_question,'reason',p_reason);
 cached:=private.command_begin(p_operation,'report_place_answer',args); if cached is not null then return cached; end if;
 if p_reason is null or p_reason not in ('untrue','source_mismatch','inappropriate','other') or coalesce(char_length(btrim(p_text)),0) not between 1 and 300
  or coalesce(char_length(btrim(p_answer)),0) not between 1 and 2000 or char_length(v_details)>500 then
  raise exception using errcode='22023',message='question, answer, reason and at most 500 characters of details required';
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||actor::text,0));
 select * into q from private.place_questions where operation_id=p_question and user_id=actor and state in ('answered','repeating');
 if not found then raise exception using errcode='22023',message='own answered question required'; end if;
 insert into private.place_answer_reports(user_id,fact_id,question_id,sheet_language,sheet_version,question,answer,reason,details)
 values(actor,q.fact_id,p_question,q.sheet_language,q.sheet_version,btrim(p_text),btrim(p_answer),p_reason,v_details)
 on conflict(question_id) do nothing returning id into v_id;
 if v_id is null then raise exception using errcode='23505',message='answer already reported'; end if;
 perform private.forget_old_place_questions(clock_timestamp());
 return private.command_finish(p_operation,'report_place_answer',args,null,jsonb_build_object('report_id',v_id));
end $$;

-- 6. Redaktion: Ortsblätter ------------------------------------------------------------------
-- Der Plan nannte nur die Tabelle. Ohne diese drei käme ein Ortsblatt nur mit vollen
-- Rechten hinein, ohne Prüfung und ohne Protokoll.
create function private.save_editor_place_sheet(p_fact_id bigint,p_language text,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; e jsonb; v private.place_sheets; v_revision integer; v_size integer:=0;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('fact_id',p_fact_id,'language',p_language,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_place_sheet',args); if cached is not null then return cached; end if;
 perform private.editor_object(p_payload,array['payload_version','fact_revision','sections'],array['payload_version','fact_revision','sections']);
 if p_payload->'payload_version'<>'1'::jsonb then raise exception using errcode='22023',message='payload_version 1 required'; end if;
 v_revision:=private.editor_integer(p_payload->'fact_revision',1,2147483647,false);
 if p_language is null or p_language<>all(private.app_languages()) or p_expected_version is null then raise exception using errcode='22023',message='app language and expected version required'; end if;
 if jsonb_typeof(p_payload->'sections')<>'array' or jsonb_array_length(p_payload->'sections') not between 1 and 20 then raise exception using errcode='22023',message='1 to 20 sections required'; end if;
 for e in select value from jsonb_array_elements(p_payload->'sections') loop
  perform private.editor_object(e,array['heading','text','source_name','source_url'],array['heading','text','source_name']);
  perform private.editor_text_fields(e,array['heading','text','source_name','source_url'],49152);
  if coalesce(char_length(btrim(e->>'heading')),0) not between 1 and 120 or btrim(coalesce(e->>'text',''))='' or coalesce(char_length(btrim(e->>'source_name')),0) not between 1 and 200
   or (e->>'source_url') !~ '^https://[^[:space:]]+$' or char_length(e->>'source_url')>500 then
   raise exception using errcode='22023',message='section needs heading, text, source name and an https link or none';
  end if;
  -- Steuerzeichen, unsichtbare Zeichen und Schreibrichtungen: darin ließe sich ein
  -- Befehl an die KI verstecken, den beim Lesen niemand sieht.
  if concat(e->>'heading',e->>'text',e->>'source_name') ~ '[\u0001-\u0009\u000B-\u001F\u007F-\u009F\u00AD\u180E\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF\uFFF0-\uFFFB\U000E0000-\U000E0FFF]' then
   raise exception using errcode='22023',message='invisible characters in section';
  end if;
  v_size:=v_size+char_length(e->>'heading')+char_length(e->>'text');
 end loop;
 if v_size>12000 then raise exception using errcode='22023',message='sheet has more than 12000 characters'; end if;
 if not exists(select 1 from app.facts where id=p_fact_id) then raise exception using errcode='22023',message='fact required'; end if;
 if p_expected_version=0 then
  insert into private.place_sheets(fact_id,language_code,fact_revision,sections) values(p_fact_id,p_language,v_revision,p_payload->'sections') on conflict do nothing returning * into v;
 else
  -- Auch ein veröffentlichtes Blatt wird damit wieder Entwurf, bis es jemand freigibt.
  update private.place_sheets set fact_revision=v_revision,sections=p_payload->'sections',status='draft',version=version+1,updated_at=clock_timestamp()
  where fact_id=p_fact_id and language_code=p_language and version=p_expected_version returning * into v;
 end if;
 if v.fact_id is null then raise exception using errcode='40001',message='place sheet version conflict'; end if;
 return private.command_finish(p_operation,'save_editor_place_sheet',args,v.version,jsonb_build_object('fact_id',p_fact_id,'language',p_language,'state',v.status));
end $$;

create function private.publish_place_sheet(p_fact_id bigint,p_language text,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; v private.place_sheets; v_story integer;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('fact_id',p_fact_id,'language',p_language,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'publish_place_sheet',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='publication reason required'; end if;
 select * into v from private.place_sheets where fact_id=p_fact_id and language_code=p_language and version=p_expected_version and status='draft' for update;
 if not found then raise exception using errcode='40001',message='place sheet state/version conflict'; end if;
 if not exists(select 1 from app.facts where id=p_fact_id and status='published' and published_revision=v.fact_revision) then
  raise exception using errcode='23514',message='sheet must match the published revision of its fact';
 end if;
 select max(char_length(t.title)+char_length(private.place_story_text(t))) into v_story from app.fact_texts t join app.facts f on f.id=t.fact_id
 where t.fact_id=p_fact_id and t.translation_status='approved' and f.origin='editorial';
 if coalesce(v_story,0)+(select sum(char_length(x->>'heading')+char_length(x->>'text')) from jsonb_array_elements(v.sections) x)>16000 then
  raise exception using errcode='23514',message='sheet and story together have more than 16000 characters';
 end if;
 update private.place_sheets set status='published',version=version+1,updated_at=clock_timestamp() where fact_id=p_fact_id and language_code=p_language returning * into v;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),'publish','place_sheet',p_fact_id::text||':'||p_language,p_reason,p_operation,jsonb_build_object('version',v.version,'fact_revision',v.fact_revision));
 return private.command_finish(p_operation,'publish_place_sheet',args,v.version,jsonb_build_object('fact_id',p_fact_id,'language',p_language,'state',v.status));
end $$;

create function private.get_editor_place_sheets(p_fact_id bigint) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('fact_id',v.fact_id,'language',v.language_code,'fact_revision',v.fact_revision,'sections',v.sections,'state',v.status,
   'version',v.version,'updated_at',v.updated_at,'current',f.published_revision is not distinct from v.fact_revision) order by v.language_code)
  from private.place_sheets v join app.facts f on f.id=v.fact_id where v.fact_id=p_fact_id),'[]'::jsonb);
end $$;

-- 7. Moderation ------------------------------------------------------------------------------
create function private.list_place_answer_reports() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('report_id',r.id,'fact_id',r.fact_id,
   'fact_title',(select t.title from app.fact_texts t where t.fact_id=r.fact_id and t.language_code='de'),
   'question',r.question,'answer',r.answer,'reason',r.reason,'details',r.details,'created_at',r.created_at,'sheet_language',r.sheet_language,
   'sheet_unchanged',exists(select 1 from private.place_sheets v where v.fact_id=r.fact_id and v.language_code=r.sheet_language and v.version=r.sheet_version)) order by r.created_at,r.id)
  from (select * from private.place_answer_reports where state='open' and question is not null order by created_at,id limit 200) r),'[]'::jsonb);
end $$;

create function private.decide_place_answer_report(p_id uuid,p_decision text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r private.place_answer_reports; v_withdrawn boolean:=false;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 args:=jsonb_build_object('id',p_id,'decision',p_decision);
 cached:=private.command_begin(p_operation,'decide_place_answer_report',args); if cached is not null then return cached; end if;
 if p_decision is null or p_decision not in ('sheet_wrong','answer_wrong','no_issue') then raise exception using errcode='22023',message='decision required'; end if;
 update private.place_answer_reports set state=p_decision,decided_at=greatest(clock_timestamp(),created_at) where id=p_id and state='open' returning * into r;
 if not found then raise exception using errcode='40001',message='report state conflict'; end if;
 if p_decision='sheet_wrong' then
  -- Nur das Blatt, das geantwortet hat. Ist es inzwischen verbessert, bleibt es stehen.
  update private.place_sheets set status='draft',version=version+1,updated_at=clock_timestamp()
  where fact_id=r.fact_id and language_code=r.sheet_language and version=r.sheet_version and status='published';
  v_withdrawn:=found;
 end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),'decide','place_answer_report',p_id::text,p_decision,p_operation,jsonb_build_object('fact_id',r.fact_id,'sheet_withdrawn',v_withdrawn));
 perform private.forget_old_place_questions(clock_timestamp());
 return private.command_finish(p_operation,'decide_place_answer_report',args,null,jsonb_build_object('report_id',p_id,'state',r.state,'sheet_withdrawn',v_withdrawn));
end $$;

create function private.get_place_question_health() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s private.place_question_settings; v_at timestamptz:=clock_timestamp(); v_month timestamptz; v_day timestamptz;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 select * into strict s from private.place_question_settings;
 v_month:=date_trunc('month',v_at at time zone s.timezone) at time zone s.timezone; v_day:=date_trunc('day',v_at at time zone s.timezone) at time zone s.timezone;
 return (select jsonb_build_object('enabled',s.enabled,'paused',private.place_questions_paused(s,v_at),
   'paused_until',case when s.paused_until>v_at then s.paused_until end,'paused_reason',case when s.paused_until>v_at then s.paused_reason end,
   'day_spent_micro',private.place_question_spent(v_day),'day_budget_micro',s.daily_budget_micro,
   'month_spent_micro',private.place_question_spent(v_month),'month_budget_micro',s.monthly_budget_micro,
   'attempts',count(*),'answered',count(*) filter(where outcome='answered'),'unanswered',count(*) filter(where outcome='unanswered'),
   'failed',count(*) filter(where outcome in ('failed','unknown','blocked') or (outcome is null and started_at<=v_at-interval '2 minutes')),
   'input_tokens',coalesce(sum(input_tokens),0),'output_tokens',coalesce(sum(output_tokens),0),'highest_input_tokens',max(input_tokens),
   'open_reports',(select count(*) from private.place_answer_reports where state='open' and question is not null),
   'server_time',v_at)
  from private.place_question_attempts where started_at>=v_month);
end $$;

-- 8. Rechte ----------------------------------------------------------------------------------
-- fact_runtime legt an, und neue Funktionen darf ab Werk jeder ausführen.
revoke execute on function private.place_question_week(text,timestamptz),private.place_question_time(timestamptz),
 private.place_question_price(private.place_question_settings,bigint,bigint),private.place_question_account_open(uuid),private.place_sheet_for(bigint,text),
 private.place_question_spent(timestamptz),private.place_questions_paused(private.place_question_settings,timestamptz),
 private.place_question_stock(uuid,private.place_question_settings,timestamptz),private.place_question_packs_left(uuid,private.place_question_settings,timestamptz),
 private.place_question_consent(uuid,integer),private.place_question_status(uuid,bigint,timestamptz),private.forget_old_place_questions(timestamptz),
 private.erase_account_place_questions(uuid),private.place_question_begin_at(uuid,bigint,text,uuid,timestamptz),private.place_story_text(app.fact_texts),
 private.place_question_finish_at(uuid,integer,text,integer,integer,timestamptz),private.begin_place_question(uuid,bigint,text,uuid),
 private.finish_place_question(uuid,integer,text,integer,integer),private.get_place_question_status(bigint),private.set_consent(text,integer,boolean,uuid),
 private.buy_place_questions(bigint,uuid),private.report_place_answer(uuid,text,text,text,text,uuid),
 private.save_editor_place_sheet(bigint,text,bigint,jsonb,uuid),private.publish_place_sheet(bigint,text,bigint,text,uuid),private.get_editor_place_sheets(bigint),
 private.list_place_answer_reports(),private.decide_place_answer_report(uuid,text,uuid),private.get_place_question_health() from public,anon,authenticated,service_role;
grant execute on function private.begin_place_question(uuid,bigint,text,uuid),private.finish_place_question(uuid,integer,text,integer,integer) to service_role;
grant execute on function private.get_place_question_status(bigint) to anon,authenticated;
grant execute on function private.set_consent(text,integer,boolean,uuid),private.buy_place_questions(bigint,uuid),private.report_place_answer(uuid,text,text,text,text,uuid),
 private.save_editor_place_sheet(bigint,text,bigint,jsonb,uuid),private.publish_place_sheet(bigint,text,bigint,text,uuid),private.get_editor_place_sheets(bigint),
 private.list_place_answer_reports(),private.decide_place_answer_report(uuid,text,uuid),private.get_place_question_health() to authenticated;
-- Die Tests rufen diese Bausteine mit festem Zeitpunkt auf, wie bei ranking_week.
grant execute on function private.place_question_week(text,timestamptz),private.place_question_time(timestamptz),private.place_question_spent(timestamptz),
 private.place_question_price(private.place_question_settings,bigint,bigint) to postgres;
-- erase_closed_account (P79) läuft als postgres. Ohne dieses Recht scheitert jede Kontolöschung (E-968).
grant execute on function private.erase_account_place_questions(uuid) to postgres;
set local role postgres;
revoke create on schema private from fact_runtime;

-- Das Ende für immer, nur von Hand mit vollen Rechten: schaltet ab und zahlt jede übrige
-- gekaufte Frage anteilig in Coins zurück, je Paket aufgerundet. Alles oder nichts.
-- Ein zweiter Lauf findet nichts mehr und zahlt nichts. Als postgres, weil hier für
-- fremde Konten gebucht wird, und das darf fact_runtime aus gutem Grund nicht.
create function private.retire_place_questions(p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare r record; v_coins bigint; v_accounts integer:=0; v_total bigint:=0;
begin
 if p_operation is null or btrim(coalesce(p_reason,''))='' then raise exception using errcode='22023',message='reason and operation_id required'; end if;
 update private.place_question_settings set enabled=false;
 for r in select distinct user_id from private.place_question_purchases where questions_left>0 order by user_id loop
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.place_questions.user:'||r.user_id::text,0));
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||r.user_id::text,0));
  select sum(ceil(coins::numeric*questions_left/questions))::bigint into v_coins from private.place_question_purchases where user_id=r.user_id and questions_left>0;
  continue when v_coins is null;
  insert into private.wallet_entries(user_id,kind,source_key,coin_delta,reason) values(r.user_id,'adjustment','place_questions_retired:'||p_operation::text,v_coins,p_reason);
  insert into app.wallet_balances(user_id,coin_balance) values(r.user_id,v_coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
  update private.place_question_purchases set questions_left=0 where user_id=r.user_id;
  v_accounts:=v_accounts+1; v_total:=v_total+v_coins;
 end loop;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('retire','place_questions','all',p_reason,p_operation,jsonb_build_object('accounts',v_accounts,'coins',v_total));
 return jsonb_build_object('accounts',v_accounts,'coins',v_total);
end $$;
revoke execute on function private.retire_place_questions(text,uuid) from public,anon,authenticated,service_role;

create function public.get_place_question_status(p_fact_id bigint) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_place_question_status(p_fact_id) $$;
comment on function public.get_place_question_status(bigint) is 'P130: was die App über Ortsfragen zeigt, auch für Gäste (dann ohne Zahlen). p_fact_id null: nur der Stand des Kontos, available heißt dann eingeschaltet. Felder: available, paused, consent_version, consent_given, collected, free_left, extra_left, renews_at, pack_size, pack_price, packs_left, server_time.';
create function public.begin_place_question(p_user uuid,p_fact_id bigint,p_language text,p_operation uuid) returns jsonb language sql volatile security invoker set search_path='' as $$ select private.begin_place_question(p_user,p_fact_id,p_language,p_operation) $$;
comment on function public.begin_place_question(uuid,bigint,text,uuid) is 'P130, nur für die Edge Function ask-place: prüft, legt eine Frage und den Höchstpreis zurück und liefert attempt, model, max_output_tokens, documents. Fehler in dieser Reihenfolge: 22023; 42501; 55000 paused, no sheet, fact not collected, consent required; 22023 fremde Kennung; 55000 still running, already answered; 54000 mit Zeitpunkt im detail; 55000 no questions left, paused.';
create function public.finish_place_question(p_operation uuid,p_attempt integer,p_outcome text,p_input_tokens integer,p_output_tokens integer) returns jsonb language sql volatile security invoker set search_path='' as $$ select private.finish_place_question(p_operation,p_attempt,p_outcome,p_input_tokens,p_output_tokens) $$;
comment on function public.finish_place_question(uuid,integer,text,integer,integer) is 'P130, nur für die Edge Function ask-place: schließt genau diesen Versuch ab, zweimal gesendet ändert nichts. p_outcome answered, unanswered, failed, unknown oder blocked (dann 15 Minuten Pause für alle). Tokenzahl null: der Höchstpreis wird gebucht. Liefert den Stand wie get_place_question_status, null nach dem Löschen des Kontos.';
create function public.set_consent(p_kind text,p_version integer,p_given boolean,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.set_consent(p_kind,p_version,p_given,p_operation) $$;
comment on function public.set_consent(text,integer,boolean,uuid) is 'P130: gibt oder widerruft eine Einwilligung (p_kind place_questions). Zustimmen geht nur zur gültigen Fassung (sonst 40001, sie steht im detail) und nur, solange Ortsfragen an sind (55000 paused). Widerrufen geht immer. data: kind, consent_version, consent_given.';
create function public.buy_place_questions(p_shown_price bigint,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.buy_place_questions(p_shown_price,p_operation) $$;
comment on function public.buy_place_questions(bigint,uuid) is 'P130: kauft ein Paket Fragen für Coins. Fehler: 55000 paused, consent required, not enough coins; 40001 pack price changed (neuer Preis im detail); 54000 weekly pack limit reached (Zeitpunkt im detail). data: questions, paid_coins, coin_balance, extra_left, packs_left.';
create function public.report_place_answer(p_question uuid,p_text text,p_answer text,p_reason text,p_details text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.report_place_answer(p_question,p_text,p_answer,p_reason,p_details,p_operation) $$;
comment on function public.report_place_answer(uuid,text,text,text,text,uuid) is 'P130: meldet die Antwort auf eine eigene Frage der letzten 60 Tage, einmal (danach 23505). p_question ist die operation_id der Frage. Gründe: untrue, source_mismatch, inappropriate, other. Frage und Antwort kommen vom Gerät: ein Hinweis, kein Beweis. data: report_id.';
create function public.save_editor_place_sheet(p_fact_id bigint,p_language text,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.save_editor_place_sheet(p_fact_id,p_language,p_expected_version,p_payload,p_operation) $$;
comment on function public.save_editor_place_sheet(bigint,text,bigint,jsonb,uuid) is 'P130, Redaktion: speichert ein Ortsblatt als Entwurf, auch ein veröffentlichtes wird damit wieder Entwurf. Version 0 legt an. payload: payload_version 1, fact_revision, sections [heading, text, source_name, source_url (https oder fehlt)], höchstens 20 Abschnitte und 12000 Zeichen.';
create function public.publish_place_sheet(p_fact_id bigint,p_language text,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.publish_place_sheet(p_fact_id,p_language,p_expected_version,p_reason,p_operation) $$;
comment on function public.publish_place_sheet(bigint,text,bigint,text,uuid) is 'P130, Redaktion: gibt ein Ortsblatt frei. Es muss zur veröffentlichten Fassung des Fakts gehören und darf mit dessen Text höchstens 16000 Zeichen haben (23514).';
create function public.get_editor_place_sheets(p_fact_id bigint) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_editor_place_sheets(p_fact_id) $$;
comment on function public.get_editor_place_sheets(bigint) is 'P130, Redaktion: die Ortsblätter eines Fakts. current false: der Fakt ist inzwischen korrigiert.';
create function public.list_place_answer_reports() returns jsonb language sql stable security invoker set search_path='' as $$ select private.list_place_answer_reports() $$;
comment on function public.list_place_answer_reports() is 'P130, Moderation: die ältesten 200 offenen Meldungen zu Antworten, ohne die meldende Person.';
create function public.decide_place_answer_report(p_id uuid,p_decision text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.decide_place_answer_report(p_id,p_decision,p_operation) $$;
comment on function public.decide_place_answer_report(uuid,text,uuid) is 'P130, Moderation: sheet_wrong nimmt das Ortsblatt zurück, das geantwortet hat, answer_wrong und no_issue nicht. Schon entschieden: 40001. data: report_id, state, sheet_withdrawn.';
create function public.get_place_question_health() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_place_question_health() $$;
comment on function public.get_place_question_health() is 'P130, Moderation: Ausgaben und Budget von Tag und Monat in Millionstel Dollar, Anteil ohne Antwort, Pause mit Grund, offene Meldungen.';
revoke execute on function public.get_place_question_status(bigint),public.begin_place_question(uuid,bigint,text,uuid),public.finish_place_question(uuid,integer,text,integer,integer),
 public.set_consent(text,integer,boolean,uuid),public.buy_place_questions(bigint,uuid),public.report_place_answer(uuid,text,text,text,text,uuid),
 public.save_editor_place_sheet(bigint,text,bigint,jsonb,uuid),public.publish_place_sheet(bigint,text,bigint,text,uuid),public.get_editor_place_sheets(bigint),
 public.list_place_answer_reports(),public.decide_place_answer_report(uuid,text,uuid),public.get_place_question_health() from public,anon,authenticated,service_role;
grant execute on function public.begin_place_question(uuid,bigint,text,uuid),public.finish_place_question(uuid,integer,text,integer,integer) to service_role;
grant execute on function public.get_place_question_status(bigint) to anon,authenticated;
grant execute on function public.set_consent(text,integer,boolean,uuid),public.buy_place_questions(bigint,uuid),public.report_place_answer(uuid,text,text,text,text,uuid),
 public.save_editor_place_sheet(bigint,text,bigint,jsonb,uuid),public.publish_place_sheet(bigint,text,bigint,text,uuid),public.get_editor_place_sheets(bigint),
 public.list_place_answer_reports(),public.decide_place_answer_report(uuid,text,uuid),public.get_place_question_health() to authenticated;
commit;
