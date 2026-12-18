begin;
-- 022 (P23): Medaillen mit vier Stufen, wie die PWA sie seit daf6dc0 zeigt
-- (02_Frontend/app/medals.jsx). Hintergrund in docs/rebuild/p23-medaillen.md.
--
-- 1. medal_definitions bekommt, wonach eine Medaille zählt (metric), die vier
--    Schwellen für Bronze, Silber, Gold und Platin und eine Reihenfolge.
--    user_medals bekommt die erreichte Stufe, 0 bis 3. Beides nur dazu, keine
--    Spalte und kein Vertrag ändert sich.
-- 2. Die sieben Medaillen der PWA. Fußgänger und Teamspieler bleiben Entwurf:
--    Kilometer und Gruppenrunden kennt der Server nicht (J42).
-- 3. Vergeben wird nur hier, aus dem, was der Server selbst weiß: bestätigte
--    Sammlungen, gelöste Rätsel und gekaufte Hinweise. Trigger auf
--    collected_facts und puzzle_attempts rechnen nach jeder Änderung des
--    eigenen Kontos nach. Eine Stufe steigt nur, sie fällt nie, und gezahlt
--    wird nichts: die PWA zahlt für Medaillen keine Münzen.
-- 4. get_my_medals liest den eigenen Stand, dazu den Stadtkenner je Stadt.
--    Den rechnet der Server bei jedem Lesen frisch, er wird nicht gespeichert.

alter table app.medal_definitions
 add column metric text check(metric in ('collected_facts','cities_with_ten','clean_puzzles','walked_km','group_rounds','early_collects','late_collects')),
 add column thresholds integer[],
 add column display_order smallint not null default 0,
 add constraint medal_thresholds_shape check(
  (metric is null and thresholds is null) or
  (metric is not null and cardinality(thresholds)=4 and array_position(thresholds,null) is null
   and thresholds[1]>0 and thresholds[1]<thresholds[2] and thresholds[2]<thresholds[3] and thresholds[3]<thresholds[4]));
alter table app.user_medals
 add column tier smallint not null default 0 check(tier between 0 and 3),
 add column tier_reached_at timestamptz not null default clock_timestamp();

insert into app.medal_definitions (key,title,metric,thresholds,display_order,public_safe,status) values
 ('collector','Geschichtensammler','collected_facts','{10,50,200,750}',1,true,'active'),
 ('globetrotter','Weltenbummler','cities_with_ten','{2,3,5,10}',2,true,'active'),
 ('riddler','Rätselfuchs','clean_puzzles','{5,25,100,400}',3,true,'active'),
 ('walker','Fußgänger','walked_km','{10,50,250,1000}',4,true,'draft'),
 ('teamplayer','Teamspieler','group_rounds','{1,5,20,75}',5,true,'draft'),
 ('earlybird','Frühaufsteher','early_collects','{1,10,30,100}',6,true,'active'),
 ('nightowl','Nachteule','late_collects','{1,10,30,100}',7,true,'active');

-- Stufe zu einem Wert: -1 heißt noch keine, 0 bis 3 Bronze bis Platin.
create function private.medal_tier(p_thresholds integer[],p_value bigint) returns smallint language sql immutable security invoker set search_path='' as $$
 select coalesce(max(t.i-1),-1)::smallint from unnest(p_thresholds) with ordinality t(s,i) where p_value>=t.s
$$;

-- Die Zählerstände eines Kontos. Läuft mit den Rechten des Aufrufers und
-- filtert selbst nach p_user, weil fact_runtime alle Sammlungen lesen darf.
-- Gezählt wird nur Bestätigtes. Früh und spät gelten in der Zeitzone der Stadt
-- und zur Zeit der Bestätigung, nicht nach der Uhr des Geräts.
-- Rätselfuchs: gelöst, ohne vorher Hinweis 2 oder 3 aufzudecken. Hinweis 1 ist
-- frei und zählt nicht, wie in der PWA (app.jsx, huntSolveStop).
create function private.medal_values(p_user uuid) returns table(metric text,value bigint) language sql stable security invoker set search_path='' as $$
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
$$;

-- Gleicht die Medaillen eines Kontos mit seinen Zählern ab. Ohne p_exact
-- steigt eine Stufe nur. Mit p_exact (nur für teststadt/entfernen.sql, als
-- postgres) gilt genau der neu gerechnete Stand: fällt eine Medaille weg, geht
-- sie auch aus der Vitrine. Liefert, was sich geändert hat.
create function private.sync_medals(p_user uuid,p_exact boolean) returns jsonb language plpgsql security invoker set search_path='' as $$
declare raised jsonb; lowered integer:=0; removed integer:=0; due jsonb;
begin
 if p_user is null or p_exact is null then raise exception using errcode='22023',message='account and mode required'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('medal_id',d.id,'key',d.key,'tier',private.medal_tier(d.thresholds,v.value))),'[]'::jsonb) into due
 from app.medal_definitions d join private.medal_values(p_user) v on v.metric=d.metric
 where d.status='active' and d.city_id is null;

 with target as (select (e->>'medal_id')::uuid as medal_id,e->>'key' as key,(e->>'tier')::smallint as tier from jsonb_array_elements(due) e),
 up as (
  insert into app.user_medals as um (user_id,medal_id,tier,tier_reached_at)
  select p_user,t.medal_id,t.tier,clock_timestamp() from target t where t.tier>=0
  on conflict (user_id,medal_id) do update set tier=excluded.tier,tier_reached_at=excluded.tier_reached_at where um.tier<excluded.tier
  returning um.medal_id,um.tier
 )
 select coalesce(jsonb_agg(jsonb_build_object('key',t.key,'tier',up.tier) order by t.key),'[]'::jsonb) into raised
 from up join target t on t.medal_id=up.medal_id;

 if p_exact then
  update app.user_medals um set tier=(e->>'tier')::smallint,tier_reached_at=clock_timestamp()
  from jsonb_array_elements(due) e
  where um.user_id=p_user and um.medal_id=(e->>'medal_id')::uuid and (e->>'tier')::smallint>=0 and um.tier>(e->>'tier')::smallint;
  get diagnostics lowered=row_count;
  delete from app.user_medal_showcase s using jsonb_array_elements(due) e
  where s.user_id=p_user and s.medal_id=(e->>'medal_id')::uuid and (e->>'tier')::smallint<0;
  delete from app.user_medals um using jsonb_array_elements(due) e
  where um.user_id=p_user and um.medal_id=(e->>'medal_id')::uuid and (e->>'tier')::smallint<0;
  get diagnostics removed=row_count;
 end if;
 return jsonb_build_object('raised',raised,'lowered',lowered,'removed',removed);
end $$;

-- Trigger: rechnet nur für das Konto nach, das gerade selbst handelt. Ein
-- Eintrag von Hand für ein fremdes Konto vergibt nichts; das holt der nächste
-- eigene Schritt des Kontos nach.
create function private.award_medals_after_collect() returns trigger language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor();
begin
 if actor is not null and exists(select 1 from changed_rows r where r.user_id=actor and r.confirmed_at is not null) then
  perform private.sync_medals(actor,false);
 end if;
 return null;
end $$;
create function private.award_medals_after_answer() returns trigger language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor();
begin
 if actor is not null and exists(select 1 from changed_rows r where r.user_id=actor and r.correct) then
  perform private.sync_medals(actor,false);
 end if;
 return null;
end $$;
create trigger medal_award_on_collect after insert on app.collected_facts referencing new table as changed_rows
 for each statement execute function private.award_medals_after_collect();
create trigger medal_award_on_confirm after update on app.collected_facts referencing new table as changed_rows
 for each statement execute function private.award_medals_after_collect();
create trigger medal_award_on_answer after insert on app.puzzle_attempts referencing new table as changed_rows
 for each statement execute function private.award_medals_after_answer();

-- fact_runtime darf Medaillen des eigenen Kontos anlegen und hochstufen, mehr
-- nicht. Löschen und Herabstufen gibt es nur für postgres.
grant insert(user_id,medal_id,tier,tier_reached_at),update(tier,tier_reached_at) on app.user_medals to fact_runtime;
create policy runtime_award on app.user_medals for insert to fact_runtime with check(user_id=(select private.request_actor()));
create policy runtime_raise on app.user_medals for update to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));

-- Der eigene Stand. medals: jede aktive Medaille und jede schon verdiente,
-- auch wenn sie inzwischen Entwurf ist (E-95). tier -1 heißt noch keine.
-- cities: jede Stadt mit veröffentlichten Fakten, Stufen ab 10, 25, 50 und
-- 80 Prozent, ab 80 das Stadtsiegel.
create function private.get_my_medals() returns jsonb language plpgsql stable security definer set search_path='' as $$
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
    from app.cities c join app.facts f on f.city_id=c.id and f.status='published'
    left join app.collected_facts cf on cf.fact_id=f.id and cf.user_id=actor and cf.confirmed_at is not null
    where c.status='live' group by c.id,c.slug) x),'[]'::jsonb));
end $$;
create function public.get_my_medals() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_medals() $$;
comment on function public.get_my_medals() is 'Vertrag zur App (P23): medals (key, title, thresholds, value, tier -1 bis 3, awarded_at, tier_reached_at) in Anzeigereihenfolge, city_steps und cities (slug, name_de, name_en, have, total, pct, tier, sealed). Nur mit Konto.';

revoke execute on function private.medal_tier(integer[],bigint),private.medal_values(uuid),private.sync_medals(uuid,boolean),
 private.award_medals_after_collect(),private.award_medals_after_answer(),private.get_my_medals(),public.get_my_medals()
 from public,anon,authenticated,service_role;
grant execute on function private.medal_tier(integer[],bigint),private.medal_values(uuid),private.sync_medals(uuid,boolean) to fact_runtime;
grant execute on function private.get_my_medals(),public.get_my_medals() to authenticated;
grant create on schema private to fact_runtime;
alter function private.award_medals_after_collect() owner to fact_runtime;
alter function private.award_medals_after_answer() owner to fact_runtime;
alter function private.get_my_medals() owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
