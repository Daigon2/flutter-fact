/// Was alle Abschnitte des Serververtrags teilen (P113).
library;

import 'dart:math';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';

import 'device.dart';
import 'local_stack.dart';

/// Eine Lösung aus `private.puzzle_solutions`, die kein Konto sehen darf.
typedef Solution = ({
  String versionId,
  String language,
  String kind,
  String answer,
  int hints,
});

/// Der Stand eines Laufs.
///
/// Der Lauf räumt nicht auf: Belege, Journale und erschienene Inhalte sind auf
/// dem Server unveränderlich. Stattdessen tragen Konten und Inhalte das Kürzel
/// [run], damit ein zweiter Lauf auf derselben Datenbank dem ersten nicht in
/// die Quere kommt. Zurück auf null geht es mit `supabase db reset`.
class World {
  World._(this.stack, this.run);

  /// Verbindet sich, legt die Redaktion an und liest den Seed.
  static Future<World> open() async {
    final LocalStack stack = await LocalStack.open();
    final Random random = Random.secure();
    // Buchstaben, aus denen die Namenssperre kein Wort bildet.
    final String run = List<String>.generate(
      10,
      (_) => 'qxzj'[random.nextInt(4)],
    ).join();
    final World world = World._(stack, run);
    world.editor = await world.person('herausgeber');
    world.solutions = <Solution>[
      for (final Map<String, Object?> row in await stack.sql('''
with editor as (
  insert into private.user_roles (user_id, role, granted_by)
  values ('${world.editor.id}', 'editor', '${world.editor.id}')
)
select v.id, s.language_code, v.evaluation_type as kind,
  coalesce(s.correct_choice_id, s.accepted_texts[1], s.expected_number::text) as answer,
  (select count(*)::int from private.puzzle_hints h
    where h.puzzle_version_id = v.id and h.language_code = s.language_code) as hints
from app.puzzle_versions v
join private.puzzle_solutions s on s.puzzle_version_id = v.id
where v.state = 'published' order by v.id, s.language_code'''))
        (
          versionId: row['id']! as String,
          language: row['language_code']! as String,
          kind: row['kind']! as String,
          answer: row['answer']! as String,
          hints: (row['hints']! as num).toInt(),
        ),
    ];
    final List<City> cities = await world.guest.cities.fetchCities();
    world.city = cities.singleWhere((City city) => city.slug == citySlug);
    world.facts = (await world.guest.facts.fetchFacts()).facts
        .where((Fact fact) => !fact.isUserCreated)
        .toList();
    return world;
  }

  /// Die Stadt aus `supabase/seed.sql`, deren Fakten veröffentlicht sind.
  static const String citySlug = 'goettingen';

  /// Die lokale Supabase.
  final LocalStack stack;

  /// Das Kürzel dieses Laufs.
  final String run;

  /// Ein Handy ohne Konto.
  late final Device guest = Device(stack);

  /// Das Konto mit der Rolle `editor`. Die Rolle gibt es nur hier.
  late final Device editor;

  /// Die Lösungen aller veröffentlichten Rätsel.
  late final List<Solution> solutions;

  /// Die Stadt [citySlug].
  late final City city;

  /// Die redaktionellen Fakten aus dem Seed.
  late final List<Fact> facts;

  /// Die Adresse eines Kontos in diesem Lauf.
  String emailOf(String name) => 'p113-$run-$name@test.local';

  /// Der Benutzername dazu, höchstens 24 Zeichen.
  String usernameOf(String name) => '${name}_$run';

  /// Ein neues Konto auf einem eigenen Handy.
  Future<Device> person(String name) async {
    final Device device = Device(stack);
    await device.register(
      email: emailOf(name),
      // Bei jedem Konto ein neues, das nirgends steht.
      password: newOperationId(),
      username: usernameOf(name),
    );
    return device;
  }
}
