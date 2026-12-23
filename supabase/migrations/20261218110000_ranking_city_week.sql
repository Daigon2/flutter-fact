begin;
-- 023 (P24): Rangliste je Stadt und Woche, wie die PWA sie seit Mai anbietet
-- (02_Frontend/app/screen-profil.jsx, RnkLeaderboard). Hintergrund in
-- docs/rebuild/p24-rangliste.md.
--
-- 1. Keine neue Tabelle. Gerechnet wird aus dem Punkte-Journal
--    private.progress_entries. Die Stadt kommt über den Anspruch: ein Fund
--    über reward_claims, ein gelöstes Rätsel über reward_cause_claims und
--    reward_sources, jeweils zum Fakt und dessen Stadt.
-- 2. Eine Woche beginnt am Montag um 0 Uhr in der Zeitzone der Stadt
--    (app.cities.timezone), auch über die Zeitumstellung. Die globale Woche
--    ist die Summe der Stadtwochen: jede Buchung zählt in der Woche ihrer
--    Stadt. Eine Buchung ohne Stadt rechnet in UTC (heute gibt es keine).
-- 3. Gezeigt wird nur, was get_leaderboard schon zeigt: Kennung, Name,
--    Punkte, Platz, Ausrüstung, Vitrine. Wer ausgeblendet ist oder keinen
--    Namen hat, fehlt und zählt für keinen Platz. Gleiche Punkte geben den
--    gleichen Platz, die Reihenfolge danach ist Name, dann Kennung.
-- 4. Gelesen wird mit der Rolle fact_public_reader. Sie sieht Journalzeilen
--    nur von gelisteten Konten; von Ansprüchen, Quellen, Rätseln, Fakten und
--    Städten nur die Spalten, die zur Stadt führen.
-- 5. get_ranking ist öffentlich wie get_leaderboard. get_my_ranking nennt
--    den eigenen Platz auch weit hinter der Liste, nur für das Konto aus dem
--    Token und nur für angemeldete Konten.
-- 6. Konto löschen: es kommt keine Tabelle dazu. delete_my_account löscht
--    Journal, Ansprüche und Summen schon (20261216120000), damit verschwindet
--    das Konto aus jeder Liste. 98_rangliste.test.sql prüft das.

-- Die Woche liest das Journal nach Zeit. Ohne diesen Index liest jede
-- Wochenliste das ganze Journal (EXPLAIN in p24-rangliste.md).
create index progress_entries_created on private.progress_entries(created_at);

grant select(user_id,claim_id,cause_claim_id,score_delta,created_at) on private.progress_entries to fact_public_reader;
grant select(id,fact_id) on private.reward_claims to fact_public_reader;
grant select(id,source_id) on private.reward_cause_claims to fact_public_reader;
grant select(id,puzzle_id) on private.reward_sources to fact_public_reader;
grant select(id,fact_id) on app.puzzles to fact_public_reader;
grant select(id,city_id) on app.facts to fact_public_reader;
grant select(id,timezone,status) on app.cities to fact_public_reader;
-- Wie visible_player_score: eine Zeile nur, wenn das Konto gelistet ist.
create policy visible_player_progress on private.progress_entries for select to fact_public_reader using(exists(select 1 from app.profiles p where p.id=user_id));
-- Ohne Konto-Spalte: ein Anspruch verrät erst über das Journal, wem er gehört.
create policy ranking_claim_city on private.reward_claims for select to fact_public_reader using(true);
create policy ranking_cause_claim_city on private.reward_cause_claims for select to fact_public_reader using(true);
create policy ranking_source_city on private.reward_sources for select to fact_public_reader using(true);
create policy ranking_puzzle_city on app.puzzles for select to fact_public_reader using(true);
create policy ranking_fact_city on app.facts for select to fact_public_reader using(true);
create policy ranking_city_zone on app.cities for select to fact_public_reader using(true);
set local role fact_runtime;
grant execute on function private.request_claims(),private.request_actor() to fact_public_reader;
set local role postgres;

-- Jede Buchung mit Punkten und der Stadt, aus der sie stammt. Zwei Zweige
-- statt einer Verknüpfung über coalesce: so kommt der Filter nach Stadt bis
-- zum Index der Ansprüche durch (gemessen halb so lange, p24-rangliste.md).
-- Jede Journalzeile hat genau einen der beiden Ansprüche (progress_claim_xor).
create view private.ranking_entries with(security_invoker=true) as
 select e.user_id,e.score_delta,e.created_at,f.city_id
 from private.progress_entries e join private.reward_claims rc on rc.id=e.claim_id join app.facts f on f.id=rc.fact_id
 where e.score_delta>0
 union all
 select e.user_id,e.score_delta,e.created_at,f.city_id
 from private.progress_entries e join private.reward_cause_claims cc on cc.id=e.cause_claim_id
 join private.reward_sources s on s.id=cc.source_id left join app.puzzles z on z.id=s.puzzle_id left join app.facts f on f.id=z.fact_id
 where e.score_delta>0;
revoke all on private.ranking_entries from public,anon,authenticated,service_role;
grant select on private.ranking_entries to fact_public_reader;

-- Die Woche, in der p_at liegt: Montag 0 Uhr bis Montag 0 Uhr Ortszeit. Die
-- sieben Tage werden in Ortszeit addiert, sonst wäre die Woche der
-- Zeitumstellung eine Stunde zu kurz oder zu lang.
create function private.ranking_week(p_zone text,p_at timestamptz) returns tstzrange language sql stable security invoker set search_path='' as $$
 select tstzrange(date_trunc('week',p_at at time zone p_zone) at time zone p_zone,
  (date_trunc('week',p_at at time zone p_zone)+interval '7 days') at time zone p_zone)
$$;

create function private.ranking_check(p_city uuid,p_period text) returns void language plpgsql stable security definer set search_path='' as $$
begin
 if p_period is null or p_period not in ('week','all') then raise exception using errcode='22023',message='ranking period must be week or all'; end if;
 if p_city is not null and not exists(select 1 from app.cities c where c.id=p_city and c.status='live') then
  raise exception using errcode='22023',message='ranking city must be live'; end if;
end $$;

-- Punkte je gelistetem Konto mit mehr als 0 Punkten. Gesamt und global ist
-- progress_totals, das dem Journal gleicht (95_bilanz).
create function private.ranking_scores(p_city uuid,p_period text,p_at timestamptz) returns table(user_id uuid,score bigint) language plpgsql stable security definer set search_path='' as $$
begin
 if p_period='all' and p_city is null then
  return query select t.user_id,t.score from app.progress_totals t join app.profiles p on p.id=t.user_id
   where t.score>0 and p.username is not null and p.show_in_rankings;
 elsif p_period='all' then
  return query select r.user_id,sum(r.score_delta)::bigint from private.ranking_entries r join app.profiles p on p.id=r.user_id
   where r.city_id=p_city and p.username is not null and p.show_in_rankings group by r.user_id;
 else
  -- Acht Tage in jede Richtung decken jede Woche um p_at, auch über die
  -- Zeitumstellung, und lassen den Index die Zeilen eingrenzen.
  return query with weeks as (select c.id,private.ranking_week(c.timezone,p_at) as w from app.cities c)
   select r.user_id,sum(r.score_delta)::bigint from private.ranking_entries r join app.profiles p on p.id=r.user_id
   left join weeks k on k.id=r.city_id
   where r.created_at>=p_at-interval '8 days' and r.created_at<p_at+interval '8 days'
    and coalesce(k.w,private.ranking_week('UTC',p_at))@>r.created_at
    and (p_city is null or r.city_id=p_city) and p.username is not null and p.show_in_rankings
   group by r.user_id;
 end if;
end $$;

-- Eine Zeile in der Form von get_leaderboard.
create function private.ranking_row(p_user uuid,p_handle uuid,p_username text,p_score bigint,p_rank bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('public_handle',p_handle,'username',p_username,'score',p_score,'rank',p_rank,
 'equipment',coalesce((select jsonb_agg(jsonb_build_object('slot',e.slot_id,'item_key',i.key,'label',i.label) order by e.slot_id)
  from app.user_equipment e join app.cosmetic_items i on i.id=e.item_id and i.slot_id=e.slot_id join app.cosmetic_slots slot on slot.id=e.slot_id where e.user_id=p_user),'[]'::jsonb),
 'medals',coalesce((select jsonb_agg(jsonb_build_object('key',m.key,'title',m.title) order by showcase.position)
  from app.user_medal_showcase showcase join app.medal_definitions m on m.id=showcase.medal_id where showcase.user_id=p_user),'[]'::jsonb))
$$;

create function private.ranking_board(p_city uuid,p_period text,p_limit integer,p_at timestamptz) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 perform private.ranking_check(p_city,p_period);
 if p_limit is null or p_limit<1 or p_limit>100 then raise exception using errcode='22023',message='ranking limit must be 1-100'; end if;
 with ranked as materialized (
  select s.user_id,p.public_handle,p.username,s.score,rank() over(order by s.score desc) as player_rank
  from private.ranking_scores(p_city,p_period,p_at) s join app.profiles p on p.id=s.user_id
 ), limited as (select * from ranked order by score desc,username,public_handle limit p_limit)
 select coalesce(jsonb_agg(private.ranking_row(l.user_id,l.public_handle,l.username,l.score,l.player_rank)
  order by l.score desc,l.username,l.public_handle),'[]'::jsonb) into result from limited l;
 return result;
end $$;

-- Der eigene Platz, null ohne Anmeldung, als anonymes Konto, ausgeblendet,
-- ohne Namen oder ohne Punkte in dieser Wertung.
create function private.ranking_own(p_city uuid,p_period text,p_at timestamptz) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); result jsonb;
begin
 perform private.ranking_check(p_city,p_period);
 if actor is null or coalesce((private.request_claims()->>'is_anonymous')::boolean,false) then return null; end if;
 with scores as materialized (select s.user_id,s.score from private.ranking_scores(p_city,p_period,p_at) s)
 select private.ranking_row(p.id,p.public_handle,p.username,m.score,(select count(*)+1 from scores o where o.score>m.score))
  into result from scores m join app.profiles p on p.id=m.user_id where m.user_id=actor;
 return result;
end $$;

create function public.get_ranking(p_city uuid,p_period text,p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.ranking_board(p_city,p_period,p_limit,now()) $$;
create function public.get_my_ranking(p_city uuid,p_period text) returns jsonb language sql stable security invoker set search_path='' as $$ select private.ranking_own(p_city,p_period,now()) $$;

revoke execute on function private.ranking_week(text,timestamptz),private.ranking_check(uuid,text),private.ranking_scores(uuid,text,timestamptz),
 private.ranking_row(uuid,uuid,text,bigint,bigint),private.ranking_board(uuid,text,integer,timestamptz),private.ranking_own(uuid,text,timestamptz),
 public.get_ranking(uuid,text,integer),public.get_my_ranking(uuid,text) from public,anon,authenticated,service_role;
grant execute on function private.ranking_week(text,timestamptz) to fact_public_reader;
grant execute on function private.ranking_board(uuid,text,integer,timestamptz),public.get_ranking(uuid,text,integer) to anon,authenticated;
grant execute on function private.ranking_own(uuid,text,timestamptz),public.get_my_ranking(uuid,text) to authenticated;
grant create on schema private to fact_public_reader;
alter function private.ranking_check(uuid,text) owner to fact_public_reader;
alter function private.ranking_scores(uuid,text,timestamptz) owner to fact_public_reader;
alter function private.ranking_row(uuid,uuid,text,bigint,bigint) owner to fact_public_reader;
alter function private.ranking_board(uuid,text,integer,timestamptz) owner to fact_public_reader;
alter function private.ranking_own(uuid,text,timestamptz) owner to fact_public_reader;
revoke create on schema private from fact_public_reader;
-- Die Tests rufen die Bausteine mit festem Zeitpunkt auf.
grant execute on function private.ranking_week(text,timestamptz),private.ranking_board(uuid,text,integer,timestamptz),
 private.ranking_own(uuid,text,timestamptz) to postgres;
commit;
