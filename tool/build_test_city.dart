// Baut `supabase/teststadt/laden.sql` aus dem Göttinger Teil von
// `supabase/seed.sql` (P45, `docs/rebuild/p45-teststadt.md`).
//
// Aufruf:
//   dart run tool/build_test_city.dart           schreibt die Datei
//   dart run tool/build_test_city.dart --check   Exit 1, wenn sie veraltet ist
//
// Führt nichts aus und kennt keine Datenbank. Der Seed selbst darf nicht in die
// Produktion: er legt ein Redaktionskonto mit fester Kennung an, schreibt unter
// dem Namen der echten Stadt und verdoppelt beim zweiten Lauf jeden Fakt.
import 'dart:io';

/// Die Quelle.
const String seedPath = 'supabase/seed.sql';

/// Das erzeugte Ladeskript.
const String loadPath = 'supabase/teststadt/laden.sql';

/// Das Gegenstück, von Hand geschrieben.
const String removePath = 'supabase/teststadt/entfernen.sql';

const String _cityLookup =
    "(select id from app.cities where slug = 'goettingen')";
const String _editorId = "'00000000-0000-4000-8000-00000000f4c7'";

/// Das vollständige Ladeskript zum [seed].
String renderLoadScript(String seed) {
  final String text = seed.replaceAll('\r\n', '\n');
  final int start = text.indexOf('\n-- Göttingen:');
  if (start < 0) {
    throw StateError('Im Seed fehlt der Abschnitt Göttingen.');
  }
  final String section = text.substring(start);
  final List<RegExpMatch> blocks = RegExp(
    r'\n-- (GOE_\d+)\ndo \$seed\$\ndeclare [^\n]+\nbegin\n(.*?)\nend\n\$seed\$;',
    dotAll: true,
  ).allMatches(section).toList();
  if (blocks.length != 10) {
    throw StateError('Erwartet zehn Fakten, gefunden ${blocks.length}.');
  }

  final Set<String> categories = <String>{
    for (final RegExpMatch block in blocks)
      RegExp(
        "values \\(${RegExp.escape(_cityLookup)}, '([a-z_]+)'",
      ).firstMatch(block.group(2)!)!.group(1)!,
  };
  final StringBuffer facts = StringBuffer();
  int puzzles = 0;
  for (final RegExpMatch block in blocks) {
    final String number = block.group(1)!;
    final (String sql, int count) = _fact(number, block.group(2)!);
    puzzles += count;
    facts.write(sql);
  }
  return _template
      .replaceFirst('@@KATEGORIEN@@', _categories(text, categories))
      .replaceFirst('@@FAKTEN@@', facts.toString().trimRight())
      .replaceAll('@@ANZAHL_FAKTEN@@', '${blocks.length}')
      .replaceAll('@@ANZAHL_RAETSEL@@', '$puzzles');
}

/// Ein Fakt mit seinen zweisprachigen Rätseln, und wie viele es sind.
(String, int) _fact(String number, String body) {
  const String puzzleStart = '  insert into app.puzzles (fact_id)';
  final List<String> parts = body.split(puzzleStart);
  final List<String> published = <String>[
    for (final String part in parts.skip(1))
      if (part.contains("set state = 'published'")) '$puzzleStart$part',
  ];
  final String fact = _once(
    _once(
      parts.first,
      '  returning id into v_fact;\n',
      '  returning id into v_fact;\n'
          '  insert into app.fact_external_ids (source_system, external_id, '
          "fact_id) values ('fact_teststadt', '$number', v_fact);\n",
    ),
    _editorId,
    'v_publisher',
  ).replaceFirst("'source', 'legacy'", "'source', 'teststadt'");
  final String sql = '$fact${published.join()}'.replaceAll(
    _cityLookup,
    'v_city',
  );
  if (sql.contains('ANTWORT')) {
    throw StateError('$number: im Fragetext steht die Lösung (E-101).');
  }
  final String rest = sql.trimRight();
  return (
    '-- $number\n'
        'if not exists (select 1 from app.fact_external_ids where '
        "source_system = 'fact_teststadt' and external_id = '$number') then\n"
        '$rest\n'
        '  v_neu := v_neu + 1;\n'
        'end if;\n',
    published.length,
  );
}

/// Nur die gebrauchten Kategorien, und nur wenn es sie noch nicht gibt. Eine
/// vorhandene bekommt auch keinen fehlenden Text dazu: sie gehört schon
/// jemandem.
String _categories(String seed, Set<String> ids) {
  final StringBuffer out = StringBuffer();
  for (final String id in ids.toList()..sort()) {
    final List<String> lines = <String>[
      for (final String line in seed.split('\n'))
        if (line.startsWith('insert into app.categor') &&
            line.contains("values ('$id', "))
          line.replaceFirst(' on conflict do nothing', ''),
    ];
    if (lines.length != 2) {
      throw StateError('Kategorie $id steht nicht wie erwartet im Seed.');
    }
    out
      ..writeln(
        "if not exists (select 1 from app.categories where id = '$id') "
        'then',
      )
      ..writeln('  ${lines.join('\n  ')}')
      ..writeln('end if;');
  }
  return out.toString().trimRight();
}

String _once(String text, String from, String to) {
  if (from.allMatches(text).length != 1) {
    throw StateError('Der Seed sieht anders aus als erwartet: $from');
  }
  return text.replaceFirst(from, to);
}

const String _template = r'''
-- TESTSTADT LADEN (P45). Erzeugt von tool/build_test_city.dart, nicht von Hand
-- bearbeiten. Anleitung Schritt für Schritt: docs/rebuild/p45-teststadt.md
--
-- NIE GEGEN DAS LIVE-PROJEKT (D12, Dairen am 21.12.2026). Läuft nur über
-- supabase/teststadt/pruefen.sh an einer lokalen oder Wegwerf-Datenbank, dort in
-- einer Transaktion, die am Ende zurückgenommen wird. Nie als Migration, nie aus
-- der App. Wer es woanders einsetzen will, braucht erst eine neue Entscheidung
-- von Dairen und Janek; die Anleitung für das echte Projekt nach E4 gilt nicht mehr.
-- Braucht die Migrationen aus Frage D2. Fehlt eine, bricht das Skript ab und
-- nennt sie.
--
-- Was es tut: legt die Stadt „Teststadt Göttingen“ an, mit @@ANZAHL_FAKTEN@@ Fakten und
-- @@ANZAHL_RAETSEL@@ Rätseln auf Deutsch und Englisch. Alles trägt den Kurznamen
-- teststadt-goettingen oder die Kennung fact_teststadt. Ein Konto legt es nicht
-- an, deshalb gibt es auch keines, mit dem sich jemand anmelden könnte.
--
-- Zweimal ausführen schadet nicht, beim zweiten Mal ist nichts zu tun. Das ganze
-- Skript ist eine Anweisung: geht etwas schief, ist nichts davon geschehen.
-- Rückweg: supabase/teststadt/entfernen.sql

do $teststadt$
declare
  v_city uuid; v_fact bigint; v_puzzle uuid; v_version uuid;
  v_neu integer := 0; v_zahl bigint; v_fehlt text; v_publisher uuid;
  -- Die Mitte von Göttingen.
  v_mitte extensions.geography := 'SRID=4326;POINT(9.939755 51.535106)';
begin
perform set_config('lock_timeout', '5s', true);
if current_user <> 'postgres' then
  raise exception 'Abbruch: bitte als Rolle postgres ausführen, nicht als %.', current_user;
end if;
-- Zwei gleichzeitige Läufe nacheinander.
perform pg_advisory_xact_lock(hashtextextended('fact.teststadt', 0));

-- Fehlt eine Migration? Geprüft wird, was sie anlegt, nicht ihr Eintrag in der
-- Liste: von Hand eingespielte Migrationen stehen dort unter anderer Nummer.
select string_agg(name, ', ' order by name) into v_fehlt from (values
  ('20261216090000_fact_text_hook', exists (select 1 from pg_attribute where attrelid = to_regclass('app.fact_texts') and attname = 'hook')),
  ('20261216100000_public_cities', to_regclass('public.cities') is not null),
  ('20261216110000_puzzle_answers', to_regprocedure('public.submit_puzzle_answer(uuid,text,text,uuid)') is not null),
  ('20261216130000_puzzle_hints', to_regclass('app.puzzle_hint_purchases') is not null),
  ('20261216140000_base_languages', to_regprocedure('private.app_languages()') is not null),
  ('20261216160000_read_access', to_regprocedure('public.get_my_puzzle_progress()') is not null),
  ('20261222090000_puzzle_reward_hints', to_regprocedure('private.puzzle_hints_used(uuid,uuid)') is not null),
  ('20261222160055_versioned_puzzle_hint_reward', to_regprocedure('private.puzzle_reward_coins(bigint,integer,bigint,bigint)') is not null)
) m(name, da) where not da;
if v_fehlt is null and not exists (select 1 from private.reward_config_commands where operation_id = '70000000-0000-4000-8000-000000000047') then
  v_fehlt := '20261216150000_puzzle_reward';
end if;
if v_fehlt is not null then
  raise exception 'Abbruch: diese Migrationen fehlen noch: %.', v_fehlt;
end if;

-- Eine Fassung nennt immer, wer sie veröffentlicht hat (P91: published_by
-- bleibt Pflicht). Das ist das älteste Konto mit aktiver Redaktionsrolle.
select user_id into v_publisher from private.user_roles
  where role in ('editor', 'admin') and revoked_at is null order by granted_at, user_id limit 1;
if v_publisher is null then
  raise exception 'Abbruch: es gibt kein Konto mit Redaktionsrolle, das als Herausgeber in den Fassungen stehen kann.';
end if;

-- Die Stadt -------------------------------------------------------------------
select id into v_city from app.cities where slug = 'teststadt-goettingen';
if v_city is null then
  -- Die App ordnet einen Standort der nächsten Stadt im Umkreis von 30 km zu.
  -- Neben einer echten Stadt stünde die Teststadt ihr im Weg.
  if exists (select 1 from app.cities c where c.status = 'live'
      and (c.slug = 'goettingen' or extensions.st_dwithin(c.center, v_mitte, 30000))) then
    raise exception 'Abbruch: dort gibt es schon eine echte Stadt (im Umkreis von 30 km).';
  end if;
  insert into app.cities (slug, country_code, timezone, center, status)
  values ('teststadt-goettingen', 'DE', 'Europe/Berlin', v_mitte, 'live') returning id into v_city;
  insert into app.city_texts (city_id, language_code, name)
  values (v_city, 'de', 'Teststadt Göttingen'), (v_city, 'en', 'Test City Göttingen');
  insert into app.city_zones (city_id, code) values (v_city, 1), (v_city, 2);
  -- An dieser Zeile erkennt das Entfernen-Skript die Stadt wieder.
  insert into private.audit_log (action, entity_type, entity_id, reason)
  values ('test_city_loaded', 'city', v_city::text, 'P45: Teststadt Göttingen');
elsif not exists (select 1 from private.audit_log where action = 'test_city_loaded' and entity_id = v_city::text) then
  raise exception 'Abbruch: die Stadt teststadt-goettingen gibt es schon, aber nicht aus diesem Skript.';
end if;

-- Kategorien, soweit sie fehlen. Sie sind kein Testinhalt, sondern die feste
-- Liste der App, und echter Inhalt darf sie sofort mitbenutzen.
@@KATEGORIEN@@

-- Fakten ------------------------------------------------------------------------
@@FAKTEN@@

-- Kontrolle ---------------------------------------------------------------------
select count(*) into v_zahl from app.facts f join app.fact_external_ids x on x.fact_id = f.id and x.source_system = 'fact_teststadt'
  where f.city_id = v_city and f.status = 'published';
if v_zahl <> @@ANZAHL_FAKTEN@@ then raise exception 'Abbruch: % statt @@ANZAHL_FAKTEN@@ Fakten veröffentlicht.', v_zahl; end if;
raise notice 'Teststadt: % Fakten neu geladen.', v_neu;
end
$teststadt$;

select t.name as stadt, c.status as stand,
  (select count(*) from app.facts f where f.city_id = c.id and f.status = 'published') as fakten,
  (select count(*) from app.puzzles p join app.facts f on f.id = p.fact_id where f.city_id = c.id and p.current_version_id is not null) as raetsel
from app.cities c join app.city_texts t on t.city_id = c.id and t.language_code = 'de'
where c.slug = 'teststadt-goettingen';
''';

void main(List<String> arguments) {
  final String script = renderLoadScript(File(seedPath).readAsStringSync());
  final File target = File(loadPath);
  if (arguments.contains('--check')) {
    final bool current =
        target.existsSync() &&
        target.readAsStringSync().replaceAll('\r\n', '\n') == script;
    stdout.writeln(
      current ? '$loadPath ist aktuell.' : '$loadPath ist veraltet.',
    );
    exitCode = current ? 0 : 1;
    return;
  }
  target.parent.createSync(recursive: true);
  target.writeAsStringSync(script);
  stdout.writeln('$loadPath geschrieben.');
}
