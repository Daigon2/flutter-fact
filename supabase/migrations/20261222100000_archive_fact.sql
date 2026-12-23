begin;
-- 027 (P92, J74, J79): Fakten archivieren. Keine Tabelle ändert sich, keine
-- kommt dazu. Einzelheiten in docs/rebuild/p92-archivieren.md.
--
-- 1. archive_fact: nur editor oder admin setzt einen veröffentlichten Fakt auf
--    archived, mit erwarteter Version, Grund und Protokollzeile, wie
--    publish_fact. Den Übergang selbst erlaubt guard_fact seit A; zurück geht
--    es nicht.
-- 2. Öffentlich ist ein archivierter Fakt danach nirgends mehr. Karte,
--    Rätsel, Hinweise, Sammeln und Merken filtern schon auf published. Neu ist
--    nur das Daily: eine Geschichte, deren Fakt archiviert ist, kommt nicht
--    mehr in den Feed, nicht mehr als heute und nimmt keine neue Antwort an.
--    Wer sie schon beantwortet hat, liest sie weiter.
-- 3. J74: Sammlung, Münzen, XP, Punkte und Medaillen bleiben, weil nichts
--    davon am Zustand des Fakts hängt. Nur der live gerechnete
--    Stadtfortschritt in get_my_medals hing daran; dort zählt ein
--    archivierter Fakt jetzt für die weiter, die ihn gesammelt haben.
--    J79: wer den Fakt gesammelt hat, sieht ihn weiter in seinem Reisebuch,
--    über get_my_archived_facts, in derselben Form wie eine Zeile aus
--    public.facts.

create function private.archive_fact(p_id bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; f app.facts;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'archive_fact',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='archive reason required'; end if;
 select * into f from app.facts where id=p_id for update;
 if not found or f.status<>'published' or f.version is distinct from p_expected_version then raise exception using errcode='40001',message='fact state/version conflict'; end if;
 update app.facts set status='archived',version=version+1,updated_at=clock_timestamp() where id=p_id returning * into f;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),'archive','fact',p_id::text,p_reason,p_operation,jsonb_build_object('status',f.status,'version',f.version));
 return private.command_finish(p_operation,'archive_fact',args,f.version,jsonb_build_object('fact_id',p_id,'state',f.status));
end $$;
create function public.archive_fact(p_id bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.archive_fact(p_id,p_expected_version,p_reason,p_operation) $$;
comment on function public.archive_fact(bigint,bigint,text,uuid) is 'Redaktion (P92): setzt einen veröffentlichten Fakt auf archived. Verlangt editor oder admin, die erwartete Version, einen Grund (1 bis 4000 Zeichen) und eine operation_id. Antwort wie publish_fact, data: fact_id und state.';

-- Die archivierten Fakten, die das eigene Konto gesammelt hat, mit genau den
-- Schlüsseln einer Zeile aus public.facts (91_archivieren prüft das). Ohne
-- Rätsel und ohne Hinweis auf den Ort: dorthin führt keine Jagd mehr.
create function private.get_my_archived_facts() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor();
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(r) order by r.id) from (
  select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
   t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
   ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
   extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
   f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
   'de'::text as content_language,false as is_language_fallback,
   coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption,'hook',i.hook,
     'kategorie',(select k.label from app.category_texts k where k.category_id=f.category_id and k.language_code=i.language_code),
     'next_hints',null))
    from app.fact_texts i where i.fact_id=f.id and i.translation_status='approved'),'{}'::jsonb) as _i18n,
   '[]'::jsonb as puzzle_fit,
   t.hook as hook,
   null::text[] as next_hints
  from app.collected_facts cf
  join app.facts f on f.id=cf.fact_id and f.status='archived'
  join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
  join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
  join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
  left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
  where cf.user_id=actor) r),'[]'::jsonb);
end $$;
create function public.get_my_archived_facts() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_archived_facts() $$;
comment on function public.get_my_archived_facts() is 'Vertrag zur App (P92, J79): die archivierten Fakten, die das eigene Konto gesammelt hat, als Liste in der Form einer Zeile aus public.facts (puzzle_fit leer, next_hints null). Nur mit Konto.';

revoke execute on function private.archive_fact(bigint,bigint,text,uuid),public.archive_fact(bigint,bigint,text,uuid),
 private.get_my_archived_facts(),public.get_my_archived_facts() from public,anon,authenticated,service_role;
grant execute on function private.archive_fact(bigint,bigint,text,uuid),public.archive_fact(bigint,bigint,text,uuid),
 private.get_my_archived_facts(),public.get_my_archived_facts() to authenticated;
grant create on schema private to fact_runtime;
alter function private.archive_fact(bigint,bigint,text,uuid) owner to fact_runtime;
alter function private.get_my_archived_facts() owner to fact_runtime;

-- Daily: Rechte und Besitzer bleiben. Neu ist in daily_available die letzte
-- Bedingung, in daily_feed und daily_today je der Aufruf von daily_available
-- bei der Geschichte von heute. Sonst sind die Rümpfe die aus 20261218090000
-- und 20261209120552.
set local role fact_runtime;
create or replace function private.daily_available(p_version uuid,p_day date) returns boolean language sql stable security invoker set search_path='' as $$
 select (exists(select 1 from app.daily_schedule where version_id=p_version and issue_date<=p_day)
 or exists(select 1 from app.daily_story_versions v where v.id=p_version and v.state='published'
  and not exists(select 1 from app.daily_story_versions w where w.story_id=v.story_id and w.state='published' and w.revision>v.revision)
  and not exists(select 1 from app.daily_schedule s join app.daily_story_versions w on w.id=s.version_id where w.story_id=v.story_id)))
 and not exists(select 1 from app.daily_story_versions v join app.daily_stories st on st.id=v.story_id join app.facts f on f.id=st.fact_id
  where v.id=p_version and f.status='archived')
$$;

create or replace function private.daily_feed(p_language text,p_exclude uuid[],p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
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
 from app.daily_schedule s join app.daily_story_versions v on v.id=s.version_id join app.daily_stories st on st.id=v.story_id where s.issue_date=v_day
 and private.daily_available(s.version_id,v_day);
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

create or replace function private.daily_today(p_language text) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare context jsonb; v uuid;
begin
 if p_language is null or p_language not in ('de','en') then raise exception using errcode='22023',message='Daily language de/en required'; end if;
 context:=private.daily_context(clock_timestamp());
 select version_id into v from app.daily_schedule where issue_date=(context->>'server_day')::date
 and private.daily_available(version_id,(context->>'server_day')::date);
 if v is null then return context||jsonb_build_object('scheduled',null); end if;
 return context||jsonb_build_object('scheduled',private.daily_get(v,p_language));
end $$;

-- Medaillen (J74): Stufen sind gespeichert und steigen nur, die zählen ohnehin
-- weiter. Der Stadtfortschritt wird dagegen live gerechnet. Ohne Änderung
-- verlöre, wer einen später archivierten Fakt gesammelt hat, einen Fakt im
-- Zähler und im Nenner, und ein Stadtsiegel bei 80 Prozent konnte wieder
-- verschwinden. Deshalb zählt ein archivierter Fakt für genau die Konten
-- weiter, die ihn bestätigt gesammelt haben; für alle anderen fällt er weg.
-- Sonst ist der Rumpf der aus 20261218100000.
create or replace function private.get_my_medals() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); city_steps constant integer[]:=array[10,25,50,80];
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return jsonb_build_object(
  'medals',coalesce((select jsonb_agg(jsonb_build_object('key',d.key,'title',d.title,'thresholds',to_jsonb(d.thresholds),
    'value',coalesce(v.value,0),'tier',coalesce(um.tier,-1),'awarded_at',um.awarded_at,'tier_reached_at',um.tier_reached_at)
    order by d.display_order,d.key)
   from app.medal_definitions d
   left join app.user_medals um on um.medal_id=d.id and um.user_id=actor
   left join private.medal_values(actor) v on v.metric=d.metric
   where d.city_id is null and d.thresholds is not null and (d.status='active' or um.medal_id is not null)),'[]'::jsonb),
  'city_steps',to_jsonb(city_steps),
  'cities',coalesce((select jsonb_agg(jsonb_build_object('slug',x.slug,'name_de',x.name_de,'name_en',x.name_en,
    'have',x.have,'total',x.total,'pct',x.pct,'tier',private.medal_tier(city_steps,x.pct),'sealed',x.pct>=city_steps[4])
    order by x.pct desc,x.slug)
   from (select c.slug,
     (select t.name from app.city_texts t where t.city_id=c.id and t.language_code='de') as name_de,
     (select t.name from app.city_texts t where t.city_id=c.id and t.language_code='en') as name_en,
     count(f.id) as total,
     count(cf.fact_id) as have,
     (count(cf.fact_id)*100/count(f.id)) as pct
    from app.cities c join app.facts f on f.city_id=c.id and (f.status='published' or (f.status='archived' and exists(
      select 1 from app.collected_facts m where m.fact_id=f.id and m.user_id=actor and m.confirmed_at is not null)))
    left join app.collected_facts cf on cf.fact_id=f.id and cf.user_id=actor and cf.confirmed_at is not null
    where c.status='live' group by c.id,c.slug) x),'[]'::jsonb));
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
