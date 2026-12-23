begin;
-- P122: Stammdaten für die Produktion. Begründung und Weg der Fakten:
-- docs/rebuild/p122-stammdaten-und-faktenweg.md.
--
-- Bis hierher gab es Kategorien und Städte nur in supabase/seed.sql, und der
-- läuft nie in der Produktion. Dort lehnt save_editor_fact_draft deshalb jeden
-- Fakt ab: city_id und category_id sind Pflicht und Fremdschlüssel.
--
-- Nur Zeilen, kein Schema. Jede Anweisung lässt Vorhandenes stehen, auch
-- abweichende Namen. Der Seed läuft in CI und lokal danach und trägt dieselben
-- Schlüssel mit on conflict do nothing ein.

-- Die ersten zehn wie im Seed (tool/import_legacy_facts.dart), dazu „Stadt heute“
-- mit dem Namen aus der App (J125). Die Kennung entscheidet in der App über
-- Farbe, Zeichen und Name (FactCategory). Der Creator bietet genau diese elf an,
-- das prüft creator_categories_test.dart.
insert into app.categories (id, sort_order) values
  ('hist', 1), ('arch', 2), ('pers', 3), ('kult', 4), ('myth', 5),
  ('fun', 6), ('geo', 7), ('kirche', 8), ('dark', 9), ('kul', 10),
  ('heute', 11)
on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values
  ('hist', 'de', 'Geschichte'), ('hist', 'en', 'History'),
  ('arch', 'de', 'Architektur'), ('arch', 'en', 'Architecture'),
  ('pers', 'de', 'Persönlichkeiten'), ('pers', 'en', 'Historical Figures'),
  ('kult', 'de', 'Kultur'), ('kult', 'en', 'Culture'),
  ('myth', 'de', 'Mythen & Legenden'), ('myth', 'en', 'Myths & Legends'),
  ('fun', 'de', 'Fun-Fact'), ('fun', 'en', 'Fun Fact'),
  ('geo', 'de', 'Geografie & Natur'), ('geo', 'en', 'Geography & Nature'),
  ('kirche', 'de', 'Kirche & Glaube'), ('kirche', 'en', 'Church & Faith'),
  ('dark', 'de', 'Dunkel & Kriminell'), ('dark', 'en', 'Dark & Criminal'),
  ('kul', 'de', 'Kulinarisch'), ('kul', 'en', 'Food & Drink'),
  ('heute', 'de', 'Stadt heute'), ('heute', 'en', 'City Today')
on conflict do nothing;

-- Mittelpunkt ist der Marienplatz. Der Seed trägt den Schwerpunkt der alten
-- Fakten, der je nach Auswahl 2 bis 3 km daneben liegt. Die App fliegt dorthin
-- und zählt 30 km darum herum als München.
--
-- live und nicht draft: publish_fact verlangt eine live geschaltete Stadt, und
-- eine Stadt ohne Fakten bleibt in der App unauffällig.
insert into app.cities (slug, country_code, timezone, center, status)
values ('muenchen', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(11.5755 48.1374)'::extensions.geography, 'live')
on conflict (slug) do nothing;
insert into app.city_texts (city_id, language_code, name)
select c.id, v.language_code::app.language_code, v.name
  from app.cities c, (values ('de', 'München'), ('en', 'Munich')) v(language_code, name)
 where c.slug = 'muenchen'
on conflict do nothing;
commit;
