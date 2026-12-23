begin;
-- 021 (P22): Daily als Feed, J5 in docs/rebuild/fragen.md. Keine Tabelle
-- ändert sich, keine kommt dazu.
--
-- 1. Verfügbar ist eine Geschichte, wenn eine ihrer Fassungen bis heute geplant
--    war (wie bisher), oder wenn sie veröffentlicht und nie geplant ist. Die
--    zweite Sorte heißt in der PWA Reserve (daily-stories.jsx, Kopf). Was für
--    einen späteren Tag geplant ist, bleibt bis dahin zu.
-- 2. get_daily_feed: heute, danach die nächsten Geschichten quer durch die
--    Städte, und für ein Konto der eigene Verlauf in Kurzform.
-- 3. reveal_daily_guess: ein Gast rät und bekommt die Auflösung. Gespeichert
--    wird nichts. Beim Anmelden schickt die App den Tipp über
--    submit_daily_action, mit der Kennung, die sie beim Raten vergeben hat.
-- 4. daily_get und daily_submit nehmen Reserve-Geschichten an. Sonst ist ihr
--    Rumpf der aus 20261209120552, die Auswertung steht jetzt in einem Helfer,
--    den auch das Raten als Gast benutzt.

create function private.daily_available(p_version uuid,p_day date) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from app.daily_schedule where version_id=p_version and issue_date<=p_day)
 or exists(select 1 from app.daily_story_versions v where v.id=p_version and v.state='published'
  and not exists(select 1 from app.daily_story_versions w where w.story_id=v.story_id and w.state='published' and w.revision>v.revision)
  and not exists(select 1 from app.daily_schedule s join app.daily_story_versions w on w.id=s.version_id where w.story_id=v.story_id))
$$;

-- Dieselbe Rechnung wie bisher in daily_submit. correct ist null bei read und skip.
create function private.daily_evaluate(p_version app.daily_story_versions,p_action text,p_choice text,p_number numeric,out correct boolean,out near boolean)
language plpgsql stable security invoker set search_path='' as $$
declare sol private.daily_story_solutions;
begin
 near:=false;
 if p_action in ('read','skip') then
  if p_choice is not null or p_number is not null then raise exception using errcode='22023',message='read/skip cannot contain an answer'; end if;
  return;
 end if;
 select * into strict sol from private.daily_story_solutions where version_id=p_version.id;
 if p_version.format='estimate' then
  if p_choice is not null or p_number is null or p_number::text in ('NaN','Infinity','-Infinity') or p_number<p_version.minimum or p_number>p_version.maximum or mod(p_number-p_version.minimum,p_version.step)<>0 then raise exception using errcode='22023',message='finite bounded estimate required'; end if;
  correct:=abs(p_number-sol.expected_number)<=p_version.tolerance/2;
  near:=not correct and abs(p_number-sol.expected_number)<=p_version.tolerance*1.5;
 else
  if p_number is not null or p_choice is null or not exists(select 1 from app.daily_story_options where version_id=p_version.id and choice_id=p_choice) then raise exception using errcode='22023',message='valid Daily choice required'; end if;
  correct:=p_choice=sol.correct_choice_id;
 end if;
end $$;

-- Die Auflösung einer Fassung, ohne nach einer Antwort zu fragen. Nur für
-- daily_guess, das vorher selbst ausgewertet hat.
create function private.daily_reveal_version(p_version uuid,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('title',t.title,'body',t.body,'source',t.source,'answer_label',t.answer_label,'correct_choice_id',sol.correct_choice_id,'expected_number',sol.expected_number,'city_id',s.city_id,'fact_id',s.fact_id)
 from app.daily_story_versions v join app.daily_stories s on s.id=v.story_id join app.daily_story_texts t on t.version_id=v.id and t.language=p_language
 join private.daily_story_solutions sol on sol.version_id=v.id
 where v.id=p_version and v.state='published';
$$;

-- Nur ohne Konto. Ein Konto, das hier ohne Eintrag raten dürfte, könnte die
-- Lösung ansehen und danach über submit_daily_action richtig abgeben.
create function private.daily_guess(p_version uuid,p_action text,p_choice text,p_number numeric) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v app.daily_story_versions; context jsonb; is_correct boolean; is_near boolean;
begin
 if private.request_actor() is not null then raise exception using errcode='42501',message='guests only, accounts use submit_daily_action'; end if;
 if p_version is null or p_action is null or p_action not in ('read','skip','answer') then raise exception using errcode='22023',message='valid Daily action/version required'; end if;
 select * into v from app.daily_story_versions where id=p_version and state='published';
 if not found then raise exception using errcode='22023',message='published Daily version required'; end if;
 context:=private.daily_context(statement_timestamp());
 if not private.daily_available(v.id,(context->>'server_day')::date) then raise exception using errcode='22023',message='Daily not issued'; end if;
 select e.correct,e.near into is_correct,is_near from private.daily_evaluate(v,p_action,p_choice,p_number) e;
 return context||jsonb_build_object(
  'history',jsonb_build_object('story_id',v.story_id,'version_id',v.id,'action',p_action,'choice_id',p_choice,'number_value',p_number,'correct',is_correct,'near',is_near,'server_day',context->>'server_day'),
  'reveal',jsonb_build_object('de',private.daily_reveal_version(v.id,'de'),'en',private.daily_reveal_version(v.id,'en')));
end $$;

-- Reihenfolge wie dailyFeedOrder in der PWA (daily-story.jsx:166-180): die
-- reizvollsten zuerst, bei gleichem Reiz je Tag gemischt, und nie zweimal
-- dieselbe Stadt hintereinander, auch nicht direkt nach heute. Die Stadt einer
-- „Welche Stadt?“-Frage geht nur in die Reihenfolge ein, nicht in die Antwort.
create function private.daily_feed(p_language text,p_exclude uuid[],p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
 actor uuid:=private.request_actor(); context jsonb; v_day date; v_today uuid; v_today_story uuid; last_city uuid;
 ids uuid[]; versions uuid[]; cities uuid[]; taken boolean[]; picked uuid[]:='{}'::uuid[]; n integer; i integer; next_items jsonb;
begin
 if p_language is null or p_language not in ('de','en') or p_limit is null or p_limit not between 1 and 50 or coalesce(cardinality(p_exclude),0)>500 then
  raise exception using errcode='22023',message='language de/en, limit 1..50 and at most 500 excluded stories required';
 end if;
 context:=private.daily_context(statement_timestamp());
 v_day:=(context->>'server_day')::date;
 select s.version_id,v.story_id,st.city_id into v_today,v_today_story,last_city
 from app.daily_schedule s join app.daily_story_versions v on v.id=s.version_id join app.daily_stories st on st.id=v.story_id where s.issue_date=v_day;
 -- Je Geschichte die zuletzt erschienene Fassung, sonst die Reserve.
 select array_agg(c.story_id order by c.appeal desc,c.mix),array_agg(c.version_id order by c.appeal desc,c.mix),array_agg(c.city_id order by c.appeal desc,c.mix)
 into ids,versions,cities
 from (select a.story_id,a.version_id,a.appeal,a.city_id,md5(v_day::text||a.story_id::text) mix
  from (select distinct on (v.story_id) v.story_id,v.id version_id,v.appeal,st.city_id
   from app.daily_story_versions v join app.daily_stories st on st.id=v.story_id
   left join app.daily_schedule sc on sc.version_id=v.id and sc.issue_date<=v_day
   where v.state='published' and private.daily_available(v.id,v_day)
   order by v.story_id,sc.issue_date desc nulls last,v.revision desc) a
  where a.story_id is distinct from v_today_story and a.story_id<>all(coalesce(p_exclude,'{}'::uuid[]))
   and not exists(select 1 from app.daily_answers x where x.user_id=actor and x.story_id=a.story_id)
  order by a.appeal desc,mix limit 200) c;
 n:=coalesce(cardinality(ids),0);
 taken:=array_fill(false,array[greatest(n,1)]);
 while cardinality(picked)<least(p_limit,n) loop
  i:=null;
  for k in 1..n loop
   if not taken[k] and (cities[k] is null or last_city is null or cities[k]<>last_city) then i:=k; exit; end if;
  end loop;
  if i is null then
   for k in 1..n loop
    if not taken[k] then i:=k; exit; end if;
   end loop;
  end if;
  taken[i]:=true; picked:=picked||versions[i]; last_city:=cities[i];
 end loop;
 select coalesce(jsonb_agg(private.daily_question(p.version_id,p_language) order by p.position),'[]'::jsonb) into next_items
 from unnest(picked) with ordinality p(version_id,position);
 return context||jsonb_build_object(
  'today',case when v_today is not null then private.daily_get(v_today,p_language) end,
  'next',next_items,
  'answered',case when private.is_registered() then coalesce((select jsonb_agg(jsonb_build_object('story_id',a.story_id,'version_id',a.version_id,'action',a.action,
    'correct',a.correct,'near',a.near,'server_day',a.server_day,'city_id',s.city_id) order by a.received_at desc,a.story_id desc)
   from (select * from app.daily_answers where user_id=actor order by received_at desc,story_id desc limit 1000) a join app.daily_stories s on s.id=a.story_id),'[]'::jsonb) end);
end $$;

create function public.get_daily_feed(p_language text default 'de',p_exclude uuid[] default '{}',p_limit integer default 20) returns jsonb language sql stable security invoker set search_path='' as $$ select private.daily_feed(p_language,p_exclude,p_limit) $$;
comment on function public.get_daily_feed(text,uuid[],integer) is 'Vertrag zur App (P22): server_day, timezone, today (wie get_daily_story, null ohne Plan), next (bis p_limit offene Fragen ohne Lösung, ohne die Geschichten aus p_exclude) und answered (Kurzverlauf des Kontos, null für Gäste).';
create function public.reveal_daily_guess(p_version uuid,p_action text,p_choice text,p_number numeric) returns jsonb language sql stable security invoker set search_path='' as $$ select private.daily_guess(p_version,p_action,p_choice,p_number) $$;
comment on function public.reveal_daily_guess(uuid,text,text,numeric) is 'Vertrag zur App (P22): nur ohne Konto. Wertet einen Tipp aus wie submit_daily_action und liefert history und reveal (de, en), speichert aber nichts.';

revoke execute on function private.daily_available(uuid,date),private.daily_evaluate(app.daily_story_versions,text,text,numeric),private.daily_reveal_version(uuid,text),
 private.daily_guess(uuid,text,text,numeric),private.daily_feed(text,uuid[],integer),
 public.get_daily_feed(text,uuid[],integer),public.reveal_daily_guess(uuid,text,text,numeric) from public,anon,authenticated,service_role;
grant execute on function public.get_daily_feed(text,uuid[],integer),private.daily_feed(text,uuid[],integer) to anon,authenticated;
grant execute on function public.reveal_daily_guess(uuid,text,text,numeric),private.daily_guess(uuid,text,text,numeric) to anon;
grant create on schema private to fact_runtime;
alter function private.daily_available(uuid,date) owner to fact_runtime;
alter function private.daily_evaluate(app.daily_story_versions,text,text,numeric) owner to fact_runtime;
alter function private.daily_reveal_version(uuid,text) owner to fact_runtime;
alter function private.daily_guess(uuid,text,text,numeric) owner to fact_runtime;
alter function private.daily_feed(text,uuid[],integer) owner to fact_runtime;

-- Rechte und Besitzer der beiden folgenden bleiben. Neu ist jeweils nur die
-- Zeile mit daily_available und in daily_submit der Aufruf von daily_evaluate.
set local role fact_runtime;
create or replace function private.daily_get(p_version uuid,p_language text) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v app.daily_story_versions; answer app.daily_answers; context jsonb;
begin
 if p_language is null or p_language not in ('de','en') then raise exception using errcode='22023',message='Daily language de/en required'; end if;
 context:=private.daily_context(clock_timestamp());
 select * into v from app.daily_story_versions where id=p_version and state='published';
 if not found then raise exception using errcode='22023',message='Daily unavailable'; end if;
 select * into answer from app.daily_answers where user_id=private.request_actor() and story_id=v.story_id;
 if answer.version_id is distinct from v.id and not private.daily_available(v.id,(context->>'server_day')::date) then raise exception using errcode='22023',message='Daily not issued'; end if;
 return context||jsonb_build_object('requested_version_id',v.id,'question',private.daily_question(coalesce(answer.version_id,v.id),p_language),'completed_story',answer.story_id is not null,'history',case when answer.story_id is not null then to_jsonb(answer)-'user_id' end,'reveal',private.daily_reveal(answer.version_id,p_language));
end $$;
create or replace function private.daily_submit(p_version uuid,p_action text,p_choice text,p_number numeric,p_client_recorded_at timestamptz,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; v app.daily_story_versions; answer app.daily_answers; context jsonb; action_now timestamptz; is_correct boolean; is_near boolean:=false;
begin
 args:=jsonb_build_object('version_id',p_version,'action',p_action,'choice',p_choice,'number',p_number,'client_recorded_at',p_client_recorded_at at time zone 'UTC');
 cached:=private.command_begin(p_operation,'daily_submit',args); if cached is not null then return cached; end if;
 if p_version is null or p_action is null or p_action not in ('read','skip','answer') or (p_client_recorded_at is not null and not isfinite(p_client_recorded_at)) then raise exception using errcode='22023',message='valid Daily action/version/client timestamp required'; end if;
 select * into v from app.daily_story_versions where id=p_version and state='published' for share;
 if not found then raise exception using errcode='22023',message='published Daily version required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.daily.answer:'||private.request_actor()::text||v.story_id::text,0));
 select * into answer from app.daily_answers where user_id=private.request_actor() and story_id=v.story_id;
 if not found then
  action_now:=clock_timestamp();
  context:=private.daily_context(action_now);
  if not private.daily_available(v.id,(context->>'server_day')::date) then raise exception using errcode='22023',message='Daily not issued'; end if;
  select e.correct,e.near into is_correct,is_near from private.daily_evaluate(v,p_action,p_choice,p_number) e;
  insert into app.daily_answers(user_id,story_id,version_id,action,choice_id,number_value,correct,near,client_recorded_at,received_at,server_day,timezone,operation_id)
  values(private.request_actor(),v.story_id,v.id,p_action,p_choice,p_number,is_correct,is_near,p_client_recorded_at,action_now,(context->>'server_day')::date,context->>'timezone',p_operation) returning * into answer;
 end if;
 return private.command_finish(p_operation,'daily_submit',args,1,jsonb_build_object('history',to_jsonb(answer)-'user_id','reveal',jsonb_build_object('de',private.daily_reveal(answer.version_id,'de'),'en',private.daily_reveal(answer.version_id,'en'))));
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
