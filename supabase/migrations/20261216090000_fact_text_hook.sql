begin;
-- 013 (P28): Hook des Ballon-Tipps, der kurze Anreißer statt des Titels.
-- Rein additiv: eine nullable Spalte, eine Längenregel, die nur gesetzte Werte
-- prüft, und eine Spalte hinten an public.facts. Keine Spalte der View ändert
-- Name, Typ oder Position; Fakten ohne Hook bleiben, wie sie sind.
--
-- Länge: die Datenbank ist die harte Grenze, der Linter der Faktenpipeline die
-- weiche (lint_facts.py, gemessen nach strip()). Über 60 Zeichen ist dort ein
-- Fehler, also hier auch. Unter 25 Zeichen warnt der Linter nur; ein Hook, den
-- die Pipeline durchlässt, darf am Import nicht scheitern. Dazu ist die
-- endgültige Länge laut J8 (15.12.2026) noch offen. Deshalb prüft die
-- Datenbank keine Mindestlänge außer „nicht leer“; wird später verschärft,
-- ist das eine eigene Migration. Ein leerer oder nur aus Leerraum bestehender
-- String ist kein Hook; „kein Hook“ heißt null.
alter table app.fact_texts add column hook text;
alter table app.fact_texts add constraint fact_texts_hook_length
 check(hook is null or char_length(btrim(hook,E' \t\r\n')) between 1 and 60);
comment on column app.fact_texts.hook is 'Anreißer im Ballon-Tipp der Karte, 1 bis 60 Zeichen nach dem Trimmen (Ziel des Pipeline-Linters: 25 bis 60). null: die App zeigt ihren festen Rückfallsatz.';

-- validate_fact vergleicht to_jsonb(base) mit jeder freigegebenen Übersetzung.
-- Damit gilt für hook ohne weitere Änderung dieselbe Regel wie für jedes Feld:
-- hat Deutsch einen Hook, braucht ihn auch eine freigegebene Übersetzung.

-- Alle 28 bestehenden Spalten bleiben mit Position und Typ erhalten; hook kommt
-- als 29. Spalte dazu und als Schlüssel in _i18n, wo die App Übersetzungen liest.
create or replace view public.facts with(security_invoker=true) as
select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
 t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
 ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
 extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
 f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
 'de'::text as content_language,false as is_language_fallback,
 coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption,'hook',i.hook)) from app.fact_texts i where i.fact_id=f.id),'{}'::jsonb) as _i18n,
 public.get_fact_puzzles(f.id,'de') as puzzle_fit,
 t.hook as hook
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
where f.status='published';
-- CREATE OR REPLACE behält die ACL der View; die Leser stehen trotzdem ausdrücklich da.
grant select on public.facts to anon,authenticated;
commit;
