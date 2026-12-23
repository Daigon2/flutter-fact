begin;
-- 014 (P12): öffentliche Städteliste. Bisher kannte public nur den Stadtnamen
-- an jedem Fakt; die App braucht die Stadt selbst, mit Mittelpunkt, für den
-- Namen auf der Karte (P11) und das Städte-Blatt (P42).
--
-- Rein additiv: eine neue View, ein Leserecht. Keine Tabelle, keine Spalte und
-- keine bestehende View ändert sich. Zurücknehmen lässt sie sich mit
-- drop view public.cities, solange keine Version der App sie liest.
--
-- Gebaut wie public.facts: security_invoker, also gelten die RLS-Policies
-- public_city und public_city_text aus 20261021225158 und die dort erteilten
-- Leserechte; status='live' steht trotzdem ausdrücklich da, damit auch eine
-- Rolle ohne RLS keine Entwurfsstadt sieht.
--
-- name ist flach der deutsche Text, die übrigen Sprachen stehen in _i18n, in
-- derselben Form wie bei den Fakten. Anders als public.facts verbindet die View
-- die Texte mit left join: eine live geschaltete Stadt ohne deutschen Namen
-- soll mit Ersatznamen erscheinen und nicht verschwinden.
--
-- Bewusst nicht dabei: eine Faktenzahl (die App zählt sie aus den Fakten, die
-- sie ohnehin geladen hat), map_bounds (der Flug in eine Stadt braucht nur den
-- Mittelpunkt) und intro (P43 entscheidet, wo die Texte liegen).
create view public.cities with(security_invoker=true) as
select c.id,c.slug,coalesce(de.name,en.name,c.slug) as name,c.country_code,
 extensions.st_y(c.center::extensions.geometry) as lat,extensions.st_x(c.center::extensions.geometry) as lng,
 coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('name',i.name)) from app.city_texts i where i.city_id=c.id),'{}'::jsonb) as _i18n
from app.cities c
left join app.city_texts de on de.city_id=c.id and de.language_code='de'
left join app.city_texts en on en.city_id=c.id and en.language_code='en'
where c.status='live';
comment on view public.cities is 'Vertrag zur App: jede Stadt mit Status live. name ist deutsch (sonst englisch, sonst der Slug), weitere Sprachen in _i18n.<code>.name. lat und lng sind null, solange kein Mittelpunkt gesetzt ist.';
-- Ausdrücklich, damit die Rechte nicht an den Vorgaben des Schemas hängen (E-299).
revoke all on public.cities from public,anon,authenticated,service_role;
grant select on public.cities to anon,authenticated;
commit;
