begin;
-- 020 (P52): drei Lesezugriffe für die App, D14, D16 und D17 in
-- docs/rebuild/fragen.md. Keine Tabelle ändert sich.
--
-- 1. get_my_puzzle_progress(): was das eigene Konto gelöst hat und was gesperrt
--    ist. Dieselbe Rechnung wie in submit_puzzle_answer, in einem Helfer, den
--    jetzt beide benutzen.
-- 2. get_fact_puzzles und damit puzzle_fit nennen je Rätsel seine Sprachen.
-- 3. public.facts liefert je Sprache den Namen der Kategorie und den ersten
--    Hinweis auf den Ort.

-- Der Stand eines Rätsels für ein Konto. locked_until ist null, solange der
-- Server eine Antwort annimmt, und immer bei einem gelösten Rätsel.
-- Wie in der PWA: getippte Antworten dürfen sich einmal vertun, Auswahl nicht.
-- Dort gilt das je Jagd, hier je 24 Stunden.
create function private.puzzle_state(p_actor uuid,p_puzzle uuid,p_version app.puzzle_versions,p_at timestamptz,
 out solved boolean,out allowed integer,out used integer,out locked_until timestamptz)
language sql stable security invoker set search_path='' as $$
 select s.solved,s.allowed,w.used,case when not s.solved then w.attempts[s.allowed]+interval '24 hours' end
 from (select exists(select 1 from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and correct) as solved,
   case when p_version.evaluation_type='choice' or p_version.presentation_type='kompass' then 1 else 2 end as allowed) s
 cross join (select count(*)::integer as used,array_agg(attempted_at order by attempted_at desc) as attempts
  from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and attempted_at>p_at-interval '24 hours') w
$$;

create function private.get_my_puzzle_progress() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); asked_at timestamptz:=statement_timestamp();
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('puzzle_id',p.id,'solved',st.solved,'locked_until',st.locked_until,
   'attempts_left',case when not st.solved then greatest(st.allowed-st.used,0) end) order by p.id)
  from (select distinct puzzle_id from app.puzzle_attempts where user_id=actor) a
  join app.puzzles p on p.id=a.puzzle_id join app.puzzle_versions v on v.id=p.current_version_id
  cross join lateral private.puzzle_state(actor,p.id,v,asked_at) st),'[]'::jsonb);
end $$;
create function public.get_my_puzzle_progress() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_puzzle_progress() $$;
comment on function public.get_my_puzzle_progress() is 'Vertrag zur App: jedes Rätsel, das das eigene Konto schon versucht hat, als Liste aus puzzle_id, solved, locked_until und attempts_left. Ohne Antworten und Lösungen. Nur mit Konto.';

-- Der erste Hinweis auf den Ort je Sprache, {"de":"…","en":"…"}. Alle weiteren
-- bleiben zu (D17); Clients lesen app.fact_navigation_hints weiter nicht.
grant select on app.fact_navigation_hints to fact_runtime;
create policy runtime_access on app.fact_navigation_hints for select to fact_runtime using(true);
create function private.fact_first_hints(p_fact_id bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_object_agg(q.language_code,q.text),'{}'::jsonb)
 from (select distinct on (h.language_code) h.language_code,h.text from app.fact_navigation_hints h
  join app.facts f on f.id=h.fact_id and f.status='published' join app.cities c on c.id=f.city_id and c.status='live'
  where h.fact_id=p_fact_id and h.kind='station' order by h.language_code,h.hint_index) q
$$;

revoke execute on function private.puzzle_state(uuid,uuid,app.puzzle_versions,timestamptz),private.get_my_puzzle_progress(),private.fact_first_hints(bigint),
 public.get_my_puzzle_progress() from public,anon,authenticated,service_role;
grant execute on function private.get_my_puzzle_progress(),public.get_my_puzzle_progress() to authenticated;
grant execute on function private.fact_first_hints(bigint) to anon,authenticated;
grant create on schema private to fact_runtime;
alter function private.puzzle_state(uuid,uuid,app.puzzle_versions,timestamptz) owner to fact_runtime;
alter function private.get_my_puzzle_progress() owner to fact_runtime;
alter function private.fact_first_hints(bigint) owner to fact_runtime;

-- Der Rumpf ist der aus 20261216110000. Neu ist nur, dass gelöst, Versuche und
-- Sperre aus private.puzzle_state kommen. Rechte und Besitzer bleiben.
set local role fact_runtime;
create or replace function private.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; answered_at timestamptz; st record;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
begin
 args:=jsonb_build_object('puzzle_version_id',p_puzzle_version_id,'language',p_language,'answer',p_answer);
 cached:=private.command_begin(p_operation,'submit_puzzle_answer',args); if cached is not null then return cached; end if;
 if p_puzzle_version_id is null or p_language is null or p_answer is null or octet_length(p_answer)>1000 then raise exception using errcode='22023',message='puzzle version, language and bounded answer required'; end if;
 -- Reihenfolge der Sperren wie in collect_fact: Stadt, Fakt, Rätsel, Regel, Konto.
 select p.id,p.fact_id,f.city_id into v_puzzle,v_fact,v_city from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.cities where id=v_city and status='live' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.facts where id=v_fact and status='published' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 select current_version_id into v_current from app.puzzles where id=v_puzzle and archived_at is null for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 select * into strict ver from app.puzzle_versions where id=p_puzzle_version_id;
 -- Kein Ersatz durch Deutsch: wer auf Englisch spielt, wird auf Englisch geprüft (E-08).
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=ver.id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 is_correct:=private.puzzle_is_correct(ver,p_language,p_answer);
 if is_correct is null then raise exception using errcode='22023',message='answer does not fit this puzzle'; end if;
 select r.* into rule from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id where c.cause_code='puzzle_solved' and r.active for share of c;
 pays:=found;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 answered_at:=clock_timestamp();
 st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 was_solved:=st.solved;
 pays:=pays and is_correct and not was_solved;
 if not was_solved then
  if st.locked_until is not null then raise exception using errcode='55000',message='puzzle attempts exhausted',detail=to_char(st.locked_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  insert into app.puzzle_attempts(user_id,puzzle_id,attempt_no,puzzle_version_id,language_code,correct,attempted_at,operation_id)
  values(actor,v_puzzle,(select coalesce(max(attempt_no),0)+1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle),ver.id,p_language,is_correct,answered_at,p_operation);
  st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 end if;
 if pays and rule.coins>0 then
  insert into app.wallet_balances(user_id,coin_balance) values(actor,rule.coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 end if;
 if pays and (rule.xp>0 or rule.score>0) then
  insert into app.progress_totals(user_id,xp,score) values(actor,rule.xp,rule.score)
  on conflict(user_id) do update set xp=progress_totals.xp+excluded.xp,score=progress_totals.score+excluded.score,version=progress_totals.version+1,updated_at=clock_timestamp();
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 select xp,score into total_xp,total_score from app.progress_totals where user_id=actor;
 result:=private.command_finish(p_operation,'submit_puzzle_answer',args,null,jsonb_build_object(
  'puzzle_id',v_puzzle,'puzzle_version_id',ver.id,'language',p_language,'correct',is_correct,'already_solved',was_solved,
  'attempts_left',case when not is_correct and not was_solved then st.allowed-st.used end,
  'locked_until',case when not is_correct and not was_solved then st.locked_until end,
  -- Die Erklärung nennt meist die Lösung. Nach einer falschen Antwort bleibt sie weg.
  'explanation',case when is_correct then (select explanation from private.puzzle_solutions where puzzle_version_id=ver.id and language_code=p_language) end,
  'rewarded',pays,'credited_coins',case when pays then rule.coins else 0 end,'credited_xp',case when pays then rule.xp else 0 end,'credited_score',case when pays then rule.score else 0 end,
  'coin_balance',coalesce(balance,0),'xp',coalesce(total_xp,0),'score',coalesce(total_score,0)));
 -- Anlass und Journal hängen an der Quittung, deshalb erst nach command_finish.
 if pays then
  insert into private.reward_sources(cause_code,source_kind,puzzle_id,command_name,command_actor,command_operation)
  values('puzzle_solved','puzzle',v_puzzle,'submit_puzzle_answer',actor,p_operation) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(actor,'puzzle_solved',v_source,rule.id) returning id into v_claim;
  if rule.coins>0 then insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(actor,'reward','puzzle_solved:'||v_claim::text,v_claim,rule.coins); end if;
  if rule.xp>0 or rule.score>0 then insert into private.progress_entries(user_id,cause_claim_id,xp_delta,score_delta) values(actor,v_claim,rule.xp,rule.score); end if;
 end if;
 return result;
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;

-- Wie in 20261209185054, dazu der Schlüssel languages. Die Texte einer Fassung
-- werden dafür einmal gelesen statt zweimal, die Zeilenrechte kosten hier am meisten.
create or replace function public.get_fact_puzzles(p_fact_id bigint,p_language text default 'de') returns jsonb
language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(q.payload order by q.puzzle_id,q.puzzle_version_id),'[]'::jsonb)
 from (
  select p.id as puzzle_id,v.id as puzzle_version_id,
   jsonb_build_object(
    'puzzle_id',p.id,'puzzle_version_id',v.id,'language',p_language,'languages',t.languages,
    'question',t.question,'type',v.presentation_type,'difficulty',v.difficulty,
    'quality',v.quality,'findability',v.findability,'gpsRadius',v.gps_radius_m,
    'choices',coalesce((select jsonb_agg(ch.label order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb),
    'choice_ids',coalesce((select jsonb_agg(ch.choice_id order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb)
   ) as payload
  from app.facts f
  join app.cities c on c.id=f.city_id and c.status='live'
  join app.puzzles p on p.fact_id=f.id and p.archived_at is null
  join app.puzzle_versions v on v.id=p.current_version_id and v.puzzle_id=p.id and v.state='published'
  cross join lateral (select jsonb_agg(l.language_code order by l.language_code) as languages,max(l.question) filter(where l.language_code=p_language) as question
   from app.puzzle_texts l where l.puzzle_version_id=v.id) t
  where f.id=p_fact_id and f.status='published' and t.question is not null
 ) q;
$$;

-- Alle 29 bestehenden Spalten bleiben mit Position und Typ; next_hints kommt als
-- 30. dazu, deutsch wie die anderen flachen Spalten und null ohne Hinweis. In
-- _i18n kommen kategorie und next_hints je Sprache dazu.
create or replace view public.facts with(security_invoker=true) as
select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
 t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
 ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
 extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
 f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
 'de'::text as content_language,false as is_language_fallback,
 coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption,'hook',i.hook,
   'kategorie',(select k.label from app.category_texts k where k.category_id=f.category_id and k.language_code=i.language_code),
   'next_hints',case when h.hints ? i.language_code then jsonb_build_array(h.hints->i.language_code) end))
  from app.fact_texts i where i.fact_id=f.id),'{}'::jsonb) as _i18n,
 public.get_fact_puzzles(f.id,'de') as puzzle_fit,
 t.hook as hook,
 case when h.hints ? 'de' then array[h.hints->>'de'] end as next_hints
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
-- offset 0 hält den Planer davon ab, die Funktion für jede Verwendung neu zu rechnen.
cross join lateral (select private.fact_first_hints(f.id) as hints offset 0) h
where f.status='published';
grant select on public.facts to anon,authenticated;
commit;
