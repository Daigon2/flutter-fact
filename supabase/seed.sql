-- Erzeugt von tool/import_legacy_facts.dart aus dem Altbackup.
-- Nicht von Hand bearbeiten. Nur für lokale Datenbanken und
-- Testprojekte, nie für die Produktion.
begin;

-- Redaktionskonto als Herausgeber, ohne Passwort, kein Login.
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, is_anonymous)
values ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f4c7', 'authenticated', 'authenticated', 'redaktion@fact.local', '{}'::jsonb, '{}'::jsonb, now(), now(), false)
on conflict (id) do nothing;
update app.profiles set username = 'redaktion' where id = '00000000-0000-4000-8000-00000000f4c7' and username is null;
insert into private.user_roles (user_id, role) values ('00000000-0000-4000-8000-00000000f4c7', 'editor') on conflict do nothing;

-- Kategorien
insert into app.categories (id, sort_order) values ('hist', 1) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('hist', 'de', 'Geschichte'), ('hist', 'en', 'History') on conflict do nothing;
insert into app.categories (id, sort_order) values ('arch', 2) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('arch', 'de', 'Architektur'), ('arch', 'en', 'Architecture') on conflict do nothing;
insert into app.categories (id, sort_order) values ('pers', 3) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('pers', 'de', 'Persönlichkeiten'), ('pers', 'en', 'Historical Figures') on conflict do nothing;
insert into app.categories (id, sort_order) values ('kult', 4) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('kult', 'de', 'Kultur'), ('kult', 'en', 'Culture') on conflict do nothing;
insert into app.categories (id, sort_order) values ('myth', 5) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('myth', 'de', 'Mythen & Legenden'), ('myth', 'en', 'Myths & Legends') on conflict do nothing;
insert into app.categories (id, sort_order) values ('fun', 6) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('fun', 'de', 'Fun-Fact'), ('fun', 'en', 'Fun Fact') on conflict do nothing;
insert into app.categories (id, sort_order) values ('geo', 7) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('geo', 'de', 'Geografie & Natur'), ('geo', 'en', 'Geography & Nature') on conflict do nothing;
insert into app.categories (id, sort_order) values ('kirche', 8) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('kirche', 'de', 'Kirche & Glaube'), ('kirche', 'en', 'Church & Faith') on conflict do nothing;
insert into app.categories (id, sort_order) values ('dark', 9) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('dark', 'de', 'Dunkel & Kriminell'), ('dark', 'en', 'Dark & Criminal') on conflict do nothing;
insert into app.categories (id, sort_order) values ('kul', 10) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label) values ('kul', 'de', 'Kulinarisch'), ('kul', 'en', 'Food & Drink') on conflict do nothing;

-- München: 10 Fakten
insert into app.cities (slug, country_code, timezone, center, status) values ('muenchen', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(11.534403 48.125614)'::extensions.geography, 'live') on conflict (slug) do nothing;
insert into app.city_texts (city_id, language_code, name) values ((select id from app.cities where slug = 'muenchen'), 'de', 'München'), ((select id from app.cities where slug = 'muenchen'), 'en', 'Munich') on conflict do nothing;
insert into app.city_zones (city_id, code) values ((select id from app.cities where slug = 'muenchen'), 2) on conflict do nothing;
insert into app.city_zones (city_id, code) values ((select id from app.cities where slug = 'muenchen'), 3) on conflict do nothing;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 2), 'SRID=4326;POINT(11.529700 48.039200)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Grünwald hat eine mittelalterliche Burg – und ist heute Münchens reichste Gemeinde', 'Burg Grünwald, südlich von München auf einem Isarhöhenrücken gelegen, ist eine der besterhaltenen mittelalterlichen Burganlagen Bayerns. Gegründet im 13. Jahrhundert von den Wittelsbachern als Grenzfestung, war sie zeitweise Gefängnis für politische Gefangene. Heute beherbergt sie ein archäologisches Museum.[1]', null, 'Burg Grünwald · Grünwald', '[ Burg Grünwald · Grünwald ]', 'Archäologische Staatssammlung München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Archäologische Staatssammlung München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_294'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'arch', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.579000 48.141200)'::extensions.geography, 2, 'editorial', 'de', array['#1A2030', '#0D1018']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Brunnenhof in der Residenz hat einen goldenen Perseus – und kaum jemand findet ihn', 'Im Innenhof der Residenz, dem sogenannten Brunnenhof, steht einer der schönsten Brunnen Deutschlands: der Wittelsbacherbrunnen mit einer Perseus-Figur aus dem 16. Jahrhundert. Der Hof ist über einen schmalen Durchgang von der Residenzstraße zugänglich – kostenlos, ohne Ticket, zu jeder Öffnungszeit. Und trotzdem sind selten mehr als ein Dutzend Menschen dort.[1]', null, 'Residenz Brunnenhof · Residenzstraße', '[ Residenz Brunnenhof · Residenzstraße ]', 'Bayerische Schlösserverwaltung', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Bayerische Schlösserverwaltung')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_579'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Gebäuseseiten umgeben den Brunnenhof in einem Karree?

→ ANTWORT_KURZ: 4');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Der Brunnenhof wird von vier Gebäudeseiten in einem Karree umgeben – ein klassischer Renaissance-Innenhof der Residenz.', array['4']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'arch', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 2), 'SRID=4326;POINT(11.565700 48.249600)'::extensions.geography, 2, 'editorial', 'de', array['#1A2030', '#0D1018']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Schloss Schleißheim wurde als bayerisches Versailles gebaut – und blieb halb fertig', 'Schloss Schleißheim nördlich von München sollte das größte Barockschloss nördlich der Alpen werden – ein direktes Gegenstück zu Versailles, Ausdruck des Machtanspruchs der Wittelsbacher. Kurfürst Max Emanuel begann den Bau 1701, nach dem Vorbild der großen französischen Residenzen. Die Pläne waren grandios: ein dreiteiliges Ensemble aus Neuschloss, Lustheim und Altem Schloss.[1]', null, 'Schloss Schleißheim · Oberschleißheim', '[ Schloss Schleißheim · Oberschleißheim ]', 'Bayerische Schlösserverwaltung · Stadtarchiv München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Bayerische Schlösserverwaltung · Stadtarchiv München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_213'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.573614 48.138566)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Teufel stampfte auf – und wurde trotzdem übers Ohr gehauen', 'Im Westeingang der Frauenkirche liegt ein schwarzer Fußabdruck im Marmorboden: der Teufelstritt. Der Teufel wettete mit Baumeister Jörg von Halsbach, dass man von dieser Stelle kein einziges Fenster sehen würde – und hatte recht, denn die gotischen Pfeiler verdecken alles. Er stampfte triumphierend auf. Einen Schritt weiter sah er das gesamte Fensterpanorama und wusste, dass er hereingelegt worden war.', null, 'Frauenkirche · Altstadt', '[ Frauenkirche · Altstadt ]', 'Wikipedia · Stadtarchiv München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia · Stadtarchiv München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_645'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Stell dich auf den schwarzen Fußabdruck im Westeingang. Siehst du die Fenster der Frauenkirche? Mach einen Schritt vorwärts. Jetzt?

→ ANTWORT_KURZ: Nein, dann Ja');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Von der Stelle des Teufelstritts sieht man keine Fenster (der Teufel hatte recht) – aber sobald man einen Schritt vorwärts tritt, werden die Fenster sichtbar.', array['Nein, dann Ja']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Zwiebeltürme hat die Frauenkirche?

→ ANTWORT_KURZ: 2');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Frauenkirche hat zwei charakteristische Zwiebeltürme, die Münchens Skyline prägen.', array['2']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.576867 48.140027)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Münchens erste Barockkirche – wieder ein Kind, das es ermöglichte', '1662, zwei Jahre nach der Geburt des ersehnten Sohnes Maximilian Emanuel, ließ Kurfürstin Henriette Adelaide die Theatinerkirche als Dankeskirche errichten.[1] Ihr Mann hatte gelobt: Kommt der männliche Erbe, wird ihm eine Kirche geweiht. Architekt Agostino Barelli kam direkt aus Bologna und brachte den römischen Hochbarock nach München – eine Formsprache, die der Stadt vollkommen fremd war. Die gelbe Ockerfassade, die Doppeltürme und die mächtige Kuppel waren 1662 ein architektonischer Schock für das noch weitgehend gotische München.[2]', null, 'Theatinerkirche · Odeonsplatz', '[ Theatinerkirche · Odeonsplatz ]', 'Wikipedia · Stadtarchiv München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia · Stadtarchiv München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_657'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Türme siehst du auf der Fassade der Theatinerkirche am Odeonsplatz?

→ ANTWORT_KURZ: zwei');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Theatinerkirche hat zwei charakteristische Türme auf ihrer barocken Fassade am Odeonsplatz – ein ikonisches Merkmal der Münchner Silhouette.', array['zwei']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.567148 48.138752)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Augustiner ist die älteste Münchner Brauerei – und das einzige Bier, das auf der Wiesn aus Holzfässern zapft', 'Das Augustiner Bräu wurde um 1328 von Augustinermönchen gegründet – damit ist es die älteste Münchner Brauerei, noch vor Hofbräu und Löwenbräu.[1] 1803, nach der Säkularisation Bayerns, verloren die Mönche Kloster und Brauerei – sie gingen in bürgerliche Hand über. Augustiner ist das einzige Bier auf dem Oktoberfest, das noch aus echten Holzfässern ausgeschenkt wird; alle anderen Brauereien nutzen Edelstahlfässer. Der Unterschied ist für geübte Gaumen messbar: Holz lässt Mikromengen Sauerstoff eindringen, was das Bier runder und weniger herb macht.[2]', null, 'Augustiner Stammhaus · Neuhauser Straße', '[ Augustiner Stammhaus · Neuhauser Straße ]', 'Wikipedia · Augustiner Bräu', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia · Augustiner Bräu')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_664'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welchem Jahrhundert wurde Augustiner gegründet? Suche nach einer Jahreszahl am Haus oder auf einem Schild.

→ ANTWORT_KURZ: 1328, 14. Jahrhundert');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Augustiner wurde um 1328 von Augustinermönchen gegründet – damit Münchens älteste Brauerei, deutlich älter als Hofbräu oder Löwenbräu.', array['1328, 14. Jahrhundert']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Zähle die Kassetten in einer vollständigen Reihe der originalen Kassettendecke – wie viele sind es ungefähr?

→ ANTWORT_KURZ: etwa 30–40 Kassetten');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die originale Kassettendecke im Stammhaus zeigt ein klassisches Muster mit etwa 30–40 sichtbaren Kassetten pro Reihe – typisch für bayerische Gasthof-Architektur.', array['etwa 30–40 Kassetten']::text[]);
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'myth', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 2), 'SRID=4326;POINT(11.185900 47.973600)'::extensions.geography, 2, 'editorial', 'de', array['#1A0E2E', '#0A0614']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Andechs ist Münchens Bierberg – und ein Kloster, das seit 1455 ohne Unterbrechung braut', 'Das Kloster Andechs, 40 Kilometer südwestlich von München auf einem Hügel über dem Ammersee, braut seit 1455 ohne Unterbrechung Bier – eines der ältesten kontinuierlichen Brauereirecht der Welt. Das «Andechser Doppelbock Dunkel» ist legendär; Pilger kommen heute oft so sehr wegen des Biers wie wegen des Heiligentums.[1]', null, 'Kloster Andechs · Ammersee', '[ Kloster Andechs · Ammersee ]', 'Kloster Andechs · Bayerische Benediktinerkongregation', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Kloster Andechs · Bayerische Benediktinerkongregation')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_226'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.575000 48.138000)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Münchner Fasching beginnt am 7. Januar – und ist der größte Maskenzug in Deutschland nach Köln', 'Münchens Fasching beginnt offiziell am 7. Januar nach dem Dreikönigstag und endet am Faschingsdienstag vor Aschermittwoch. Im Gegensatz zu Köln oder Mainz hat München keine zentrale Karnevalsorganisation, sondern Hunderte von Faschingsgesellschaften, die parallel Bälle, Umzüge und Feiern veranstalten.[1]', null, 'München Altstadt · Faschingsumzug', '[ München Altstadt · Faschingsumzug ]', 'Stadtteil-Faschingsgesellschaften München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Stadtteil-Faschingsgesellschaften München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_472'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 3), 'SRID=4326;POINT(11.606700 48.152900)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Thomas Mann hatte in München seine schönste Villa – und verließ sie 1933 für immer, mit einer Skiurlaubstasche', 'Thomas Mann wohnte ab 1910 in einer prächtigen Villa im Münchner Herzogpark an der Poschingerstraße. Es war sein Hauptwohnsitz während der produktivsten Schaffensphase: Dort schrieb er «Der Zauberberg», erhielt die Nachricht vom Nobelpreis 1929 und empfing Literaten, Musiker und Künstler.[1]', null, 'Thomas-Mann-Haus · Poschingerstraße 1', '[ Thomas-Mann-Haus · Poschingerstraße 1 ]', 'Stadtarchiv München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Stadtarchiv München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_452'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'muenchen'), 'arch', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'muenchen') and code = 2), 'SRID=4326;POINT(11.584400 48.144300)'::extensions.geography, 2, 'editorial', 'de', array['#1A2030', '#0D1018']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Das Haus der Kunst war Hitlers erstes NS-Repräsentativgebäude – und hatte bei der Eröffnung ein tropfendes Dach', 'Das Haus der Deutschen Kunst (heute Haus der Kunst), entworfen von Paul Ludwig Troost, war das erste große Repräsentativgebäude des NS-Regimes – eröffnet 1937 von Hitler persönlich. Es sollte die neue «Architektur der Stärke» verkörpern: nüchtern, monumental, ohne Ornament. Beim ersten Regenguss nach der Eröffnung tropfte das Dach.[1]', null, 'Haus der Kunst · Prinzregentenstraße', '[ Haus der Kunst · Prinzregentenstraße ]', 'Haus der Kunst München · NS-Dokumentationszentrum München', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Haus der Kunst München · NS-Dokumentationszentrum München')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'MUC_272'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
end
$seed$;

-- Göttingen: 10 Fakten
insert into app.cities (slug, country_code, timezone, center, status) values ('goettingen', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(9.939755 51.535106)'::extensions.geography, 'live') on conflict (slug) do nothing;
insert into app.city_texts (city_id, language_code, name) values ((select id from app.cities where slug = 'goettingen'), 'de', 'Göttingen'), ((select id from app.cities where slug = 'goettingen'), 'en', 'Göttingen') on conflict do nothing;
insert into app.city_zones (city_id, code) values ((select id from app.cities where slug = 'goettingen'), 1) on conflict do nothing;
insert into app.city_zones (city_id, code) values ((select id from app.cities where slug = 'goettingen'), 2) on conflict do nothing;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'fun', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 2), 'SRID=4326;POINT(9.926940 51.536700)'::extensions.geography, 2, 'editorial', 'de', array['#001A1A', '#000A0A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Drei Kilometer, die mehr Nobelpreise produzierten als viele Länder', 'Zwischen Bahnhof und Universitätsviertel liegen drei Kilometer Asphalt, die in der Physikgeschichte eine eigene Adresse haben. Über diesen Weg pendelten Max Born, James Franck und Werner Heisenberg. Sie trugen oft einen Notizblock in der Hand und eine halbe Theorie im Kopf. Wer in Göttingen aus dem Zug stieg, betrat in den 1920er-Jahren das Zentrum der Quantenphysik. Die Stadt zählt heute über 40 Nobelpreisträger, die hier lehrten, studierten oder forschten. Manche kehrten nach 1933 nie zurück. Heisenberg blieb in Deutschland. Born floh nach Edinburgh und Franck nach Chicago. Wer den Bahnhof verlässt und Richtung Innenstadt blickt, schaut auf einen schmalen Korridor aus Häusern. Er beherbergte einst die dichteste Konzentration physikalischen Genies in Europa.', null, 'Bahnhof Göttingen', '[ Bahnhof Göttingen ]', 'Wikipedia: Göttingen Hauptbahnhof; Wikipedia: Göttingen #Wissenschaft', 'approved'),
    (v_fact, 'en', 'Three kilometres that produced more Nobel laureates than most countries', 'Three kilometres of asphalt link the station to the university quarter. Max Born, James Franck and Werner Heisenberg walked this route with half a theory in their heads and a notepad in hand. Step off a train in the 1920s and you entered the centre of quantum physics. Göttingen now counts over 40 Nobel laureates who taught, studied or researched here. Some never came back after 1933. Heisenberg stayed in Germany. Born fled to Edinburgh, Franck to Chicago. Leave the station and look towards the city centre: you''re staring down a narrow corridor of buildings that once held the densest concentration of physical genius in Europe.', null, 'Bahnhof Göttingen', '[ Bahnhof Göttingen ]', 'Wikipedia: Göttingen Hauptbahnhof; Wikipedia: Göttingen #Wissenschaft', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Göttingen Hauptbahnhof'),
    (v_fact, 2, 'Wikipedia: Göttingen #Wissenschaft')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_058'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Gleise hat der Bahnhof Göttingen?

→ zählen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Der Göttinger Bahnhof ist ein wichtiger ICE-Knoten zwischen Hannover und Kassel. Die genaue Zahl der Bahnsteiggleise lässt sich am besten von der oberen Brücke über die Halle aus überblicken.', array['offene Antwort (vor Ort zählen)']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Geh auf die Fußgängerbrücke über den Gleisen und schau von oben hinunter.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'mcq', 'choice', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welche Himmelsrichtung musst du vom Bahnhof gehen, um zur Universität zu kommen?

→ schauen');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c1', 1, 'Norden');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c2', 2, 'Osten');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c3', 3, 'Süden');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, correct_choice_id) values (v_version, 'de', 'Die Innenstadt mit der Universität liegt östlich des Bahnhofs. Wer die Goethe-Allee überquert, folgt damit der gleichen Strecke wie einst Max Born oder Werner Heisenberg.', 'c2');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Stell dich mit dem Rücken zum Bahnhofsgebäude und schau, wo die Sonne mittags höher steht: links oder rechts von dir.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Die Hauptachse heißt Goethe-Allee und zieht dich direkt ins Zentrum.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'mcq', 'choice', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welcher der drei berühmten Göttinger Quantenphysiker blieb nach 1933 in Deutschland?

→ fragen');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c1', 1, 'Max Born');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c2', 2, 'Werner Heisenberg');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values (v_version, 'de', 'c3', 3, 'James Franck');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, correct_choice_id) values (v_version, 'de', 'Werner Heisenberg blieb in Deutschland und arbeitete später am Uranprojekt mit. Max Born ging nach Edinburgh und James Franck nach Chicago. Frag einen Reisenden vor Ort, wer den Namen sofort einordnen kann.', 'c2');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Es ist der einzige Name in der Liste, der mit demselben Buchstaben endet, mit dem die berühmte Theorie beginnt.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Er erhielt seinen Nobelpreis 1932, also bevor die Diktatur begann.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Sein Name beginnt wie der unsichere Zustand in seiner eigenen Theorie.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.940160 51.530307)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Physiker, der zweimal Göttingen verließ', 'An der Bunsenstraße 16 lebte von 1922 bis 1925 ein junger Doktorand, der später die Atombombe bauen sollte: J. Robert Oppenheimer. Der Amerikaner kam nach Göttingen, um bei Max Born Quantenphysik zu studieren. Seine Dissertation schrieb er in nur einem Jahr, mit summa cum laude. Doch schon während des Studiums zeigte sich sein schwieriges Temperament. Einmal vergiftete er einen Apfel mit Chemikalien und legte ihn auf den Schreibtisch seines Doktorvaters Patrick Blackett in Cambridge. Nur durch Zufall wurde der Apfel nicht gegessen. Die Universitätsleitung wollte Oppenheimer relegieren, seine Eltern verhinderten es durch Intervention. Nach der Promotion verließ er Göttingen Richtung USA. 20 Jahre später leitete er das Manhattan-Projekt in Los Alamos. Nach dem Abwurf der Bomben auf Hiroshima und Nagasaki zitierte er die Bhagavad Gita: Jetzt bin ich der Tod geworden, der Zerstörer der Welten. 1947 kam er ein letztes Mal nach Göttingen, um einen Vortrag zu halten. Das Haus in der Bunsenstraße steht noch, eine Gedenktafel erinnert an den berühmtesten und umstrittensten Bewohner.', null, 'Julius Robert Oppenheimer', '[ Julius Robert Oppenheimer ]', 'Wikipedia: J. Robert Oppenheimer, Kai Bird/Martin J. Sherwin: American Prometheus (2005)', 'approved'),
    (v_fact, 'en', 'The physicist who left Göttingen twice', 'A young doctoral student lived at Bunsenstraße 16 from 1922 to 1925. Later he would build the atomic bomb: J. Robert Oppenheimer. The American came to Göttingen to study quantum physics under Max Born. He wrote his dissertation in just one year, summa cum laude. But his difficult temperament showed early. Once he poisoned an apple with chemicals and left it on his supervisor Patrick Blackett''s desk in Cambridge. Only by chance was the apple not eaten. The university wanted to expel Oppenheimer; his parents stopped them through intervention. After graduation he left Göttingen for the USA. Twenty years later he ran the Manhattan Project in Los Alamos. After the bombs dropped on Hiroshima and Nagasaki, he quoted the Bhagavad Gita: Now I am become Death, the destroyer of worlds. In 1947 he came to Göttingen one last time to give a lecture. The house on Bunsenstraße still stands. A plaque marks its most famous and most controversial resident.', null, 'Julius Robert Oppenheimer', '[ Julius Robert Oppenheimer ]', 'Wikipedia: J. Robert Oppenheimer, Kai Bird/Martin J. Sherwin: American Prometheus (2005)', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: J. Robert Oppenheimer, Kai Bird/Martin J. Sherwin: American Prometheus (2005)')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_061'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welche Hausnummer trägt das Gebäude, in dem Oppenheimer wohnte?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Hausnummer 16 steht an der Fassade des Hauses in der Bunsenstraße.', array['16']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau dir die Hausnummern in der Bunsenstraße genau an.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Aus welchem Material besteht die Fassade des Oppenheimer-Hauses hauptsächlich?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Fassade des Hauses ist aus rotem Backstein gebaut, typisch für die Bauweise der 1920er Jahre in Göttingen.', array['Backstein']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Achte auf die Farbe und Struktur der Außenwand.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Das Baumaterial war in den 1920er Jahren in dieser Gegend sehr verbreitet.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'zaehlen', 'count', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Stockwerke hat das Gebäude, in dem Oppenheimer seine Dissertation schrieb?

→ zählen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, expected_number) values (v_version, 'de', 'Das Haus hat drei Stockwerke über dem Erdgeschoss, typisch für Professorenwohnhäuser dieser Zeit.', 3);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Zähle die Fensterreihen von unten nach oben.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Das Erdgeschoss zählt als erstes Stockwerk.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Achte darauf, ob es ein Dachgeschoss mit eigenen Fenstern gibt.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.944225 51.538918)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Theologe, der die Bibel zerpflückte und dafür seine Professur aufgab', 'Julius Wellhausen sitzt 1882 an seinem Schreibtisch in Greifswald und verfasst seinen Rücktritt. Er ist Theologieprofessor und hat gerade die Bibel wissenschaftlich zerlegt. Seine These: Die ersten fünf Bücher Mose stammen nicht von Moses, sondern wurden Jahrhunderte später aus verschiedenen Quellen zusammengestückelt. Das macht ihn berühmt in der Forschung und unmöglich im Amt. Denn seine Aufgabe wäre es, künftige Pfarrer auszubilden. Stattdessen nimmt er ihnen den Glauben an die wörtliche Wahrheit der Heiligen Schrift. Wellhausen zieht die Konsequenz und gibt seine Professur auf. Er wechselt ins Fach Semitistik. Dort kann er forschen, ohne Seelsorger zu verderben. Ab 1892 lehrt er in Göttingen und wird zum einflussreichsten Bibelkritiker seiner Zeit. Heute gilt seine Quellenscheidung als Grundlage moderner Bibelwissenschaft. Sein Rücktritt war der Preis für die Wahrheit.', null, 'Julius Wellhausen', '[ Julius Wellhausen ]', 'Wikipedia: Julius Wellhausen', 'approved'),
    (v_fact, 'en', 'The theologian who dismantled the Bible and quit his professorship for it', 'Julius Wellhausen sits at his desk in Greifswald in 1882, writing his resignation. He holds a theology chair and has just torn the Bible apart scientifically. His thesis: the first five books of Moses weren''t written by Moses at all — they were stitched together centuries later from different sources. The discovery makes him famous in research circles and impossible in his post. His job is to train future pastors. Instead, he strips them of faith in the literal truth of Scripture. Wellhausen draws the conclusion and gives up his professorship. He switches to Semitic studies, where he can research without corrupting souls. From 1892 he teaches in Göttingen and becomes the most influential Bible critic of his age. Today his source theory underpins modern biblical scholarship. His resignation was the price of truth.', null, 'Julius Wellhausen', '[ Julius Wellhausen ]', 'Wikipedia: Julius Wellhausen', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Julius Wellhausen')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_062'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches Fach lehrte Wellhausen nach seinem Rücktritt aus der Theologie?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Wellhausen wechselte nach seinem Rücktritt von der Theologie in die Semitistik, wo er alte orientalische Sprachen und Kulturen erforschte.', array['Semitistik']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Das Fach beschäftigt sich mit den Sprachen und Kulturen des Nahen Ostens.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welcher Stadt reichte Wellhausen 1882 seinen Rücktritt als Theologieprofessor ein?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Wellhausen lehrte als Theologieprofessor in Greifswald, bevor er 1882 aus Gewissensgründen zurücktrat und ins Fach Semitistik wechselte.', array['Greifswald']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Stadt liegt im Norden Deutschlands an der Ostsee.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Der Name der Stadt könnte auf einer Informationstafel zu seinem Lebensweg stehen.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welche These über die ersten fünf Bücher der Bibel machte Wellhausen berühmt und zugleich als Theologieprofessor unmöglich?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Wellhausen wies nach, dass die ersten fünf Bücher Mose nicht von Moses selbst stammen, sondern aus verschiedenen Quellen zusammengesetzt wurden. Diese Quellenscheidung erschütterte das traditionelle Bibelverständnis.', array['Quellenscheidung']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Es geht um die Herkunft und Entstehung der biblischen Texte.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Der Fachbegriff bezeichnet die Aufteilung eines Textes in seine ursprünglichen Bestandteile.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Suche auf der Tafel nach einem Begriff, der mit ''Quelle'' zu tun hat.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.935887 51.530651)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Mathematiker, der sein eigenes Denkmal verhinderte', 'Carl Friedrich Gauß löste mit 19 Jahren ein 2000 Jahre altes Problem. Er bewies, dass sich ein regelmäßiges 17-Eck allein mit Zirkel und Lineal konstruieren lässt. Antike Gelehrte hatten das für unmöglich gehalten. Seine Entdeckung war so bedeutend, dass er auf seinem Grabstein ein 17-Eck eingravieren lassen wollte. Der Steinmetz lehnte ab. Die Konstruktion sei zu kompliziert und würde auf dem Stein wie ein Kreis aussehen. Als Göttingen ihm 1899 ein Denkmal setzte, weigerte sich Gauß auf besondere Weise. Er hatte zu Lebzeiten jede Porträtsitzung verweigert. Die Stadt musste auf eine alte, unscharfe Daguerreotypie zurückgreifen. Der Mann, dessen Vermessungstechniken Deutschland kartografierten und der die Normalverteilung entdeckte, entzog sich selbst der Vermessung. Das Denkmal steht heute dort, wo er täglich zur Sternwarte ging. Sein Gesicht ist eine Annäherung. Niemand weiß genau, wie er aussah.', null, 'Carl Friedrich Gauss', '[ Carl Friedrich Gauss ]', 'Wikipedia: Carl Friedrich Gauß, Konstruktion des 17-Ecks', 'approved'),
    (v_fact, 'en', 'The mathematician who sabotaged his own monument', 'Carl Friedrich Gauss cracked a 2,000-year-old problem at 19. He proved you could construct a regular 17-sided polygon using only compass and straightedge. Ancient scholars had thought it impossible. His breakthrough mattered so much he wanted a 17-gon engraved on his tombstone. The stonemason refused. Too fiddly, he said — it would just look like a circle on the stone. When Göttingen erected his monument in 1899, Gauss resisted in his own way. He had refused every portrait sitting while alive. The city had to work from one blurry old daguerreotype. The man whose surveying techniques mapped Germany and who discovered the bell curve dodged measurement himself. The monument stands where he walked daily to the observatory. His face is guesswork. Nobody knows exactly what he looked like.', null, 'Carl Friedrich Gauss', '[ Carl Friedrich Gauss ]', 'Wikipedia: Carl Friedrich Gauß, Konstruktion des 17-Ecks', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Carl Friedrich Gauß, Konstruktion des 17-Ecks')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_066'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches geometrische Symbol siehst du auf dem Denkmal-Sockel?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Auf dem Sockel des Gauß-Denkmals ist ein Kreis zu sehen, der die Erde symbolisiert. Das 17-Eck, das Gauß auf seinem Grabstein wollte, hätte der Steinmetz nicht umsetzen können.', array['Kreis']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau dir die Reliefs am unteren Teil des Denkmals genau an.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches Instrument hält die Figur in der Hand?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Gauß hält ein geodätisches Messinstrument, mit dem er Landvermessungen durchführte. Seine Vermessungstechniken ermöglichten präzise Karten des Königreichs Hannover.', array['Messinstrument']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Betrachte die rechte Hand der Statue genau.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Das Gerät erinnert an einen Kompass, diente aber der Landvermessung.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welche Himmelsrichtung blickt die Statue?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Statue blickt nach Norden, in Richtung der alten Sternwarte, wo Gauß über 40 Jahre als Direktor arbeitete. Der Weg vom Denkmal zur Sternwarte war sein täglicher Arbeitsweg.', array['Norden']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Stell dich direkt vor das Denkmal und folge seinem Blick.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Die Statue zeigt in Richtung eines Gebäudes, das mit Gauß'' Arbeit als Astronom verbunden war.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Nutze eine Kompass-App auf deinem Handy, um die Blickrichtung zu bestimmen.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.957118 51.536275)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Historiker, der Hitlers Tischgespräche protokollierte', 'Percy Ernst Schramm stand 1943 vor einem moralischen Dilemma: Als Offizier im Führerhauptquartier protokollierte er täglich Hitlers Monologe am Mittagstisch. Der renommierte Mediävist, Professor in Göttingen, dokumentierte gewissenhaft die Vernichtungsbefehle und Rassentheorien des Diktators. Nach 1945 übergab er seine Aufzeichnungen den Alliierten und veröffentlichte sie als historische Quelle. Kollegen warfen ihm Opportunismus vor: Wie konnte ein gebildeter Historiker so nah am Massenmörder arbeiten? Schramm verteidigte sich: Er habe als Chronist gehandelt, nicht als Nazi. Seine ''Führerprotokolle'' sind bis heute zentrale Primärquellen für Hitlers Denken. Doch die Frage bleibt: Kann man das Böse neutral dokumentieren, ohne sich mitschuldig zu machen? Schramm lehrte bis 1963 weiter in Göttingen, als wäre nichts gewesen.', null, 'Percy Ernst Schramm', '[ Percy Ernst Schramm ]', 'Wikipedia: Percy Ernst Schramm', 'approved'),
    (v_fact, 'en', 'The historian who recorded Hitler''s table talk', 'Percy Ernst Schramm faced a moral trap in 1943. As an officer at Hitler''s headquarters, he took notes daily while the Führer monologued over lunch. This renowned medievalist, a Göttingen professor, documented extermination orders and race theories with care. After 1945 he handed his records to the Allies and published them as historical sources. Colleagues called him an opportunist: how could an educated historian work so close to a mass murderer? Schramm defended himself — he''d acted as a chronicler, not a Nazi. His ''Führer protocols'' remain key primary sources for Hitler''s thinking. But the question haunts: can you document evil neutrally without becoming complicit? Schramm taught at Göttingen until 1963, as if nothing had happened.', null, 'Percy Ernst Schramm', '[ Percy Ernst Schramm ]', 'Wikipedia: Percy Ernst Schramm', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Percy Ernst Schramm')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_067'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welcher Vorname steht vor ''Ernst'' auf der Gedenktafel?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Auf der Tafel steht sein vollständiger Name ''Percy Ernst Schramm''. Der erste Vorname lautet Percy, ein ungewöhnlicher Name für einen deutschen Historiker.', array['Percy']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Gedenktafel ist an der Hauswand angebracht. Lies den ersten Namen in der oberen Zeile.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welchem Fachgebiet war Schramm Professor, bevor er ins Führerhauptquartier kam?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Schramm war Mediävist, also Experte für mittelalterliche Geschichte. Diese Spezialisierung macht seine spätere Rolle als Hitlers Protokollant noch widersprüchlicher: Ein Kenner der Kaiserzeit dokumentiert die NS-Diktatur.', array['Mittelalterliche Geschichte']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Tafel nennt seine wissenschaftliche Disziplin. Es geht um eine historische Epoche.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Suche nach einem Hinweis auf seine Forschung vor 1933. Das Fachgebiet umfasst die Zeit zwischen Antike und Neuzeit.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Jahre nach Kriegsende lehrte Schramm noch an der Universität?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Schramm kehrte nach 1945 an die Universität Göttingen zurück und lehrte bis 1963. Das sind 18 Jahre, in denen er seine akademische Karriere fortsetzte, ohne wirklich mit seiner NS-Vergangenheit zu brechen. Die Kontinuität deutscher Eliten nach 1945 zeigt sich hier exemplarisch.', array['18 Jahre']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Gedenktafel nennt möglicherweise seine Lebensdaten oder die Dauer seiner Göttinger Professur.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Kriegsende war 1945. Wenn die Tafel sein Todesjahr oder das Ende seiner Lehrtätigkeit nennt, kannst du rechnen.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Schramm starb 1970, lehrte aber bis 1963. Die Differenz zu 1945 ergibt die gesuchte Zahl.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.952663 51.536623)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Theologe, der im KZ die Kirche gegen Hitler verteidigte', 'An der Hauswand Kreuzbergring 34a erinnert eine schlichte Bronzetafel an Dietrich Bonhoeffer. Der evangelische Theologe lebte hier während seiner Göttinger Studienzeit 1923. Bonhoeffer kehrte später als Professor nach Deutschland zurück, obwohl er in New York in Sicherheit gewesen wäre. Er schloss sich dem Widerstand gegen Hitler an und gründete die Bekennende Kirche, die sich gegen die Gleichschaltung der Protestanten wehrte. Die Gestapo verhaftete ihn 1943. Im KZ Flossenbürg hielt er noch am Morgen des 9. April 1945 einen Gottesdienst für Mithäftlinge. Zwei Stunden später wurde er auf persönlichen Befehl Hitlers gehängt, drei Wochen vor der Befreiung des Lagers. Seine letzten Worte an einen britischen Offizier: Das ist das Ende, für mich der Beginn des Lebens. Die Tafel in Göttingen wurde erst 1988 angebracht, über vier Jahrzehnte nach seinem Tod.', null, 'Dietrich Bonhoeffer', '[ Dietrich Bonhoeffer ]', 'Wikipedia: Dietrich Bonhoeffer', 'approved'),
    (v_fact, 'en', 'The theologian who defied Hitler from a concentration camp', 'A plain bronze plaque at Kreuzbergring 34a marks where Dietrich Bonhoeffer lived during his 1923 studies in Göttingen. The Protestant theologian later returned from safety in New York to fight the regime. He co-founded the Confessing Church, which resisted Nazi control of German Protestants. The Gestapo arrested him in 1943. On the morning of 9 April 1945, he held a service for fellow prisoners at Flossenbürg concentration camp. Two hours later he was hanged on Hitler''s personal order, three weeks before the camp''s liberation. His last words to a British officer: This is the end — for me, the beginning of life. Göttingen waited until 1988 to mount the plaque, over four decades after his death.', null, 'Dietrich Bonhoeffer', '[ Dietrich Bonhoeffer ]', 'Wikipedia: Dietrich Bonhoeffer', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Dietrich Bonhoeffer')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_071'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches Material hat die Gedenktafel an der Hauswand?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Gedenktafel an der Hauswand des Kreuzbergring 34a besteht aus Bronze, einem Material, das oft für Gedenktafeln verwendet wird, da es witterungsbeständig ist.', array['Bronze']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau dir die Farbe und Oberfläche der Tafel genau an.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welchem Jahr wurde die Gedenktafel angebracht?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Gedenktafel wurde 1988 angebracht, mehr als vier Jahrzehnte nach Bonhoeffers Hinrichtung 1945. Diese späte Ehrung zeigt, wie lange es dauerte, bis die Stadt seinem Andenken einen öffentlichen Platz einräumte.', array['1988']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Jahreszahl steht auf der Tafel selbst.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Suche nach einer vierstelligen Zahl am unteren Rand der Inschrift.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welche kirchliche Bewegung gründete Bonhoeffer gegen die Gleichschaltung?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Bonhoeffer war Mitbegründer der Bekennenden Kirche, die sich gegen die Vereinnahmung der evangelischen Kirche durch die Nationalsozialisten wehrte. Diese Widerstandsbewegung innerhalb des Protestantismus bezahlte er mit seinem Leben.', array['Bekennende Kirche']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Der Name dieser Bewegung könnte auf der Tafel erwähnt sein.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Es geht um eine kirchliche Organisation, die sich zum christlichen Glauben bekannte.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Der Name besteht aus zwei Wörtern, das zweite ist Kirche.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.955902 51.537454)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Nobelpreisträger, der seine eigene Entdeckung fürchtete', 'Otto Hahn spaltete 1938 in Berlin erstmals ein Uran-Atom. Die Entdeckung machte ihn weltberühmt und brachte ihm 1944 den Nobelpreis für Chemie. Doch den Rest seines Lebens kämpfte er gegen die Folgen seiner Forschung. Als die USA 1945 Atombomben auf Hiroshima und Nagasaki warfen, erlitt Hahn einen Nervenzusammenbruch. Er fühlte sich mitverantwortlich für den Tod hunderttausender Menschen. In Göttingen wurde er 1946 erster Präsident der wiedergegründeten Max-Planck-Gesellschaft. Von hier aus organisierte er den Widerstand deutscher Atomforscher gegen die Atombewaffnung der Bundeswehr. 1957 unterzeichneten 18 Nobelpreisträger die Göttinger Erklärung gegen Atomwaffen. Hahn verbrachte seine letzten Jahre in der Stadt und starb 1968 bei einem Sturz. Sein Grab liegt auf dem Stadtfriedhof. Die Gedenktafel am Wilhelmsplatz erinnert an den Mann, der das Atom bezwang und ein Leben lang bereute, was daraus wurde.', null, 'Otto Hahn', '[ Otto Hahn ]', 'Wikipedia: Otto Hahn', 'approved'),
    (v_fact, 'en', 'The Nobel laureate who feared his own discovery', 'Otto Hahn split a uranium atom in Berlin in 1938. The discovery made him world-famous and won him the 1944 Nobel Prize in Chemistry. But he spent the rest of his life fighting the consequences of his research. When the US dropped atomic bombs on Hiroshima and Nagasaki in 1945, Hahn suffered a nervous breakdown. He felt responsible for the deaths of hundreds of thousands. Göttingen made him first president of the refounded Max Planck Society in 1946. From here he organized German atomic scientists'' resistance to arming the Bundeswehr with nuclear weapons. In 1957, eighteen Nobel laureates signed the Göttingen Declaration against atomic weapons. Hahn spent his final years in the city and died in a fall in 1968. His grave lies in the municipal cemetery. The plaque at Wilhelmsplatz remembers the man who conquered the atom and spent a lifetime regretting what became of it.', null, 'Otto Hahn', '[ Otto Hahn ]', 'Wikipedia: Otto Hahn', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Otto Hahn')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_073'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches chemische Element steht auf der Gedenktafel für Otto Hahn?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Auf der Tafel ist das Element Uran genannt, dessen Atomkern Hahn 1938 erstmals spaltete und damit die Kernspaltung entdeckte.', array['Uran']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau dir die Inschrift genau an. Es geht um das Element, das gespalten wurde.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welcher Stadt gelang Otto Hahn 1938 die Kernspaltung?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Kernspaltung des Urans gelang Hahn 1938 in Berlin, nicht in Göttingen. Erst nach dem Krieg kam er als Präsident der Max-Planck-Gesellschaft hierher.', array['Berlin']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Antwort steht auf der Gedenktafel.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Es ist nicht Göttingen, sondern die damalige Reichshauptstadt.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Wie viele Wissenschaftler unterzeichneten 1957 die Göttinger Erklärung gegen Atomwaffen?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', '18 deutsche Atomforscher, darunter mehrere Nobelpreisträger, unterzeichneten 1957 die Göttinger Erklärung. Sie wehrten sich damit gegen Pläne, die Bundeswehr atomar zu bewaffnen.', array['18']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Zahl könnte auf der Gedenktafel stehen.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Es waren mehr als zehn, aber weniger als zwanzig Wissenschaftler.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Die genaue Anzahl der Unterzeichner war eine gerade Zahl zwischen 15 und 20.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'hist', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.926390 51.534200)'::extensions.geography, 2, 'editorial', 'de', array['#2C1810', '#0E0A06']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Die Walrosse, die zweimal starben', 'Im Zoologischen Museum liegen zwei präparierte Walrosse, deren Tod 1891 eine Sensation war. Die beiden Tiere waren Teil einer arktischen Expedition und starben auf der Rückreise nach Deutschland. Ihre Körper wurden sofort konserviert und nach Göttingen gebracht, wo sie aufwendig präpariert wurden. Doch 1945 traf eine Brandbombe das Museumsgebäude und setzte die gesamte Sammlung in Flammen. Die meisten Exponate verbrannten vollständig. Die beiden Walrosse überlebten stark beschädigt, ihre Haut war verkohlt, ihre Stoßzähne gesplittert. Statt sie zu entsorgen, beschloss man eine beispiellose Restaurierung. Über Jahre hinweg wurden die verkohlten Häute gereinigt, neue Stoßzähne angefertigt, die Körper neu modelliert. Heute stehen die Walrosse wieder im Museum, Zeugen zweier Katastrophen: ihrer eigenen und der des Zweiten Weltkriegs. Die schwarzen Brandspuren auf ihrer Haut wurden bewusst belassen.', null, 'Zoologisches Museum Göttingen', '[ Zoologisches Museum Göttingen ]', 'Wikipedia: Zoologisches Museum der Universität Göttingen', 'approved'),
    (v_fact, 'en', 'The walruses that died twice', 'Two mounted walruses lie in the Zoological Museum, survivors of a double death. The pair died in 1891 on the voyage home from an Arctic expedition. Their bodies were rushed to Göttingen and mounted with care. Then 1945 brought an incendiary bomb. The museum erupted in flames. Most specimens burned to ash. The walruses survived, charred and split—skin blackened, tusks shattered. Instead of scrapping them, curators launched an unprecedented restoration. Over years they cleaned the scorched hides, carved new tusks, rebuilt the bodies. The walruses stand in the museum again, witnesses to two catastrophes: their own and the Second World War''s. The black burn marks on their skin were left untouched.', null, 'Zoologisches Museum Göttingen', '[ Zoologisches Museum Göttingen ]', 'Wikipedia: Zoologisches Museum der Universität Göttingen', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Zoologisches Museum der Universität Göttingen')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_075'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welche großen Meeressäuger stehen prominent im Museum?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Zwei präparierte Walrosse, die sowohl ihre arktische Expedition als auch den Bombenbrand von 1945 überdauert haben.', array['Walrosse']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau dich nach den größten Exponaten um. Sie haben charakteristische Stoßzähne.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'vor-ort', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Was wurde an den Walrossen nach dem Brand bewusst nicht entfernt?

→ schauen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die schwarzen Brandspuren auf der Haut wurden als historisches Zeugnis der Zerstörung von 1945 bewusst belassen.', array['Brandspuren']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Betrachte die Haut der Walrosse genau. Sie ist nicht einheitlich gefärbt.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Die dunklen Stellen erzählen von einem dramatischen Ereignis im Jahr 1945.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welchem Jahr starben die Walrosse zum ersten Mal?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Walrosse starben 1891 auf der Rückreise von einer arktischen Expedition und wurden nach Göttingen gebracht.', array['1891']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Suche nach einer Beschreibungstafel bei den Walrossen.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Das Jahr liegt im späten 19. Jahrhundert, in der Hochzeit der Polarexpeditionen.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Die Jahreszahl ist auf der Infotafel zum Exponat vermerkt.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.928717 51.534363)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Anatom, dessen verspottete Theorie Millionen Leben rettete', 'Friedrich Gustav Jacob Henle war ein brillanter Beobachter winzigster Strukturen. 1840 veröffentlichte er eine revolutionäre These: Krankheiten werden durch lebende Organismen übertragen, nicht durch giftige Ausdünstungen. Seine Kollegen verlachten ihn. Niemand konnte diese mikroskopisch kleinen Wesen sehen, niemand glaubte an ihre Existenz. Henle blieb standhaft und forschte weiter. Er benannte die Henle-Schleife in der Niere nach sich selbst, beschrieb präzise den Aufbau von Muskeln, Haaren und Knorpel. Doch seine Keim-Theorie wurde erst 36 Jahre später von Robert Koch bewiesen. Bis dahin hatte man den Göttinger Professor für einen Fantasten gehalten. Als Koch 1876 den Milzbrand-Erreger isolierte, war Henles Name plötzlich in aller Munde. Seine Theorie wurde zur Grundlage der modernen Bakteriologie. Ohne Henles hartnäckige Vision gäbe es keine Desinfektion, keine Sterilisation, keine gezielte Bekämpfung von Infektionen. Millionen Menschen verdanken ihm ihr Leben, obwohl sein Name heute kaum noch bekannt ist.', null, 'Friedrich Gustav Jacob Henle', '[ Friedrich Gustav Jacob Henle ]', 'Wikipedia: Friedrich Gustav Jacob Henle', 'approved'),
    (v_fact, 'en', 'The anatomist whose mocked theory saved millions', 'Friedrich Gustav Jacob Henle could see what others couldn''t. The 1840 thesis: diseases spread through living organisms, not poisonous vapours. His colleagues laughed. Nobody could see these microscopic creatures, nobody believed they existed. Henle kept working. He mapped the loop in the kidney that bears his name, described muscles, hair and cartilage with precision. But his germ theory sat unproven for 36 years. Göttingen''s professors thought him a fantasist. Then Robert Koch isolated the anthrax pathogen in 1876, and Henle''s name was suddenly everywhere. His theory became the foundation of modern bacteriology. Without Henle''s stubborn vision, we''d have no disinfection, no sterilisation, no targeted fight against infection. Millions owe him their lives, though his name has faded.', null, 'Friedrich Gustav Jacob Henle', '[ Friedrich Gustav Jacob Henle ]', 'Wikipedia: Friedrich Gustav Jacob Henle', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Friedrich Gustav Jacob Henle')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_078'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Lies die Inschrift auf dem Gedenkstein. Welchen akademischen Titel trug Henle?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Henle war Professor der Anatomie an der Universität Göttingen. Auf dem Gedenkstein steht sein voller Titel als Würdigung seiner jahrzehntelangen Lehrarbeit.', array['Professor']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Schau direkt unter seinem Namen auf der Tafel.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'mittel', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welches winzige Organ im menschlichen Körper trägt Henles Namen bis heute?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Henle-Schleife ist ein haarnadelförmiger Teil des Nephrons in der Niere. Henle beschrieb diese Struktur 1862 so präzise, dass sie nach ihm benannt wurde. Sie ist entscheidend für die Konzentration des Urins.', array['Henle-Schleife']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Es ist eine Struktur in der Niere.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Der Name kombiniert seinen Nachnamen mit einer gebogenen Form.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Lies die Lebensdaten auf dem Stein. In welchem Jahrzehnt starb Henle?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Henle starb 1885 in Göttingen, neun Jahre nachdem Robert Koch seine Keim-Theorie bestätigt hatte. Er erlebte noch die späte Anerkennung seiner visionären Ideen.', array['1880er']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die zweite Jahreszahl auf dem Stein gibt Auskunft.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Es war das vorletzte Jahrzehnt des 19. Jahrhunderts.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Koch bewies die Theorie 1876, Henle starb wenige Jahre danach.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;
do $seed$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, zone_id, location, quality_score, origin, default_language, hero_colors)
  values ((select id from app.cities where slug = 'goettingen'), 'pers', (select id from app.city_zones where city_id = (select id from app.cities where slug = 'goettingen') and code = 1), 'SRID=4326;POINT(9.929546 51.535568)'::extensions.geography, 2, 'editorial', 'de', array['#14071A', '#08041A']::text[])
  returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, body_extra, place, caption, source_display, translation_status) values
    (v_fact, 'de', 'Der Professor, der dem König ins Gesicht widersprach', 'Georg Heinrich August Ewald war Orientalist und Theologe an der Universität Göttingen. Als König Ernst August von Hannover 1837 die liberale Verfassung aufheben wollte, unterschrieb Ewald den Protest der Göttinger Sieben. Seine Begründung war messerscharf: Ein Eid auf die Verfassung gelte für immer, nicht nur solange es dem Herrscher passe. Der König entließ ihn fristlos und verwies ihn des Landes. Ewald ging nach Tübingen, kehrte später nach Göttingen zurück. 1867 verweigerte er erneut den Treueeid, diesmal gegenüber Preußen nach der Annexion Hannovers. Wieder wurde er entlassen. Ewald blieb stur: Prinzipien waren ihm wichtiger als Gehalt oder Karriere. Er starb 1875 in Göttingen. Eine Gedenktafel an der Paulinerkirche erinnert an den Mann, der zweimal seine Professur verlor, weil er nicht schweigen wollte.', null, 'Georg Heinrich August Ewald', '[ Georg Heinrich August Ewald ]', 'Wikipedia: Georg Heinrich August Ewald', 'approved'),
    (v_fact, 'en', 'The professor who defied the king to his face', 'Georg Heinrich August Ewald taught Oriental studies and theology at Göttingen University. When King Ernst August of Hanover tried to scrap the liberal constitution in 1837, Ewald signed the Göttingen Seven protest. His reasoning cut like a blade: an oath to the constitution binds forever, not just while it suits the ruler. The king sacked him on the spot and banished him from the kingdom. Ewald moved to Tübingen, later returned to Göttingen. In 1867 he refused the loyalty oath again, this time to Prussia after Hanover''s annexation. Again he lost his post. Ewald stayed stubborn: principles mattered more than salary or career. He died in Göttingen in 1875. A plaque on the Paulinerkirche marks the man who lost his professorship twice because he wouldn''t keep quiet.', null, 'Georg Heinrich August Ewald', '[ Georg Heinrich August Ewald ]', 'Wikipedia: Georg Heinrich August Ewald', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values
    (v_fact, 1, 'Wikipedia: Georg Heinrich August Ewald')
  ;
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '00000000-0000-4000-8000-00000000f4c7', jsonb_build_object('source', 'legacy', 'nr', 'GOE_080'));
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'leicht', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Welcher der Göttinger Sieben wird auf der Gedenktafel namentlich genannt?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Georg Heinrich August Ewald wird auf der Tafel als einer der Göttinger Sieben genannt, die 1837 gegen die Aufhebung der Verfassung protestierten.', array['Ewald']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Tafel an der Außenwand der Paulinerkirche listet die Namen auf.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty, gps_radius_m) values (v_puzzle, 1, 'inschrift', 'text', 'schwer', 150) returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'In welchem Jahr protestierten die Göttinger Sieben laut Tafel gegen die Verfassungsaufhebung?

→ ablesen');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, explanation, accepted_texts) values (v_version, 'de', 'Die Jahreszahl 1837 ist auf der Gedenktafel eingraviert. In diesem Jahr protestierten die sieben Professoren gegen König Ernst August und verloren ihre Ämter.', array['1837']::text[]);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 1, 'Die Antwort steht als vierstellige Zahl auf der Tafel.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 2, 'Suche nach einer Jahreszahl im 19. Jahrhundert.');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, 'de', 3, 'Die Zahl beginnt mit 18.');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
end
$seed$;

commit;
