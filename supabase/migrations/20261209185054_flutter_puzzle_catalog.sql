begin;
-- 009: safe public descriptions for the existing Flutter FactPuzzleMapper.
-- No solution/hint/answer evaluator, media finalizer, grant or award engine is added.
-- A2 granted table-wide SELECT on these records. Narrow it before adding the projection:
-- provenance and opaque operand JSON are editorial/internal, not public catalog fields.
revoke select on app.puzzles,app.puzzle_versions,app.puzzle_texts from public,anon,authenticated;
grant select(id,fact_id,current_version_id,archived_at) on app.puzzles to anon,authenticated;
grant select(id,puzzle_id,revision_no,presentation_type,difficulty,gps_radius_m,quality,findability,state) on app.puzzle_versions to anon,authenticated;
grant select(puzzle_version_id,language_code,question) on app.puzzle_texts to anon,authenticated;

create function public.get_fact_puzzles(p_fact_id bigint,p_language text default 'de') returns jsonb
language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(q.payload order by q.puzzle_id,q.puzzle_version_id),'[]'::jsonb)
 from (
  select p.id as puzzle_id,v.id as puzzle_version_id,
   jsonb_build_object(
    'puzzle_id',p.id,'puzzle_version_id',v.id,'language',t.language_code,
    'question',t.question,'type',v.presentation_type,'difficulty',v.difficulty,
    'quality',v.quality,'findability',v.findability,'gpsRadius',v.gps_radius_m,
    'choices',coalesce((select jsonb_agg(ch.label order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=t.language_code),'[]'::jsonb),
    'choice_ids',coalesce((select jsonb_agg(ch.choice_id order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=t.language_code),'[]'::jsonb)
   ) as payload
  from app.facts f
  join app.cities c on c.id=f.city_id and c.status='live'
  join app.puzzles p on p.fact_id=f.id and p.archived_at is null
  join app.puzzle_versions v on v.id=p.current_version_id and v.puzzle_id=p.id and v.state='published'
  join app.puzzle_texts t on t.puzzle_version_id=v.id and t.language_code=p_language
  where f.id=p_fact_id and f.status='published'
 ) q;
$$;
revoke execute on function public.get_fact_puzzles(bigint,text) from public,anon,authenticated,service_role;
grant execute on function public.get_fact_puzzles(bigint,text) to anon,authenticated;

-- Keep all 28 existing columns, positions and types. This declared-German row gets DE
-- descriptors only. get_fact_puzzles(...,'en') is a separate strict-language contract.
create or replace view public.facts with(security_invoker=true) as
select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
 t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
 ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
 extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
 f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
 'de'::text as content_language,false as is_language_fallback,
 coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption)) from app.fact_texts i where i.fact_id=f.id),'{}'::jsonb) as _i18n,
 public.get_fact_puzzles(f.id,'de') as puzzle_fit
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
where f.status='published';
-- CREATE OR REPLACE retains the original view SELECT ACL; spell out intended API readers.
grant select on public.facts to anon,authenticated;
commit;
