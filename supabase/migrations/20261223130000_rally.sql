begin;
-- 033 (P126), VORSCHLAG an Dairen: Rallye Stufe 1, der Schnellstart mit
-- Freunden. Entscheidungen und Risiken: docs/rebuild/p126-vorschlag-rallye.md.
-- Regeln: docs/rebuild/nv1-rallye-faelle.md 1.1 bis 1.14. Dieselben Regeln
-- spielt InMemoryRallyServer in der App; rally_contract.dart hält beide zusammen.
--
-- Nach dem Einspielen ist alles aus: jede Funktion sagt „rally disabled“.
-- Einschalten:  update private.rally_settings set enabled=true;
-- Gäste (D42):  zusätzlich guests_allowed=true und anonyme Anmeldung im Projekt.
-- Zurück:       enabled=false; Tabellen und Funktionen stören niemanden.
-- Ganz zurück, solange kein Bonus gebucht ist: den Auslöser
-- fact_auth_profile_upgrade, die Regel rally_listen auf realtime.messages, alle
-- Funktionen rally_*, round_name_* und guard_rally_journal, die Spalte
-- wallet_entries.rally_result_id und die Tabellen rally_* löschen. Danach
-- wallet_claim_source_kind aus 20261209115139 und medal_values aus 20261218100000.
--
-- 1. Eine Runde liegt in app.rally_rounds mit Stationen, Leuten, Ständen je Team
--    und Antworten. Niemand liest die Tabellen direkt, auch nicht über Realtime.
-- 2. Jede Funktion sperrt in derselben Reihenfolge: Person, Runde (bei zweien die
--    kleinere Kennung zuerst), Belohnungskonto. Danach holt sie nach, was fällig
--    ist (rally_settle). Es braucht also keinen Takt, damit Runden enden.
-- 3. Realtime trägt nur „es gibt Fassung 17“. Fehlt es, fragt die App nach.
-- 4. Von selbst ändert sich nichts Bestehendes außer: der Beleg im Münzjournal
--    darf jetzt auch eine Runde sein, medal_values zählt Runden (die Medaille
--    bleibt Entwurf), und ein umgewandeltes anonymes Konto bekommt ein Profil.

-- Schalter ----------------------------------------------------------------------
create table private.rally_settings (
 id boolean primary key default true check(id),
 enabled boolean not null default false,
 guests_allowed boolean not null default false,
 reward_coins bigint not null default 20 check(reward_coins between 1 and 1000)
);
insert into private.rally_settings default values;

-- Tabellen ----------------------------------------------------------------------
-- Verweise auf Personen zeigen auf auth.users, weil Gäste kein Profil haben, und
-- bleiben on delete restrict wie überall (J67). Verweise auf Stadt und
-- Rätselfassung löschen mit, damit das Entfernen der Teststadt nicht an einer
-- Runde scheitert; sonst löscht niemand Städte oder Fassungen.
create table app.rally_rounds (
 id uuid primary key default gen_random_uuid(),
 city_id uuid not null references app.cities on delete cascade,
 opened_by uuid references auth.users on delete restrict,
 -- Kommt aus der App auf rund 100 m gerundet (E-471).
 start_point extensions.geography(point,4326) not null,
 limit_minutes smallint not null check(limit_minutes in (30,60,90)),
 team_count smallint not null check(team_count between 1 and 2),
 state text not null default 'open' check(state in ('open','running','finished','cancelled')),
 code text unique,
 version bigint not null default 1 check(version>0),
 created_at timestamptz not null default clock_timestamp(),
 started_at timestamptz, closed_at timestamptz,
 closed_because text check(closed_because in ('everyone_finished','time_up','ended_by_lead','everyone_left','cancelled_by_lead','expired')),
 -- Ein beendeter Code ist sofort tot.
 check((state in ('open','running'))=(code is not null)),
 check((state in ('open','running'))=(closed_at is null) and (closed_at is null)=(closed_because is null)),
 check((state='open' and started_at is null) or state='cancelled' or started_at is not null)
);
create index rally_rounds_city on app.rally_rounds(city_id);
create index rally_rounds_opened on app.rally_rounds(opened_by,created_at) where opened_by is not null;
create index rally_rounds_closed on app.rally_rounds(closed_at) where closed_at is not null;
create index rally_rounds_active on app.rally_rounds(created_at) where closed_at is null;

-- Jeder je vergebene Code, bis die Runde gelöscht ist. Sonst führte ein alter
-- Zettel in eine fremde Runde.
create table app.rally_round_codes (
 code text primary key check(code ~ '^[A-HJ-NP-Z2-9]{5}$'),
 round_id uuid not null references app.rally_rounds on delete cascade deferrable initially deferred
);
create index rally_round_codes_round on app.rally_round_codes(round_id);
alter table app.rally_rounds add constraint rally_round_code foreign key(code) references app.rally_round_codes(code);

-- Veröffentlichte Fassungen sind unveränderlich, die Kennung reicht also statt
-- einer Kopie von Frage und Lösung.
create table app.rally_round_stations (
 round_id uuid not null references app.rally_rounds on delete cascade,
 no smallint not null check(no between 1 and 12),
 puzzle_version_id uuid not null references app.puzzle_versions on delete cascade,
 point extensions.geography(point,4326) not null,
 primary key(round_id,no), unique(round_id,puzzle_version_id)
);
create index rally_round_stations_version on app.rally_round_stations(puzzle_version_id);

create table app.rally_members (
 id uuid primary key default gen_random_uuid(),
 round_id uuid not null references app.rally_rounds on delete cascade,
 user_id uuid references auth.users on delete restrict,
 name text check(char_length(name) between 1 and 20),
 team_no smallint check(team_no between 1 and 2),
 is_lead boolean not null default false,
 joined_at timestamptz not null default clock_timestamp(),
 last_seen_at timestamptz not null default clock_timestamp(),
 left_at timestamptz, removed_at timestamptz, dismissed_at timestamptz,
 joined_late boolean not null default false,
 -- Ging als Letzte und sieht das Ergebnis trotzdem.
 ended_round boolean not null default false,
 -- Warum es keinen Bonus gibt, festgehalten beim Ende.
 refusal text check(refusal in ('guest','left','alone','too_few_stations','too_many_reported','joined_late')),
 unique(round_id,user_id), unique(round_id,id),
 check((user_id is null)=(name is null)),
 check(not is_lead or left_at is null), check(removed_at is null or left_at is not null)
);
create unique index rally_members_lead on app.rally_members(round_id) where is_lead;
create index rally_members_user on app.rally_members(user_id) where user_id is not null;

-- Eine Zeile je Team und Station, sie ist der Zustand aus 1.2 der Fälle. Keine
-- Koordinate einer Person, nur ob die Ankunft gemeldet statt geortet war.
create table app.rally_team_stations (
 round_id uuid not null, team_no smallint not null check(team_no between 1 and 2), station_no smallint not null,
 position smallint not null check(position between 1 and 12),
 state text not null default 'ahead' check(state in ('ahead','open','second_try','right','wrong','skipped')),
 is_reported boolean not null default false,
 opened_by uuid, hint_by uuid, settled_by uuid,
 settled_at timestamptz, points smallint not null default 0 check(points between 0 and 100),
 primary key(round_id,team_no,station_no), unique(round_id,team_no,position),
 foreign key(round_id,station_no) references app.rally_round_stations(round_id,no) on delete cascade,
 foreign key(round_id,opened_by) references app.rally_members(round_id,id) on delete cascade,
 foreign key(round_id,hint_by) references app.rally_members(round_id,id) on delete cascade,
 foreign key(round_id,settled_by) references app.rally_members(round_id,id) on delete cascade,
 check((state in ('right','wrong','skipped'))=(settled_at is not null)),
 check(points=0 or state='right')
);
create index rally_team_stations_station on app.rally_team_stations(round_id,station_no);
create index rally_team_stations_opened on app.rally_team_stations(round_id,opened_by) where opened_by is not null;
create index rally_team_stations_hint on app.rally_team_stations(round_id,hint_by) where hint_by is not null;
create index rally_team_stations_settled on app.rally_team_stations(round_id,settled_by) where settled_by is not null;

create table app.rally_answers (
 round_id uuid not null, team_no smallint not null, station_no smallint not null,
 attempt smallint not null check(attempt between 1 and 2),
 member_id uuid not null, language_code app.language_code not null,
 answer text not null check(octet_length(answer)<=1000), is_right boolean not null,
 answered_at timestamptz not null default clock_timestamp(),
 primary key(round_id,team_no,station_no,attempt),
 foreign key(round_id,team_no,station_no) references app.rally_team_stations on delete cascade,
 foreign key(round_id,member_id) references app.rally_members(round_id,id) on delete cascade
);
create index rally_answers_member on app.rally_answers(round_id,member_id);

-- Was nach 30 Tagen übrig bleibt: ein Konto hat an einem Tag eine Runde gespielt,
-- die zählt. Ohne Fremdschlüssel auf die Runde, denn die Zeile überlebt sie.
create table app.rally_round_results (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references app.profiles on delete restrict,
 round_id uuid not null,
 city_id uuid references app.cities on delete set null,
 day date not null, finished_at timestamptz not null,
 coins bigint not null check(coins>0), paid_at timestamptz,
 unique(user_id,round_id), unique(user_id,id)
);
create index rally_round_results_city on app.rally_round_results(city_id);
-- Eine Zahlung je Konto und Tag, auch wenn zwei Handys zugleich abrufen.
create unique index rally_one_payment_a_day on app.rally_round_results(user_id,day) where paid_at is not null;

-- Meldungen über Namen. Eigene Tabelle, weil auch Gäste melden dürfen und
-- content_reports ein Profil verlangt (D51c).
create table app.rally_member_reports (
 id uuid primary key default gen_random_uuid(),
 round_id uuid references app.rally_rounds on delete set null,
 reporter_id uuid references auth.users on delete restrict,
 reported_id uuid references auth.users on delete restrict,
 -- Wie die Person da hieß. Geht mit der Runde.
 name text,
 reason text not null check(reason in ('offensive','sexual','violence','spam','personal_data','impersonation','other')),
 created_at timestamptz not null default clock_timestamp(),
 status text not null default 'open' check(status in ('open','resolved','dismissed')),
 resolved_at timestamptz, resolved_by uuid references app.profiles on delete restrict,
 resolution_note text check(btrim(resolution_note)<>'' and length(resolution_note)<=4000),
 check((status='open')=(resolved_at is null) and (resolved_at is null)=(resolution_note is null))
);
create index rally_member_reports_queue on app.rally_member_reports(created_at) where status='open';
create index rally_member_reports_reporter on app.rally_member_reports(reporter_id,created_at) where reporter_id is not null;
create index rally_member_reports_reported on app.rally_member_reports(reported_id) where reported_id is not null;
create index rally_member_reports_round on app.rally_member_reports(round_id) where round_id is not null;
create index rally_member_reports_resolver on app.rally_member_reports(resolved_by) where resolved_by is not null;

-- Quittungen. Eigene Tabelle, weil command_receipts ein Profil verlangt, und nur
-- der Ausgang, kein Stand: der wäre veraltet und enthielte Namen (D51a).
create table private.rally_receipts (
 user_id uuid not null references auth.users on delete restrict, operation_id uuid not null,
 round_id uuid not null references app.rally_rounds on delete cascade,
 payload_hash text not null, outcome text not null check(outcome in ('applied','superseded','too_late')), by_member uuid,
 created_at timestamptz not null default clock_timestamp(),
 primary key(user_id,operation_id)
);
create index rally_receipts_round on private.rally_receipts(round_id);
create table private.rally_wrong_codes (
 id bigint generated always as identity primary key,
 user_id uuid not null references auth.users on delete restrict,
 tried_at timestamptz not null default clock_timestamp()
);
create index rally_wrong_codes_user on private.rally_wrong_codes(user_id,tried_at);

alter table private.rally_settings enable row level security;
alter table app.rally_rounds enable row level security;
alter table app.rally_round_codes enable row level security;
alter table app.rally_round_stations enable row level security;
alter table app.rally_members enable row level security;
alter table app.rally_team_stations enable row level security;
alter table app.rally_answers enable row level security;
alter table app.rally_round_results enable row level security;
alter table app.rally_member_reports enable row level security;
alter table private.rally_receipts enable row level security;
alter table private.rally_wrong_codes enable row level security;
revoke all on private.rally_settings,app.rally_rounds,app.rally_round_codes,app.rally_round_stations,app.rally_members,app.rally_team_stations,
 app.rally_answers,app.rally_round_results,app.rally_member_reports,private.rally_receipts,private.rally_wrong_codes from public,anon,authenticated,service_role;
grant select on private.rally_settings to fact_runtime;
grant select,insert on app.rally_rounds,app.rally_round_codes,app.rally_round_stations,app.rally_members,app.rally_team_stations,app.rally_answers,
 app.rally_round_results,app.rally_member_reports,private.rally_receipts,private.rally_wrong_codes to fact_runtime;
grant update(state,code,team_count,version,started_at,closed_at,closed_because) on app.rally_rounds to fact_runtime;
grant update(name,team_no,is_lead,last_seen_at,left_at,removed_at,dismissed_at,joined_late,ended_round,refusal) on app.rally_members to fact_runtime;
grant update(state,is_reported,opened_by,hint_by,settled_by,settled_at,points) on app.rally_team_stations to fact_runtime;
grant update(paid_at) on app.rally_round_results to fact_runtime;
grant update(status,resolved_at,resolved_by,resolution_note) on app.rally_member_reports to fact_runtime;
grant usage on sequence private.rally_wrong_codes_id_seq to fact_runtime;
create policy runtime_rally on private.rally_settings for select to fact_runtime using(true);
create policy runtime_rally on app.rally_rounds to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_round_codes to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_round_stations to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_members to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_team_stations to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_answers to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_round_results to fact_runtime using(true) with check(true);
create policy runtime_rally on app.rally_member_reports to fact_runtime using(true) with check(true);
create policy runtime_rally on private.rally_receipts to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));
create policy runtime_rally on private.rally_wrong_codes to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));

-- Münzjournal: der Beleg darf auch eine Runde sein --------------------------------
-- Nicht über reward_causes: deren Quellen verlangen eine Quittung in
-- command_receipts, und ihre Prüflisten schreibt jeder neue Anlass ganz neu.
-- So bleibt dieser Vorschlag von jedem anderen unabhängig (D55).
alter table private.wallet_entries add column rally_result_id uuid unique;
alter table private.wallet_entries add constraint wallet_rally_result_owner foreign key(user_id,rally_result_id) references app.rally_round_results(user_id,id) on delete restrict;
alter table private.wallet_entries drop constraint wallet_claim_source_kind;
alter table private.wallet_entries add constraint wallet_claim_source_kind check(
 (kind='reward' and num_nonnulls(claim_id,cause_claim_id,rally_result_id)=1 and coin_delta>0 and reversal_of is null) or
 (kind='purchase' and num_nonnulls(claim_id,cause_claim_id,rally_result_id)=0 and coin_delta<0 and reversal_of is null) or
 (kind='refund' and num_nonnulls(claim_id,cause_claim_id,rally_result_id)=0 and coin_delta>0 and reversal_of is not null and reason is not null) or
 (kind='adjustment' and num_nonnulls(claim_id,cause_claim_id,rally_result_id)=0 and reason is not null));
create function private.guard_rally_journal() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform 1 from app.rally_round_results where id=new.rally_result_id and user_id=new.user_id and paid_at is not null and coins=new.coin_delta;
 if not found then raise exception using errcode='23514',message='journal amount must match the paid round'; end if;
 return new;
end $$;

-- Namen -------------------------------------------------------------------------
-- Dieselbe Wortliste wie bei Benutzernamen, aber je Wort und nie über eine
-- Wortgrenze: sonst fiele „Thomas Pastor“ durch. Akzente fallen weg, jedes andere
-- Zeichen trennt, Ziffern gelten auch als Buchstaben, Ketten einzelner Buchstaben
-- („f u c k“) als ein Wort (E-443). NFKD löst auch Zierschriften auf.
create function private.round_name_allowed(p_name text) returns boolean language sql stable security invoker set search_path='' as $$
 with base as (select btrim(regexp_replace(translate(replace(regexp_replace(lower(normalize(coalesce(p_name,''),NFKD)),
   '[\u0300-\u036f\u1ab0-\u1aff\u1dc0-\u1dff\u20d0-\u20ff\ufe20-\ufe2f]','','g'),'ß','ss'),'øłđħıŧ','oldhit'),'[^a-z0-9]+',' ','g')) as spoken),
 words as (select regexp_split_to_table(spoken,' ') as word from base
  union select replace(chain[1],' ','') from base,regexp_matches(spoken,'(?<![a-z0-9])([a-z0-9](?: [a-z0-9])+)(?![a-z0-9])','g') chain),
 readings as (select word from words union select translate(word,'0134578','oieastb') from words union select regexp_replace(word,'[0-9]','','g') from words)
 select not exists(select 1 from private.username_blocked_terms t join readings r
  on case when t.whole_word then r.word=t.term else position(t.term in r.word)>0 end)
$$;
-- Der Name, wie er gespeichert wird, oder null. Dieselben Regeln wie RoundName in
-- der App: 1 bis 20 Zeichen, ein Buchstabe oder eine Ziffer, nichts Unsichtbares,
-- höchstens zwei Akzente übereinander. Der Verbinder ohne Breite gilt nur
-- zwischen zwei Emoji.
create function private.round_name_clean(p_name text) returns text language plpgsql stable security invoker set search_path='' as $$
declare
 emoji constant text:='[\u00a9\u00ae\u203c\u2049\u2122\u2139\u2190-\u21ff\u2300-\u23ff\u2460-\u24ff\u25a0-\u27bf\u2900-\u297f\u2b00-\u2bff\u3030\u303d\u3297\u3299\U0001f000-\U0001faff]';
 v text;
begin
 if p_name is null or octet_length(p_name)>1000 then return null; end if;
 if regexp_replace(p_name,'(?<='||emoji||'[\ufe0f\U0001f3fb-\U0001f3ff]?)\u200d(?='||emoji||')','','g') ~
  '[\u0001-\u001f\u007f-\u009f\u00ad\u0600-\u0605\u061c\u06dd\u070f\u0890\u0891\u08e2\u115f\u1160\u180e\u200b-\u200f\u2028-\u202e\u2060-\u206f\u3164\ufeff\uffa0\ufff9-\ufffb\U000e0000-\U000e007f]|[\u0300-\u036f\u1ab0-\u1aff\u1dc0-\u1dff\u20d0-\u20ff\ufe20-\ufe2f]{3,}'
 then return null; end if;
 v:=btrim(regexp_replace(p_name,'[ \u00a0\u1680\u2000-\u200a\u202f\u205f\u3000]+',' ','g'));
 if char_length(v) not between 1 and 20 or v !~ '[[:alnum:]]' or not private.round_name_allowed(v) then return null; end if;
 return v;
end $$;
-- „Lea“, „Lea 2“, „Lea 3“. Auch Gegangene behalten ihren Namen.
create function private.rally_free_name(p_round uuid,p_self uuid,p_name text) returns text language plpgsql stable security invoker set search_path='' as $$
declare v text:=p_name; n integer:=1;
begin
 while exists(select 1 from app.rally_members where round_id=p_round and id is distinct from p_self and lower(name)=lower(v)) loop
  n:=n+1; v:=rtrim(left(p_name,19-length(n::text)))||' '||n;
 end loop;
 return v;
end $$;

-- Bausteine ---------------------------------------------------------------------
-- Wer handelt? Gäste sind anonyme Konten: angemeldet, aber ohne Profil.
create function private.rally_actor(p_account boolean) returns uuid language plpgsql stable security invoker set search_path='' as $$
declare s private.rally_settings;
begin
 select * into strict s from private.rally_settings;
 if not s.enabled then raise exception using errcode='55000',message='rally disabled'; end if;
 if private.request_actor() is null or ((p_account or not s.guests_allowed) and not private.is_registered())
  -- Ein geschlossenes Konto (P79) ist kein Gast. Die Spalte kommt erst mit P79, darum über jsonb.
  or exists(select 1 from app.profiles p where p.id=private.request_actor() and to_jsonb(p)->>'closed_at' is not null) then
  raise exception using errcode='42501',message='registered account required'; end if;
 return private.request_actor();
end $$;
-- Die erste Sperre jeder Funktion: eine Person tut eines nach dem anderen. So ist
-- sie nie in zwei Runden, und dieselbe Vorgangskennung läuft nie zweimal zugleich.
create function private.rally_lock_person(p_user uuid) returns void language sql volatile security invoker set search_path='' as $$
 select pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.rally.user:'||p_user::text,0))
$$;
create function private.rally_payload(p_payload jsonb) returns text language sql immutable security invoker set search_path='' as $$
 select encode(sha256(convert_to(p_payload::text,'UTF8')),'hex')
$$;
-- Die Quittung zu einer Kennung, sonst null.
create function private.rally_receipt(p_user uuid,p_operation uuid,p_payload jsonb) returns private.rally_receipts language plpgsql stable security invoker set search_path='' as $$
declare q private.rally_receipts;
begin
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 select * into q from private.rally_receipts where user_id=p_user and operation_id=p_operation;
 if not found then return null; end if;
 if q.payload_hash<>private.rally_payload(p_payload) then raise exception using errcode='22023',message='operation_id payload conflict'; end if;
 return q;
end $$;
create function private.rally_bump(p_round uuid) returns void language sql volatile security invoker set search_path='' as $$
 update app.rally_rounds set version=version+1 where id=p_round
$$;
-- Zeigt die App dieser Person die Runde noch? Nach dem Ende allen, die bis zum
-- Schluss dabei waren, auch der Person, die als Letzte ging.
create function private.rally_belongs(m app.rally_members) returns boolean language sql immutable security invoker set search_path='' as $$
 select m.id is not null and m.removed_at is null and m.dismissed_at is null and (m.left_at is null or m.ended_round)
$$;

-- Beendet eine Runde und hält fest, wer den Bonus bekommt. Wer danach ein Konto
-- anlegt, bekommt nachträglich nichts.
create function private.rally_close(p_round uuid,p_state text,p_because text,p_at timestamptz) returns app.rally_rounds language plpgsql security invoker set search_path='' as $$
declare r app.rally_rounds; v_present integer;
begin
 update app.rally_rounds set state=p_state,closed_because=p_because,closed_at=p_at,code=null,version=version+1 where id=p_round returning * into strict r;
 if p_state<>'finished' then return r; end if;
 select count(*) into v_present from app.rally_members where round_id=p_round and left_at is null;
 update app.rally_members m set refusal=case
   when not exists(select 1 from app.profiles p where p.id=m.user_id) then 'guest'
   when m.left_at is not null then 'left'
   when v_present<2 then 'alone'
   when t.answered<3 then 'too_few_stations'
   when t.reported*2>t.answered then 'too_many_reported'
   when m.joined_late then 'joined_late' end
 from app.rally_members me left join lateral (select count(*) as answered,count(*) filter(where s.is_reported) as reported
   from app.rally_team_stations s where s.round_id=me.round_id and s.team_no=me.team_no and s.state in ('right','wrong')) t on true
 where m.round_id=p_round and me.id=m.id;
 insert into app.rally_round_results(user_id,round_id,city_id,day,finished_at,coins)
 select m.user_id,r.id,r.city_id,(p_at at time zone c.timezone)::date,p_at,s.reward_coins
 from app.rally_members m join app.cities c on c.id=r.city_id cross join private.rally_settings s
 where m.round_id=p_round and m.refusal is null and m.user_id is not null;
 return r;
end $$;
-- Sperrt die Runde und holt nach, was fällig ist. Das Ende trägt die fällige Zeit
-- und nicht die des Lesens. null: es gibt sie nicht (mehr).
create function private.rally_settle(p_round uuid) returns app.rally_rounds language plpgsql security invoker set search_path='' as $$
declare r app.rally_rounds; due timestamptz;
begin
 select * into r from app.rally_rounds where id=p_round for update;
 if not found then return null; end if;
 if r.state='open' then
  due:=r.created_at+interval '3 hours';
  if clock_timestamp()>=due then r:=private.rally_close(p_round,'cancelled','expired',due); end if;
 elsif r.state='running' then
  -- 60 Sekunden Nachlauf für Antworten aus dem Funkloch.
  due:=r.started_at+make_interval(mins=>r.limit_minutes)+interval '60 seconds';
  if clock_timestamp()>due then r:=private.rally_close(p_round,'finished','time_up',due); end if;
 end if;
 if r.closed_at<=clock_timestamp()-interval '30 days' then return null; end if;
 return r;
end $$;
-- Schluss, sobald jedes Team mit Leuten fertig ist.
create function private.rally_end_if_done(p_round uuid) returns boolean language plpgsql security invoker set search_path='' as $$
begin
 if not exists(select 1 from app.rally_rounds where id=p_round and state='running') or exists(
  select 1 from app.rally_members m join app.rally_team_stations s on s.round_id=m.round_id and s.team_no=m.team_no
  where m.round_id=p_round and m.left_at is null and s.settled_at is null) then return false; end if;
 perform private.rally_close(p_round,'finished','everyone_finished',clock_timestamp());
 return true;
end $$;
-- Die Leitung geht an das am längsten anwesende Konto. Gibt es keines, darf jede
-- Person starten. Die letzte Person beendet die Runde.
create function private.rally_leave(r app.rally_rounds,m app.rally_members) returns void language plpgsql security invoker set search_path='' as $$
begin
 update app.rally_members set left_at=clock_timestamp(),is_lead=false where id=m.id;
 if m.is_lead then
  update app.rally_members set is_lead=true where id=(select x.id from app.rally_members x join app.profiles p on p.id=x.user_id
   where x.round_id=r.id and x.left_at is null order by x.joined_at,x.id limit 1);
 end if;
 if not exists(select 1 from app.rally_members where round_id=r.id and left_at is null) then
  update app.rally_members set ended_round=true where id=m.id;
  perform private.rally_close(r.id,case when r.state='open' then 'cancelled' else 'finished' end,'everyone_left',clock_timestamp());
 elsif not private.rally_end_if_done(r.id) then
  perform private.rally_bump(r.id);
 end if;
end $$;
-- Die Runde, in der eine Person gerade ist. Es gibt höchstens eine.
create function private.rally_active_round(p_user uuid) returns uuid language sql stable security invoker set search_path='' as $$
 select r.id from app.rally_members m join app.rally_rounds r on r.id=m.round_id
 where m.user_id=p_user and m.left_at is null and r.closed_at is null limit 1
$$;
-- Wer nach dem Start kommt, geht ins kleinste Team, das noch etwas zu tun hat.
create function private.rally_smallest_team(p_round uuid) returns smallint language sql stable security invoker set search_path='' as $$
 select s.team_no from app.rally_team_stations s where s.round_id=p_round group by s.team_no
 order by bool_and(s.settled_at is not null),(select count(*) from app.rally_members m where m.round_id=p_round and m.team_no=s.team_no and m.left_at is null),s.team_no limit 1
$$;
create function private.rally_assign(p_round uuid,p_member uuid,p_team smallint) returns void language sql volatile security invoker set search_path='' as $$
 update app.rally_members set team_no=p_team,joined_late=(select count(*) filter(where settled_at is not null)*2>=count(*)
  from app.rally_team_stations where round_id=p_round and team_no=p_team) where id=p_member
$$;
-- Ein neuer Code aus 32 hoch 5, aus denselben starken Zufallsbytes wie eine UUID.
create function private.rally_new_code(p_round uuid) returns text language plpgsql volatile security invoker set search_path='' as $$
declare bytes bytea; v text;
begin
 loop
  bytes:=uuid_send(gen_random_uuid());
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789',(get_byte(bytes,i)&31)+1,1),'' order by i) into v from generate_series(0,4) i;
  continue when not private.round_name_allowed(v);
  insert into app.rally_round_codes(code,round_id) values(v,p_round) on conflict do nothing;
  if found then return v; end if;
 end loop;
end $$;

-- Rangliste (1.5). Der Tempo-Bonus (50, 30) verlangt zwei Teams, alles erledigt,
-- höchstens eine Station ausgelassen, nicht mehr als die Hälfte nur gemeldet und
-- nicht schneller als 8 km/h auf der Luftlinie mal 1,3. speed_refused sagt, woran
-- es lag (E-476). Gleiche Punkte: wer zuletzt früher punktete.
create function private.rally_ranking(p_round uuid) returns table(team_no smallint,answers integer,speed integer,speed_refused text,place integer)
language sql stable security invoker set search_path='' as $$
 with way as (
  select s.*,case when s.state in ('right','wrong') then extensions.st_distance(t.point,
    coalesce(lag(t.point) over(partition by s.team_no,s.state in ('right','wrong') order by s.position),r.start_point),false) else 0 end as meters,
   date_trunc('milliseconds',s.settled_at) as done_at,r.started_at,r.team_count
  from app.rally_team_stations s join app.rally_round_stations t on t.round_id=s.round_id and t.no=s.station_no
  join app.rally_rounds r on r.id=s.round_id where s.round_id=p_round
 ), team as (
  select w.team_no,min(w.team_count) as teams,sum(w.points)::integer as answers,max(w.done_at) as finished_at,
   max(w.done_at) filter(where w.points>0) as scored_at,
   case when bool_or(w.settled_at is null) then 'not_finished'
    when count(*) filter(where w.state='skipped')>1 then 'skipped'
    when count(*) filter(where w.is_reported and w.state in ('right','wrong'))*2>count(*) filter(where w.state in ('right','wrong')) then 'too_many_reported'
    when sum(w.meters)*1.3/1000>8*extract(epoch from max(w.settled_at)-min(w.started_at))::float8/3600 then 'too_fast' end as refused
  from way w group by w.team_no
 ), quick as (
  select t.*,case when t.teams>1 and t.refused is null then (array[50,30])[rank() over(partition by t.refused order by t.finished_at)] else 0 end as speed from team t
 )
 select q.team_no,q.answers,q.speed,case when q.teams>1 then q.refused end,
  case when q.teams>1 then (rank() over(order by q.answers+q.speed desc,q.scored_at nulls last))::integer end
 from quick q
$$;

-- Der Stand für genau eine Person: ihr Team mit Fragen und Antworten, vom anderen
-- nur, wie weit es ist. Die Lösung steht in keinem Feld; die Erklärung kommt nach
-- einer richtigen Antwort, der Hinweis erst, wenn ihn jemand genommen hat.
create function private.rally_snapshot(p_round uuid,p_member uuid,p_language text) returns jsonb language plpgsql volatile security invoker set search_path='' as $$
declare r app.rally_rounds; me app.rally_members; result app.rally_round_results;
 lang text:=case when p_language=any(private.app_languages()) then p_language else 'de' end;
begin
 select * into strict r from app.rally_rounds where id=p_round;
 select * into strict me from app.rally_members where id=p_member and round_id=p_round;
 select * into result from app.rally_round_results where round_id=p_round and user_id=me.user_id;
 return jsonb_build_object('id',r.id,'version',r.version,'server_now',clock_timestamp(),'state',r.state,'code',r.code,'city_id',r.city_id,
  'start',jsonb_build_object('lat',extensions.st_y(r.start_point::extensions.geometry),'lng',extensions.st_x(r.start_point::extensions.geometry)),
  'limit_minutes',r.limit_minutes,'team_count',r.team_count,
  'station_count',(select count(*) from app.rally_round_stations where round_id=r.id),
  'created_at',r.created_at,'started_at',r.started_at,'ends_at',r.started_at+make_interval(mins=>r.limit_minutes),
  'closed_at',r.closed_at,'closed_because',r.closed_because,
  'members',(select jsonb_agg(jsonb_build_object('id',m.id,'name',case when m.removed_at is null then m.name end,'team',m.team_no,
    'is_lead',m.is_lead,'is_me',m.id=me.id,'is_present',m.left_at is null,'last_seen_at',m.last_seen_at) order by m.joined_at,m.id)
   from app.rally_members m where m.round_id=r.id),
  'teams',coalesce((select jsonb_agg(jsonb_build_object('no',t.team_no,'done',t.done,'total',t.total,'points',t.points) order by t.team_no)
   from (select s.team_no,count(s.settled_at) as done,count(*) as total,sum(s.points) as points
    from app.rally_team_stations s where s.round_id=r.id group by s.team_no) t),'[]'::jsonb),
  'stations',coalesce((select jsonb_agg(jsonb_build_object('no',s.station_no,'fact_id',f.id,
     'place',coalesce(nullif(btrim(split_part(ft.place,',',1)),''),ft.title),
     'lat',extensions.st_y(t.point::extensions.geometry),'lng',extensions.st_x(t.point::extensions.geometry),
     'state',s.state,'points',s.points,
     'question',jsonb_build_object('text',pt.question,'type',v.presentation_type,
      'choices',coalesce((select jsonb_agg(jsonb_build_object('id',c.choice_id,'label',c.label) order by c.position,c.choice_id)
       from app.puzzle_choices c where c.puzzle_version_id=v.id and c.language_code=lang),'[]'::jsonb),
      'has_hint',h.text is not null,'hint',case when s.hint_by is not null then h.text end),
     'answers',coalesce((select jsonb_agg(jsonb_build_object('attempt',a.attempt,'value',a.answer,'by',a.member_id,'is_right',a.is_right) order by a.attempt)
      from app.rally_answers a where a.round_id=s.round_id and a.team_no=s.team_no and a.station_no=s.station_no),'[]'::jsonb),
     'explanation',case when s.state='right' then (select x.explanation from private.puzzle_solutions x where x.puzzle_version_id=v.id and x.language_code=lang) end)
     order by s.position)
   from app.rally_team_stations s join app.rally_round_stations t on t.round_id=s.round_id and t.no=s.station_no
   join app.puzzle_versions v on v.id=t.puzzle_version_id join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id
   join app.fact_texts ft on ft.fact_id=f.id and ft.language_code=lang join app.puzzle_texts pt on pt.puzzle_version_id=v.id and pt.language_code=lang
   left join lateral (select x.text from private.puzzle_hints x where x.puzzle_version_id=v.id order by x.language_code<>lang,x.hint_index limit 1) h on true
   where s.round_id=r.id and s.team_no=me.team_no),'[]'::jsonb),
  'ranking',case when r.state='finished' then (select jsonb_agg(jsonb_build_object('team',k.team_no,'answers',k.answers,'speed',k.speed,'estimates',0,
    'adjustment',0,'speed_refused',k.speed_refused,'rank',k.place) order by k.place,k.team_no) from private.rally_ranking(r.id) k) else '[]'::jsonb end,
  'reward',case when r.state<>'finished' then null
   when result.paid_at is not null then jsonb_build_object('state','paid','coins',result.coins)
   when result.id is null then jsonb_build_object('state','refused','reason',coalesce(me.refusal,'left'))
   when exists(select 1 from app.rally_round_results d where d.user_id=me.user_id and d.day=result.day and d.paid_at is not null) then jsonb_build_object('state','refused','reason','already_today')
   else jsonb_build_object('state','waiting','coins',result.coins) end);
end $$;

-- Der Platz einer Person in einer Runde. Fremde und Gegangene bekommen dieselbe
-- Antwort, als gäbe es die Runde nicht.
create function private.rally_member(r app.rally_rounds,p_user uuid) returns app.rally_members language plpgsql stable security invoker set search_path='' as $$
declare m app.rally_members;
begin
 if r.id is not null then select * into m from app.rally_members where round_id=r.id and user_id=p_user; end if;
 if m.id is null then raise exception using errcode='P0002',message='round not found'; end if;
 if m.removed_at is not null then raise exception using errcode='42501',message='removed from round'; end if;
 return m;
end $$;
-- Anlegen oder beitreten, noch einmal gesendet: der Platz von damals mit dem Stand
-- von heute.
create function private.rally_replay(p_round uuid,p_user uuid,p_language text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare m app.rally_members:=private.rally_member(private.rally_settle(p_round),p_user);
begin
 if m.left_at is not null and not private.rally_belongs(m) then raise exception using errcode='P0002',message='round not found'; end if;
 return private.rally_snapshot(p_round,m.id,p_language);
end $$;

-- Die Runde hinter einem Code, null heißt nicht gefunden. Dann ist der Versuch
-- schon gezählt, und der Aufrufer darf keinen Fehler werfen: der nähme die
-- Zählung zurück (E-460). Eine Sperre zwischen Gastgeber und Person sieht aus wie
-- ein falscher Code und zählt wie einer.
create function private.rally_find(p_user uuid,p_code text) returns app.rally_rounds language plpgsql security invoker set search_path='' as $$
declare r app.rally_rounds; m app.rally_members; tried timestamptz;
begin
 select tried_at into tried from private.rally_wrong_codes where user_id=p_user and tried_at>clock_timestamp()-interval '10 minutes' order by tried_at desc offset 9 limit 1;
 if found then raise exception using errcode='54000',message='too many attempts',
  detail=to_char((tried+interval '10 minutes') at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'); end if;
 r:=private.rally_settle((select id from app.rally_rounds where code=p_code));
 if r.id is not null and r.code is not distinct from p_code then
  select * into m from app.rally_members where round_id=r.id and user_id=p_user;
  if m.removed_at is not null then raise exception using errcode='42501',message='removed from round'; end if;
  if (m.id is not null and m.left_at is null) or not exists(select 1 from app.rally_members l join app.user_blocks b on b.scope='player'
    and ((b.blocker_id=l.user_id and b.blocked_id=p_user) or (b.blocker_id=p_user and b.blocked_id=l.user_id)) where l.round_id=r.id and l.is_lead) then
   if m.id is null and clock_timestamp()>r.started_at+make_interval(mins=>r.limit_minutes)/2 then raise exception using errcode='55000',message='round half over'; end if;
   return r;
  end if;
 end if;
 insert into private.rally_wrong_codes(user_id) values(p_user);
 return null;
end $$;

-- Finden, anlegen, beitreten ------------------------------------------------------
create function private.rally_preview(p_code text) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(false); r app.rally_rounds;
begin
 perform private.rally_lock_person(actor);
 r:=private.rally_find(actor,p_code);
 if r.id is null then return jsonb_build_object('found',false); end if;
 return jsonb_build_object('found',true,'preview',jsonb_build_object('city_id',r.city_id,
  'start',jsonb_build_object('lat',extensions.st_y(r.start_point::extensions.geometry),'lng',extensions.st_x(r.start_point::extensions.geometry)),
  'limit_minutes',r.limit_minutes,'team_count',r.team_count,'station_count',(select count(*) from app.rally_round_stations where round_id=r.id),
  'member_count',(select count(*) from app.rally_members where round_id=r.id and left_at is null),'is_running',r.state='running'));
end $$;

-- p_stations sind Fassungen als Text: eine, die es nicht gibt, ist abgelehnt und
-- kein Formfehler.
create function private.rally_open_quick(p_city uuid,p_stations text[],p_lat double precision,p_lng double precision,p_minutes integer,p_teams integer,p_name text,p_language text,p_operation uuid)
 returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(true); args jsonb; q private.rally_receipts; r app.rally_rounds; refused jsonb; opened timestamptz; v_name text; v_id uuid:=gen_random_uuid(); v_member uuid;
begin
 args:=jsonb_build_object('open',p_stations,'city',p_city,'lat',p_lat,'lng',p_lng,'minutes',p_minutes,'teams',p_teams,'name',p_name);
 perform private.rally_lock_person(actor);
 q:=private.rally_receipt(actor,p_operation,args); if q.round_id is not null then return private.rally_replay(q.round_id,actor,p_language); end if;
 r:=private.rally_settle(private.rally_active_round(actor));
 if r.id is not null and r.closed_at is null then raise exception using errcode='55000',message='already in a round',detail=r.id::text; end if;
 select created_at into opened from app.rally_rounds where opened_by=actor and created_at>clock_timestamp()-interval '24 hours' order by created_at desc offset 19 limit 1;
 if found then raise exception using errcode='54000',message='open round limit',
  detail=to_char((opened+interval '24 hours') at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'); end if;
 if p_teams is null or p_teams not between 1 and 2 then raise exception using errcode='22023',message='team count 1..2 required'; end if;
 if p_minutes is null or p_minutes not in (30,60,90) then raise exception using errcode='22023',message='duration 30, 60 or 90 minutes required'; end if;
 if p_lat is null or p_lng is null or not (p_lat between -90 and 90 and p_lng between -180 and 180) then raise exception using errcode='22023',message='start point required'; end if;
 if coalesce(cardinality(p_stations),0) not between 3 and 12 then raise exception using errcode='22023',message='3 to 12 stations required'; end if;
 -- Dieselben Bedingungen wie round_route_planner.dart, dazu keine doppelt.
 select jsonb_agg(w.id order by w.no) into refused from unnest(p_stations) with ordinality w(id,no)
 where exists(select 1 from unnest(p_stations) with ordinality e(id,no) where e.id=w.id and e.no<w.no) or not exists(
  select 1 from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id and p.current_version_id=v.id and p.archived_at is null
  join app.facts f on f.id=p.fact_id and f.status='published' and f.location is not null and f.city_id=p_city join app.cities c on c.id=f.city_id and c.status='live'
  where v.id::text=w.id and v.state='published' and v.evaluation_type in ('text','number','choice','count')
   and v.presentation_type not in ('estimate','foto-beweis','foto','photo','image') and v.findability is distinct from 'nicht-findbar'
   and not exists(select 1 from unnest(private.app_languages()) l
    where not exists(select 1 from app.puzzle_texts t where t.puzzle_version_id=v.id and t.language_code=l)));
 if refused is not null then raise exception using errcode='22023',message='station not eligible',detail=refused::text; end if;
 v_name:=private.round_name_clean(p_name);
 if v_name is null then raise exception using errcode='22023',message='name not allowed'; end if;

 insert into app.rally_rounds(id,city_id,opened_by,start_point,limit_minutes,team_count,code)
 values(v_id,p_city,actor,extensions.st_setsrid(extensions.st_makepoint(p_lng,p_lat),4326)::extensions.geography,p_minutes,p_teams,private.rally_new_code(v_id));
 insert into app.rally_round_stations(round_id,no,puzzle_version_id,point)
 select v_id,w.no,v.id,f.location from unnest(p_stations) with ordinality w(id,no) join app.puzzle_versions v on v.id=w.id::uuid
 join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id;
 insert into app.rally_members(round_id,user_id,name,is_lead) values(v_id,actor,v_name,true) returning id into v_member;
 insert into private.rally_receipts(user_id,operation_id,round_id,payload_hash,outcome) values(actor,p_operation,v_id,private.rally_payload(args),'applied');
 return private.rally_snapshot(v_id,v_member,p_language);
end $$;

create function private.rally_join(p_code text,p_name text,p_leave_other boolean,p_language text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(false); args jsonb; q private.rally_receipts; r app.rally_rounds; other app.rally_rounds; m app.rally_members; v_name text; v_present integer; v_ever integer;
begin
 args:=jsonb_build_object('join',p_code,'name',p_name,'leave_other',p_leave_other);
 if p_leave_other is null then raise exception using errcode='22023',message='leave_other required'; end if;
 perform private.rally_lock_person(actor);
 q:=private.rally_receipt(actor,p_operation,args); if q.round_id is not null then return jsonb_build_object('found',true,'round',private.rally_replay(q.round_id,actor,p_language)); end if;
 -- Beide Runden in fester Reihenfolge, sonst blockieren sich zwei Leute, die
 -- gegenläufig wechseln (E-472). Danach sperrt nur noch, was schon gesperrt ist.
 perform 1 from app.rally_rounds where id=private.rally_active_round(actor) or code=p_code order by id for update;
 r:=private.rally_find(actor,p_code);
 if r.id is null then return jsonb_build_object('found',false); end if;
 select * into m from app.rally_members where round_id=r.id and user_id=actor;
 if m.id is null or m.left_at is not null then
  other:=private.rally_settle(private.rally_active_round(actor));
  if other.closed_at is not null then other:=null; end if;
  if other.id is not null and not p_leave_other then raise exception using errcode='55000',message='already in a round',detail=other.id::text; end if;
  select count(*) filter(where left_at is null),count(*) into v_present,v_ever from app.rally_members where round_id=r.id;
  if v_present>=8 or (m.id is null and v_ever>=24) then raise exception using errcode='54000',message='round full'; end if;
  v_name:=private.round_name_clean(p_name);
  if v_name is null then raise exception using errcode='22023',message='name not allowed'; end if;
  v_name:=private.rally_free_name(r.id,m.id,v_name);
  -- Erst jetzt steht fest, dass die Person hier hineinkommt.
  if other.id is not null then perform private.rally_leave(other,private.rally_member(other,actor)); end if;
  if m.id is null then
   insert into app.rally_members(round_id,user_id,name) values(r.id,actor,v_name) returning * into m;
  else
   update app.rally_members set name=v_name,left_at=null,last_seen_at=clock_timestamp() where id=m.id returning * into m;
  end if;
  if r.state='running' and m.team_no is null then perform private.rally_assign(r.id,m.id,private.rally_smallest_team(r.id)); end if;
  perform private.rally_bump(r.id);
 end if;
 insert into private.rally_receipts(user_id,operation_id,round_id,payload_hash,outcome) values(actor,p_operation,r.id,private.rally_payload(args),'applied');
 return jsonb_build_object('found',true,'round',private.rally_snapshot(r.id,m.id,p_language));
end $$;

-- Lesen ---------------------------------------------------------------------------
-- Beide schreiben auch: das Lebenszeichen und fällige Übergänge (D51b).
create function private.rally_get_round(p_round uuid,p_language text) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(false); r app.rally_rounds; m app.rally_members;
begin
 perform private.rally_lock_person(actor);
 r:=private.rally_settle(p_round); m:=private.rally_member(r,actor);
 if not private.rally_belongs(m) then return null; end if;
 update app.rally_members set last_seen_at=clock_timestamp() where id=m.id;
 return private.rally_snapshot(r.id,m.id,p_language);
end $$;
create function private.rally_current(p_language text) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(false); r app.rally_rounds; v_id uuid;
begin
 perform private.rally_lock_person(actor);
 r:=private.rally_settle(private.rally_active_round(actor));
 if r.id is null or r.closed_at is not null then
  select c.id into v_id from app.rally_members m join app.rally_rounds c on c.id=m.round_id
  where m.user_id=actor and c.closed_at>clock_timestamp()-interval '30 days' and private.rally_belongs(m) order by c.closed_at desc,c.id limit 1;
  if v_id is null then return null; end if;
  r.id:=v_id;
 end if;
 return private.rally_get_round(r.id,p_language);
end $$;

-- Handeln -------------------------------------------------------------------------
-- An der Station. Ausgang: applied; superseded mit der Person, die schneller war;
-- too_late nach dem Ende.
create function private.rally_at_station(r app.rally_rounds,m app.rally_members,p_action text,p_args jsonb,out p_outcome text,out p_by uuid) language plpgsql security invoker set search_path='' as $$
declare s app.rally_team_stations; cur app.rally_team_stations; ver app.puzzle_versions; last app.rally_answers; v_answer text:=p_args->>'answer'; v_language text:=p_args->>'language'; v_attempt integer; is_right boolean;
begin
 if r.state='open' then raise exception using errcode='55000',message='round not started'; end if;
 if r.closed_at is not null then p_outcome:='too_late'; return; end if;
 select * into s from app.rally_team_stations where round_id=r.id and team_no=m.team_no and station_no=(p_args->>'station')::integer;
 if not found then raise exception using errcode='55000',message='not the current station'; end if;
 if s.settled_at is not null then p_outcome:='superseded'; p_by:=s.settled_by; return; end if;
 select * into strict cur from app.rally_team_stations where round_id=r.id and team_no=m.team_no and settled_at is null order by position limit 1;
 if cur.station_no<>s.station_no then
  -- Ein Team, das an der nächsten Station steht, hat die offene hinter sich.
  if p_action not in ('arrive','skip') or s.position<>cur.position+1 or cur.state='ahead' then raise exception using errcode='55000',message='not the current station'; end if;
  update app.rally_team_stations set state=case when state='second_try' then 'wrong' else 'skipped' end,settled_by=m.id,settled_at=clock_timestamp()
  where round_id=r.id and team_no=m.team_no and station_no=cur.station_no;
 end if;
 p_outcome:='applied';
 if p_action='arrive' then
  if p_args->>'kind' is null or p_args->>'kind' not in ('located','reported') then raise exception using errcode='22023',message='arrival located or reported required'; end if;
  if s.state<>'ahead' then p_outcome:='superseded'; p_by:=s.opened_by; return; end if;
  s.state:='open'; s.opened_by:=m.id; s.is_reported:=p_args->>'kind'='reported';
 elsif p_action='skip' then
  s.state:=case when s.state='second_try' then 'wrong' else 'skipped' end; s.settled_by:=m.id; s.settled_at:=clock_timestamp();
 else
  if s.state='ahead' then raise exception using errcode='55000',message='not the current station'; end if;
  select v.* into strict ver from app.rally_round_stations t join app.puzzle_versions v on v.id=t.puzzle_version_id where t.round_id=r.id and t.no=s.station_no;
  if p_action='hint' then
   if not exists(select 1 from private.puzzle_hints where puzzle_version_id=ver.id) then raise exception using errcode='P0002',message='no hint'; end if;
   if s.hint_by is not null then p_outcome:='superseded'; p_by:=s.hint_by; return; end if;
   s.hint_by:=m.id;
  else
   v_attempt:=(p_args->>'attempt')::integer;
   select * into last from app.rally_answers where round_id=r.id and team_no=m.team_no and station_no=s.station_no order by attempt desc limit 1;
   if v_attempt=1 and last.attempt=1 then p_outcome:='superseded'; p_by:=last.member_id; return; end if;
   if v_attempt is distinct from coalesce(last.attempt,0)+1 then raise exception using errcode='22023',message='attempt not due'; end if;
   if octet_length(v_answer)<=1000 and v_language=any(private.app_languages()) then is_right:=private.puzzle_is_correct(ver,v_language,v_answer); end if;
   if is_right is null then raise exception using errcode='22023',message='answer does not fit'; end if;
   insert into app.rally_answers(round_id,team_no,station_no,attempt,member_id,language_code,answer,is_right) values(r.id,m.team_no,s.station_no,v_attempt,m.id,v_language,v_answer,is_right);
   if not is_right and v_attempt=1 and ver.evaluation_type<>'choice' and ver.presentation_type<>'kompass' then
    s.state:='second_try';
   else
    s.state:=case when is_right then 'right' else 'wrong' end; s.settled_by:=m.id; s.settled_at:=clock_timestamp();
    if is_right then s.points:=(100*case when s.hint_by is null then 100 else 75 end*case when v_attempt=1 then 100 else 50 end+5000)/10000; end if;
   end if;
  end if;
 end if;
 update app.rally_team_stations set state=s.state,is_reported=s.is_reported,opened_by=s.opened_by,hint_by=s.hint_by,settled_by=s.settled_by,settled_at=s.settled_at,points=s.points
 where round_id=r.id and team_no=m.team_no and station_no=s.station_no;
 if not private.rally_end_if_done(r.id) then perform private.rally_bump(r.id); end if;
end $$;
-- Lost aus und startet. Jedes Team beginnt woanders auf derselben Strecke.
create function private.rally_start(r app.rally_rounds) returns void language plpgsql security invoker set search_path='' as $$
declare v_stations integer; v_people integer;
begin
 select count(*) into v_people from app.rally_members where round_id=r.id and left_at is null;
 if v_people<r.team_count then raise exception using errcode='55000',message='team empty',detail=(r.team_count-v_people)::text; end if;
 select count(*) into v_stations from app.rally_round_stations where round_id=r.id;
 insert into app.rally_team_stations(round_id,team_no,station_no,position)
 select r.id,t,(round((t-1)*v_stations/r.team_count::numeric)::integer+i)%v_stations+1,i+1 from generate_series(1,r.team_count) t,generate_series(0,v_stations-1) i;
 update app.rally_members m set team_no=x.team from (select id,((row_number() over(order by random())-1)%r.team_count+1)::smallint as team
  from app.rally_members where round_id=r.id and left_at is null) x where m.id=x.id;
 update app.rally_rounds set state='running',started_at=clock_timestamp(),version=version+1 where id=r.id;
end $$;
-- Der Abruf der Coins: ein Mal je Runde, ein Mal je Tag der Stadt.
create function private.rally_claim(r app.rally_rounds,m app.rally_members) returns boolean language plpgsql security invoker set search_path='' as $$
declare result app.rally_round_results;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||m.user_id::text,0));
 update app.rally_round_results d set paid_at=clock_timestamp() where d.round_id=r.id and d.user_id=m.user_id and d.paid_at is null
  and not exists(select 1 from app.rally_round_results x where x.user_id=d.user_id and x.day=d.day and x.paid_at is not null) returning * into result;
 if not found then return false; end if;
 insert into private.wallet_entries(user_id,kind,source_key,rally_result_id,coin_delta) values(m.user_id,'reward','rally:'||result.id::text,result.id,result.coins);
 insert into app.wallet_balances(user_id,coin_balance) values(m.user_id,result.coins)
 on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 perform private.sync_medals(m.user_id,false);
 return true;
end $$;

-- Die Reihenfolge der Prüfungen ist Teil des Vertrags: Quittung, dabei?, fällige
-- Übergänge, Zustand, Rolle, Inhalt. Eine Funktion für alle Aktionen, damit sie
-- nur an einer Stelle steht.
create function private.rally_act(p_round uuid,p_action text,p_args jsonb,p_language text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.rally_actor(false); args jsonb; q private.rally_receipts; r app.rally_rounds; m app.rally_members; target app.rally_members; lead app.rally_members;
 v_outcome text:='applied'; v_by uuid; v_no integer; tried timestamptz;
begin
 args:=jsonb_build_object('act',p_action,'round',p_round,'args',p_args);
 perform private.rally_lock_person(actor);
 q:=private.rally_receipt(actor,p_operation,args);
 r:=private.rally_settle(p_round); m:=private.rally_member(r,actor);
 if q.round_id is null then
  if m.left_at is not null and m.dismissed_at is null and not private.rally_belongs(m) then raise exception using errcode='P0002',message='round not found'; end if;
  update app.rally_members set last_seen_at=clock_timestamp() where id=m.id;
  -- Zustand und Rolle, soweit mehrere Aktionen sie teilen.
  if p_action in ('set_teams','remove','move','renew_code') and r.closed_at is not null then raise exception using errcode='55000',message='round is over'; end if;
  if p_action in ('dismiss','claim') and r.closed_at is null then
   raise exception using errcode='55000',message=case when r.state='open' then 'round not started' else 'round already running' end; end if;
  if (p_action='set_teams' or (p_action='cancel' and r.closed_at is null)) and r.state<>'open' then raise exception using errcode='55000',message='round already running'; end if;
  if p_action in ('move','end') and r.state='open' then raise exception using errcode='55000',message='round not started'; end if;
  if p_action in ('start','set_teams') and r.state='open' then
   select * into lead from app.rally_members where round_id=r.id and is_lead;
   if lead.id<>m.id and lead.last_seen_at>clock_timestamp()-interval '3 minutes' then raise exception using errcode='42501',message='lead required'; end if;
  elsif p_action in ('remove','move','renew_code','cancel','end') and r.closed_at is null and not m.is_lead then
   raise exception using errcode='42501',message='lead required';
  end if;
  if p_action in ('remove','report') then
   select * into target from app.rally_members where round_id=r.id and id=(p_args->>'member')::uuid and id<>m.id;
   if not found then raise exception using errcode='22023',message='other member required'; end if;
  end if;

  case p_action
  when 'arrive','hint','answer','skip' then
   select a.p_outcome,a.p_by into v_outcome,v_by from private.rally_at_station(r,m,p_action,p_args) a;
  when 'start' then
   if r.closed_at is not null then raise exception using errcode='55000',message='round is over'; end if;
   if r.state='running' then v_outcome:='superseded'; else perform private.rally_start(r); end if;
  when 'set_teams' then
   v_no:=(p_args->>'count')::integer;
   if v_no is null or v_no not between 1 and 2 then raise exception using errcode='22023',message='team count 1..2 required'; end if;
   if r.team_count=v_no then v_outcome:='superseded'; else update app.rally_rounds set team_count=v_no,version=version+1 where id=r.id; end if;
  when 'renew_code' then
   update app.rally_rounds set code=private.rally_new_code(r.id),version=version+1 where id=r.id;
  when 'remove' then
   if target.removed_at is not null then v_outcome:='superseded'; else
    update app.rally_members set removed_at=clock_timestamp(),left_at=coalesce(left_at,clock_timestamp()) where id=target.id;
    if not private.rally_end_if_done(r.id) then perform private.rally_bump(r.id); end if;
   end if;
  when 'move' then
   select * into target from app.rally_members where round_id=r.id and id=(p_args->>'member')::uuid and left_at is null;
   v_no:=(p_args->>'team')::integer;
   if target.id is null or v_no is null or v_no not between 1 and r.team_count then raise exception using errcode='22023',message='present member and team required'; end if;
   if target.team_no=v_no then v_outcome:='superseded'; else
    if exists(select 1 from app.rally_answers where round_id=r.id and member_id=target.id)
     or not exists(select 1 from app.rally_members where round_id=r.id and team_no=target.team_no and left_at is null and id<>target.id) then
     raise exception using errcode='55000',message='move not possible'; end if;
    perform private.rally_assign(r.id,target.id,v_no::smallint); perform private.rally_bump(r.id);
   end if;
  when 'cancel' then
   if r.closed_at is not null then v_outcome:='superseded'; else perform private.rally_close(r.id,'cancelled','cancelled_by_lead',clock_timestamp()); end if;
  when 'end' then
   if r.closed_at is not null then v_outcome:='superseded'; else perform private.rally_close(r.id,'finished','ended_by_lead',clock_timestamp()); end if;
  when 'leave' then
   if r.closed_at is not null or m.left_at is not null then v_outcome:='superseded'; else perform private.rally_leave(r,m); end if;
  when 'dismiss' then
   if m.dismissed_at is not null then v_outcome:='superseded'; else
    update app.rally_members set dismissed_at=clock_timestamp() where id=m.id; perform private.rally_bump(r.id);
   end if;
  when 'claim' then
   if private.rally_claim(r,m) then perform private.rally_bump(r.id); else v_outcome:='superseded'; end if;
  when 'report' then
   if not private.report_reason_valid(p_args->>'reason') then raise exception using errcode='22023',message='report reason not in list'; end if;
   select created_at into tried from app.rally_member_reports where reporter_id=actor and created_at>clock_timestamp()-interval '24 hours' order by created_at desc offset 4 limit 1;
   if found then raise exception using errcode='54000',message='report limit',detail=to_char((tried+interval '24 hours') at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'); end if;
   insert into app.rally_member_reports(round_id,reporter_id,reported_id,name,reason) values(r.id,actor,target.user_id,target.name,p_args->>'reason');
  else raise exception using errcode='0A000',message='unknown action';
  end case;
  insert into private.rally_receipts(user_id,operation_id,round_id,payload_hash,outcome,by_member) values(actor,p_operation,r.id,private.rally_payload(args),v_outcome,v_by);
  select * into m from app.rally_members where id=m.id;
 else
  v_outcome:=q.outcome; v_by:=q.by_member;
 end if;
 return jsonb_build_object('outcome',v_outcome,'by',v_by,'round',case when private.rally_belongs(m) then private.rally_snapshot(r.id,m.id,p_language) end);
end $$;

-- Moderation ------------------------------------------------------------------------
create function private.rally_list_reports(p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 if p_limit is null or p_limit not between 1 and 200 then raise exception using errcode='22023',message='limit 1..200 required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('report_id',r.id,'name',r.name,'reason',r.reason,'created_at',r.created_at,
   'player_handle',p.public_handle,'player_username',p.username) order by r.created_at,r.id)
  from (select * from app.rally_member_reports where status='open' order by created_at,id limit p_limit) r left join app.profiles p on p.id=r.reported_id),'[]'::jsonb);
end $$;
create function private.rally_resolve_report(p_report_id uuid,p_status text,p_note text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r app.rally_member_reports;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 args:=jsonb_build_object('report_id',p_report_id,'status',p_status,'note',p_note);
 cached:=private.command_begin(p_operation,'rally_resolve_report',args); if cached is not null then return cached; end if;
 if p_status is null or p_status not in ('resolved','dismissed') then raise exception using errcode='22023',message='status resolved or dismissed required'; end if;
 if p_note is null or btrim(p_note)='' or length(p_note)>4000 then raise exception using errcode='22023',message='resolution note required'; end if;
 update app.rally_member_reports set status=p_status,resolved_at=clock_timestamp(),resolved_by=private.request_actor(),resolution_note=btrim(p_note)
 where id=p_report_id and status='open' returning * into r;
 if not found then raise exception using errcode='40001',message='report not open'; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),case when p_status='resolved' then 'resolve_report' else 'dismiss_report' end,'rally_member_report',r.id::text,btrim(p_note),p_operation,jsonb_build_object('status',r.status,'reason',r.reason));
 return private.command_finish(p_operation,'rally_resolve_report',args,1,jsonb_build_object('report_id',r.id,'status',r.status));
end $$;

-- Vertrag zur App ---------------------------------------------------------------------
create function public.rally_preview(p_code text) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_preview(p_code) $$;
create function public.rally_open_quick(p_city uuid,p_stations text[],p_lat double precision,p_lng double precision,p_minutes integer,p_teams integer,p_name text,p_language text,p_operation uuid)
 returns jsonb language sql security invoker set search_path='' as $$ select private.rally_open_quick(p_city,p_stations,p_lat,p_lng,p_minutes,p_teams,p_name,p_language,p_operation) $$;
create function public.rally_join(p_code text,p_name text,p_leave_other boolean,p_language text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_join(p_code,p_name,p_leave_other,p_language,p_operation) $$;
create function public.rally_current(p_language text) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_current(p_language) $$;
create function public.rally_get_round(p_round uuid,p_language text) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_get_round(p_round,p_language) $$;
create function public.rally_act(p_round uuid,p_action text,p_args jsonb,p_language text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_act(p_round,p_action,p_args,p_language,p_operation) $$;
create function public.rally_list_reports(p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.rally_list_reports(p_limit) $$;
create function public.rally_resolve_report(p_report_id uuid,p_status text,p_note text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.rally_resolve_report(p_report_id,p_status,p_note,p_operation) $$;
comment on function public.rally_preview(text) is 'Vertrag zur App (P126): was hinter einem Code steckt. found false statt eines Fehlers, sonst nähme der Fehler die Zählung falscher Codes zurück: 10 in 10 Minuten je Person, dann 54000 mit dem Zeitpunkt in detail.';
comment on function public.rally_open_quick(uuid,text[],double precision,double precision,integer,integer,text,text,uuid) is 'Vertrag zur App (P126): legt eine Runde an und tritt als Gastgeber bei. Nur mit Konto, 20 in 24 Stunden. 22023 „station not eligible“ nennt in detail die abgelehnten Fassungen. Antwort ist der Stand.';
comment on function public.rally_join(text,text,boolean,text,uuid) is 'Vertrag zur App (P126): beitreten oder wiederkommen, auch als Gast (falls erlaubt). Mit p_leave_other verlässt die Person in derselben Transaktion ihre andere Runde. found false wie bei rally_preview, sonst round mit dem Stand.';
comment on function public.rally_current(text) is 'Vertrag zur App (P126): die laufende oder offene Runde der Person, sonst ihr jüngstes nicht geschlossenes Ergebnis, sonst null. Ist zugleich das Lebenszeichen.';
comment on function public.rally_get_round(uuid,text) is 'Vertrag zur App (P126): der Stand einer Runde für diese Person, zugleich ihr Lebenszeichen. null, wenn sie gegangen ist oder das Ergebnis geschlossen hat; 42501, wenn sie entfernt wurde; P0002 für Fremde.';
comment on function public.rally_act(uuid,text,jsonb,text,uuid) is 'Vertrag zur App (P126): start, set_teams{count}, renew_code, remove{member}, move{member,team}, cancel, end, arrive{station,kind}, hint{station}, answer{station,attempt,language,answer}, skip{station}, leave, dismiss, claim, report{member,reason}. Antwort: outcome applied, superseded (by: wer schneller war) oder too_late, dazu der frische Stand.';
comment on function public.rally_list_reports(integer) is 'P126, Moderation: die ältesten offenen Meldungen über Namen in Runden (1 bis 200). Verlangt moderator oder admin. Ohne die meldende Person.';
comment on function public.rally_resolve_report(uuid,text,text,uuid) is 'P126, Moderation: schließt eine Meldung als resolved oder dismissed, mit Notiz und Protokollzeile.';

-- Realtime: ein leeres Signal -----------------------------------------------------------
-- Läuft als postgres, weil nur diese Rolle realtime.send ausführen darf. Fehlt
-- Realtime oder scheitert das Senden, gilt die Änderung trotzdem.
create function private.rally_signal() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if to_regprocedure('realtime.send(jsonb,text,text,boolean)') is not null then
  perform realtime.send(jsonb_build_object('version',new.version),'changed','rally:'||new.id::text,true);
 end if;
 return null;
end $$;
-- Hören darf, wer in der Runde einen Platz hat. Senden darf niemand: dafür gibt es
-- keine Regel.
create function private.rally_may_listen(p_topic text) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from app.rally_members m where 'rally:'||m.round_id::text=p_topic and m.user_id=private.request_actor() and m.removed_at is null and (m.left_at is null or m.ended_round))
$$;
create trigger rally_round_signal after update on app.rally_rounds for each row when(old.version<>new.version) execute function private.rally_signal();
do $$ begin
 if to_regclass('realtime.messages') is not null then
  create policy rally_listen on realtime.messages for select to authenticated using(extension='broadcast' and (select private.rally_may_listen((select realtime.topic()))));
 end if;
end $$;

-- Aufräumen und Konto löschen -------------------------------------------------------------
-- Einmal je Stunde (D56). Schließt vergessene Runden, löscht sie 30 Tage nach dem
-- Ende samt Namen und Antworten, und danach anonyme Konten, die an nichts mehr
-- hängen. Supabase räumt anonyme Konten nicht von selbst weg.
create function private.rally_sweep() returns jsonb language plpgsql security invoker set search_path='' as $$
declare v_id uuid; n_closed integer:=0; n_deleted integer; n_guests integer; before constant timestamptz:=clock_timestamp()-interval '30 days';
begin
 for v_id in select id from app.rally_rounds where closed_at is null and clock_timestamp()>=case when state='open' then created_at+interval '3 hours'
   else started_at+make_interval(mins=>limit_minutes)+interval '61 seconds' end order by id for update skip locked loop
  perform private.rally_settle(v_id); n_closed:=n_closed+1;
 end loop;
 update app.rally_member_reports p set name=null,reporter_id=null,reported_id=null where (name is not null or reporter_id is not null or reported_id is not null)
  and (p.round_id is null or p.round_id in (select id from app.rally_rounds where closed_at<=before));
 delete from app.rally_rounds where closed_at<=before;
 get diagnostics n_deleted=row_count;
 delete from private.rally_wrong_codes where tried_at<clock_timestamp()-interval '1 day';
 delete from auth.users u where u.is_anonymous and u.created_at<=before
  and not exists(select 1 from app.rally_members m where m.user_id=u.id) and not exists(select 1 from private.rally_wrong_codes w where w.user_id=u.id)
  and not exists(select 1 from app.rally_member_reports p where u.id in (p.reporter_id,p.reported_id));
 get diagnostics n_guests=row_count;
 return jsonb_build_object('closed',n_closed,'deleted',n_deleted,'guests_deleted',n_guests);
end $$;
-- Für den Löschweg aus P105, vor dem Löschen in auth.users: verlässt die laufende
-- Runde wie von Hand, danach heißt die Person überall „Mitspieler“, ihre Antworten
-- bleiben beim Team. Bezahlte Ergebnisse hängen am Münzjournal und gehen mit ihm.
create function private.rally_erase_person(p_user uuid) returns void language plpgsql security invoker set search_path='' as $$
declare v_id uuid; r app.rally_rounds; m app.rally_members;
begin
 perform private.rally_lock_person(p_user);
 for v_id in select round_id from app.rally_members where user_id=p_user order by round_id loop
  r:=private.rally_settle(v_id);
  select * into m from app.rally_members where round_id=v_id and user_id=p_user;
  if r.id is not null and r.closed_at is null and m.left_at is null then perform private.rally_leave(r,m); end if;
  update app.rally_members set user_id=null,name=null where id=m.id;
  perform private.rally_bump(v_id);
 end loop;
 update app.rally_rounds set opened_by=null where opened_by=p_user;
 update app.rally_member_reports set reporter_id=null where reporter_id=p_user;
 update app.rally_member_reports set reported_id=null,name=null where reported_id=p_user;
 delete from private.rally_receipts where user_id=p_user;
 delete from private.rally_wrong_codes where user_id=p_user;
 delete from app.rally_round_results where user_id=p_user and paid_at is null;
end $$;

-- Aus einem Gast wird ein Konto (E-404): bisher entstand ein Profil nur beim
-- Anlegen, ein umgewandeltes anonymes Konto hatte also nie eines.
set local role fact_runtime;
grant execute on function private.create_profile() to postgres;
set local role postgres;
create trigger fact_auth_profile_upgrade after update of is_anonymous on auth.users for each row
 when(old.is_anonymous and not new.is_anonymous) execute function private.create_profile();

-- Medaille Teamspieler zählt bezahlte Runden, also höchstens eine am Tag. Sie bleibt
-- Entwurf, bis die Rallye angeht. Sonst ist der Rumpf der aus 20261218100000.
create or replace function private.medal_values(p_user uuid) returns table(metric text,value bigint) language sql stable security invoker set search_path='' as $$
 with mine as (
  select f.city_id,(extract(hour from cf.confirmed_at at time zone c.timezone))::integer as local_hour
  from app.collected_facts cf join app.facts f on f.id=cf.fact_id join app.cities c on c.id=f.city_id
  where cf.user_id=p_user and cf.confirmed_at is not null
 )
 select 'collected_facts',count(*) from mine
 union all select 'cities_with_ten',count(*) from (select city_id from mine group by city_id having count(*)>=10) ten
 union all select 'early_collects',count(*) from mine where local_hour<8
 union all select 'late_collects',count(*) from mine where local_hour>=22
 union all select 'clean_puzzles',count(*) from app.puzzle_attempts a
  where a.user_id=p_user and a.correct and not exists(select 1 from app.puzzle_hint_purchases h
   where h.user_id=a.user_id and h.puzzle_id=a.puzzle_id and h.hint_index>=2 and h.bought_at<=a.attempted_at)
 union all select 'group_rounds',count(*) from app.rally_round_results g where g.user_id=p_user and g.paid_at is not null
$$;

-- Rechte und Besitzer --------------------------------------------------------------------
-- Die Bausteine laufen mit den Rechten des Aufrufers: aus der App als
-- fact_runtime, aus Aufräumen und Löschen als postgres.
do $$ declare f regprocedure; begin
 for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname in ('private','public') and p.proname like 'rally\_%') or (n.nspname='private' and p.proname in ('round_name_allowed','round_name_clean','guard_rally_journal')) loop
  execute format('revoke execute on function %s from public,anon,authenticated,service_role',f);
 end loop;
end $$;
grant execute on function private.round_name_allowed(text),private.round_name_clean(text),private.rally_free_name(uuid,uuid,text),private.rally_actor(boolean),private.rally_lock_person(uuid),
 private.rally_payload(jsonb),private.rally_receipt(uuid,uuid,jsonb),private.rally_bump(uuid),private.rally_belongs(app.rally_members),private.rally_close(uuid,text,text,timestamptz),private.rally_settle(uuid),
 private.rally_end_if_done(uuid),private.rally_leave(app.rally_rounds,app.rally_members),private.rally_active_round(uuid),private.rally_smallest_team(uuid),private.rally_assign(uuid,uuid,smallint),
 private.rally_new_code(uuid),private.rally_ranking(uuid),private.rally_snapshot(uuid,uuid,text),private.rally_member(app.rally_rounds,uuid),private.rally_replay(uuid,uuid,text),private.rally_find(uuid,text),
 private.rally_at_station(app.rally_rounds,app.rally_members,text,jsonb),private.rally_start(app.rally_rounds),private.rally_claim(app.rally_rounds,app.rally_members) to fact_runtime;
grant execute on function private.rally_preview(text),private.rally_open_quick(uuid,text[],double precision,double precision,integer,integer,text,text,uuid),private.rally_join(text,text,boolean,text,uuid),
 private.rally_current(text),private.rally_get_round(uuid,text),private.rally_act(uuid,text,jsonb,text,uuid),private.rally_list_reports(integer),private.rally_resolve_report(uuid,text,text,uuid),
 public.rally_preview(text),public.rally_open_quick(uuid,text[],double precision,double precision,integer,integer,text,text,uuid),public.rally_join(text,text,boolean,text,uuid),
 public.rally_current(text),public.rally_get_round(uuid,text),public.rally_act(uuid,text,jsonb,text,uuid),public.rally_list_reports(integer),public.rally_resolve_report(uuid,text,text,uuid),
 private.rally_may_listen(text) to authenticated;
create trigger wallet_rally_writer before insert on private.wallet_entries for each row when(new.rally_result_id is not null) execute function private.guard_rally_journal();
grant create on schema private to fact_runtime;
alter function private.guard_rally_journal() owner to fact_runtime;
alter function private.rally_preview(text) owner to fact_runtime;
alter function private.rally_open_quick(uuid,text[],double precision,double precision,integer,integer,text,text,uuid) owner to fact_runtime;
alter function private.rally_join(text,text,boolean,text,uuid) owner to fact_runtime;
alter function private.rally_current(text) owner to fact_runtime;
alter function private.rally_get_round(uuid,text) owner to fact_runtime;
alter function private.rally_act(uuid,text,jsonb,text,uuid) owner to fact_runtime;
alter function private.rally_list_reports(integer) owner to fact_runtime;
alter function private.rally_resolve_report(uuid,text,text,uuid) owner to fact_runtime;
alter function private.rally_may_listen(text) owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
