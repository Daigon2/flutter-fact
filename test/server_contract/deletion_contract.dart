import 'dart:convert';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SignOutScope;

import 'support/device.dart';
import 'support/world.dart';

/// Konto löschen (P79): die App über die Edge Function `delete-account`, bis
/// der Login weg ist.
///
/// Die Tests erzählen einen Ablauf und bauen aufeinander auf. Was in welcher
/// Tabelle passiert, prüft `99_konto_loeschen_weg.test.sql`.
void deletionContract(World Function() world) {
  /// Löscht ihr Konto. Zwei Handys, damit es auch ein altes Token gibt.
  late Device vera;
  late Device verasTablet;

  /// Bleibt und hat mit Vera zu tun.
  late Device walter;

  late String email;
  late String username;
  late String handle;
  late int factId;
  late String openSubmission;
  final String password = newOperationId();

  Future<SubmissionReceipt> tell(Device device, String title) async {
    final SubmissionReceipt saved = await device.submissions.save(
      device.id,
      submissionId: null,
      expectedVersion: 0,
      payload: jsonEncode(
        StoryDraft(
          title: title,
          body:
              'Im Hof stand bis 1931 eine Waage für ganze Fuhrwerke. '
              'Die Platte liegt noch, unter dem dritten Fenster von links.',
          languageCode: 'de',
          categoryId: 'hist',
          source: 'Stadtarchiv',
          place: const StoryPlace(latitude: 51.5342, longitude: 9.9358),
          showsAuthorName: true,
        ).payload(
          languageCode: 'de',
          cityId: world().city.id.value,
          canShowName: true,
          canNamePlace: true,
        ),
      ),
      operation: newOperationId(),
    );
    return device.submissions.submit(
      device.id,
      submissionId: saved.submissionId,
      expectedVersion: saved.version,
      operation: newOperationId(),
    );
  }

  Future<Fact?> seenBy(Device device) async =>
      (await device.facts.fetchFactById(FactId(factId))).facts.firstOrNull;

  Future<String> count(String query) async =>
      '${(await world().stack.sql('select count(*) as n from $query')).single['n']}';

  setUpAll(() async {
    email = world().emailOf('vera');
    username = world().usernameOf('vera');
    vera = Device(world().stack);
    await vera.register(email: email, password: password, username: username);
    verasTablet = Device(world().stack);
    await verasTablet.auth.signInWithPassword(email: email, password: password);
    walter = await world().person('walter');

    await vera.collect(world().facts.first);
    await vera.saved.setSaved(
      factId: world().facts.first.id.value,
      saved: true,
      operationId: newOperationId(),
    );
    final SubmissionReceipt sent = await tell(vera, 'Die Waage im Hof');
    final Map<String, Object?> approved = await world().editor.command(
      'approve_new_fact_submission',
      <String, Object?>{
        'p_id': sent.submissionId,
        'p_expected_version': sent.version,
        'p_quality_score': 2,
        'p_translations': <Object?>[
          <String, Object?>{
            'language_code': 'en',
            'title': 'The scales in the courtyard',
            'body': 'Whole carts were weighed here until 1931.',
          },
        ],
        'p_corrections': null,
        'p_reason': 'Belegt',
      },
    );
    factId = (approved['fact_id']! as num).toInt();
    openSubmission = (await tell(vera, 'Noch nicht gelesen')).submissionId;

    handle = (await vera.leaderboard.own(
      vera.id,
      filter: LeaderboardFilter.initial,
    ))!.handle;
    final RankedPlayer walters = (await (() async {
      await walter.collect((await seenBy(walter))!);
      return walter.leaderboard.own(
        walter.id,
        filter: LeaderboardFilter.initial,
      );
    })())!;
    await vera.moderation.block(PlayerTarget(walters.handle));
    await walter.moderation.report(
      PlayerTarget(handle),
      ReportReason.impersonation,
    );
  });

  test('der Server sagt, dass er Konten löschen kann', () async {
    expect(await vera.auth.canDeleteAccount(), isTrue);
  });

  test('ohne Anmeldung löscht niemand etwas', () async {
    await expectLater(
      world().guest.auth.deleteAccount(),
      throwsA(isA<AuthRequestRejected>()),
    );
  });

  group('Ein altes oder gestohlenes Token löscht nichts:', () {
    late Device olga;
    late Device stolen;
    late String olgasMail;
    String olgasPassword = newOperationId();

    setUpAll(() async {
      olgasMail = world().emailOf('olga');
      olga = Device(world().stack);
      await olga.register(
        email: olgasMail,
        password: olgasPassword,
        username: world().usernameOf('olga'),
      );
      stolen = Device(world().stack);
    });

    Future<void> steal() => stolen.auth.signInWithPassword(
      email: olgasMail,
      password: olgasPassword,
    );

    Future<void> expectRefused(Device device) async {
      await expectLater(
        device.auth.deleteAccount(),
        throwsA(
          isA<AuthRequestRejected>().having(
            (AuthRequestRejected failure) => failure.code,
            'code',
            'recent_sign_in_required',
          ),
        ),
      );
      expect(await device.auth.accountExists(), isTrue);
    }

    test('nach „überall abmelden“', () async {
      await steal();
      await olga.client.auth.signOut(scope: SignOutScope.global);
      await expectRefused(stolen);
    });

    test('nach einem neuen Passwort', () async {
      await steal();
      await olga.auth.signInWithPassword(
        email: olgasMail,
        password: olgasPassword,
      );
      olgasPassword = newOperationId();
      await olga.auth.updatePassword(olgasPassword);
      await expectRefused(stolen);
    });

    test('aus einer 200 Tage alten Sitzung, auch frisch verlängert', () async {
      await steal();
      await world().stack.sql(
        "with old as (update auth.sessions set created_at = now() - interval '200 days' "
        "where user_id = '${stolen.id}' returning id) select count(*) from old",
      );
      await expectRefused(stolen);
      await stolen.client.auth.refreshSession();
      await expectRefused(stolen);
    });

    test('nach der Anmeldung mit dem Passwort geht es', () async {
      expect(stolen.auth.signedInEmail(), olgasMail);
      await steal();
      expect(await stolen.auth.deleteAccount(), AccountDeletionOutcome.deleted);
    });
  });

  test('mit einer Rolle in der Redaktion geht es nicht', () async {
    await expectLater(
      world().editor.auth.deleteAccount(),
      throwsA(isA<AuthAccountHasRole>()),
    );
    expect(await world().editor.auth.accountExists(), isTrue);
  });

  test('vorher steht sie in der Rangliste und an ihrer Geschichte', () async {
    expect((await walter.leaderboard.card(handle))!.username, username);
    expect((await seenBy(walter))!.authorName, username);
  });

  test('von zwei Handys zugleich gelöscht, ist es einmal gelöscht', () async {
    final List<AccountDeletionOutcome> answers = await Future.wait(
      <Future<AccountDeletionOutcome>>[
        vera.auth.deleteAccount(),
        verasTablet.auth.deleteAccount(),
      ],
    );
    expect(answers, contains(AccountDeletionOutcome.deleted));
    expect(await count("auth.users where id = '${vera.id}'"), '0');
    expect(
      await count(
        "private.account_closures where user_id = '${vera.id}' "
        'and login_deleted_at is not null',
      ),
      '1',
    );
  });

  test('der Anmeldedienst behält weder Nummer noch Adresse', () async {
    // Eine Abfrage statt fünf: Jede startet die Supabase-CLI neu, und das
    // dauert unter Last länger als die Frist des Tests.
    final String where =
        "where t::text like '%${vera.id}%' or t::text ilike '%$email%'";
    final List<Map<String, Object?>> left = await world().stack.sql(
      <String>[
        for (final String table in <String>[
          'audit_log_entries',
          'flow_state',
          'sessions',
          'identities',
          'one_time_tokens',
        ])
          "select '$table' as place from auth.$table t $where",
      ].join(' union all '),
    );
    expect(left, isEmpty);
  });

  test('noch einmal gesagt, bleibt es gelöscht', () async {
    expect(await vera.auth.deleteAccount(), AccountDeletionOutcome.deleted);
  });

  test('das alte Token liest und schreibt nichts mehr', () async {
    expect(await verasTablet.auth.accountExists(), isFalse);
    expect(await verasTablet.saved.savedFactIds(vera.id), isEmpty);
    expect(await verasTablet.collection.collectedFactIds(vera.id), isEmpty);
    final Map<String, Future<Object?> Function()> attempts =
        <String, Future<Object?> Function()>{
          'sammeln': () => verasTablet.collect(world().facts[1]),
          'merken': () => verasTablet.saved.setSaved(
            factId: world().facts[1].id.value,
            saved: true,
            operationId: newOperationId(),
          ),
          'erzählen': () => tell(verasTablet, 'Zu spät'),
          'Name': () => verasTablet.auth.setUsername(
            userId: vera.id,
            username: world().usernameOf('spaet'),
          ),
          'melden': () => verasTablet.moderation.report(
            StoryTarget(factId),
            ReportReason.spam,
          ),
          'blockieren': () => verasTablet.moderation.block(StoryTarget(factId)),
          'Rätsel': () => verasTablet.puzzles.submitAnswer(
            versionId: world().solutions.first.versionId,
            languageCode: world().solutions.first.language,
            answer: world().solutions.first.answer,
            operationId: newOperationId(),
          ),
          'Kiosk': () => verasTablet.kiosk.equip(
            vera.id,
            slot: 'shirt',
            itemId: null,
            expectedVersion: 0,
          ),
          'Zeitzone': () => verasTablet.daily.setTimezone(
            zone: 'Europe/Berlin',
            expectedVersion: 0,
            operationId: newOperationId(),
          ),
        };
    for (final MapEntry(key: name, value: attempt) in attempts.entries) {
      await expectLater(attempt(), throwsA(isException), reason: name);
    }
    expect(
      await count("private.command_receipts where actor_id = '${vera.id}'"),
      '0',
    );
  });

  test('niemand kommt mit dem alten Zugang wieder hinein', () async {
    await expectLater(
      Device(
        world().stack,
      ).auth.signInWithPassword(email: email, password: password),
      throwsA(isA<AuthInvalidCredentials>()),
    );
    await expectLater(
      verasTablet.client.auth.refreshSession(),
      throwsA(isException),
    );
  });

  test('die Rangliste kennt sie nicht mehr, ihre Geschichte bleibt', () async {
    expect(await walter.leaderboard.card(handle), isNull);
    final List<RankedPlayer> top = await walter.leaderboard.top(
      filter: LeaderboardFilter.initial,
      limit: 100,
    );
    expect(top.map((RankedPlayer p) => p.username), isNot(contains(username)));
    for (final Device other in <Device>[walter, world().guest]) {
      final Fact fact = (await seenBy(other))!;
      expect(fact.contentFor('de').title, 'Die Waage im Hof');
      expect(fact.authorName, isNull);
      expect(fact.isUserCreated, isTrue);
    }
    // Walter behält, was er gesammelt hat.
    expect(await walter.collection.collectedFactIds(walter.id), <int>[factId]);
  });

  test('auf Wunsch geht auch die Geschichte, und wer sie hat, behält die '
      'Coins', () async {
    final Device xenia = await world().person('xenia');
    final SubmissionReceipt sent = await tell(xenia, 'Der Brunnen');
    final Map<String, Object?> approved = await world().editor.command(
      'approve_new_fact_submission',
      <String, Object?>{
        'p_id': sent.submissionId,
        'p_expected_version': sent.version,
        'p_quality_score': 2,
        'p_translations': <Object?>[
          <String, Object?>{
            'language_code': 'en',
            'title': 'The well',
            'body': 'Whole carts were weighed here until 1931.',
          },
        ],
        'p_corrections': null,
        'p_reason': 'Belegt',
      },
    );
    final int xeniasFact = (approved['fact_id']! as num).toInt();
    Future<Fact?> seen() async => (await walter.facts.fetchFactById(
      FactId(xeniasFact),
    )).facts.firstOrNull;
    await walter.collect((await seen())!);
    final int coins = (await walter.progress.read(walter.id)).coinBalance;

    expect(
      await xenia.auth.deleteAccount(removeStories: true),
      AccountDeletionOutcome.deleted,
    );

    expect(await seen(), isNull);
    expect(await count('app.fact_texts where fact_id = $xeniasFact'), '0');
    expect((await walter.progress.read(walter.id)).coinBalance, coins);
    expect(
      await walter.collection.collectedFactIds(walter.id),
      contains(xeniasFact),
    );
  });

  test('was offen war, ist weg', () async {
    expect(
      await count("app.fact_submissions where id = '$openSubmission'"),
      '0',
    );
    expect(await count("app.user_blocks where blocker_id = '${vera.id}'"), '0');
  });

  test(
    'was nur geschlossen ist, löscht der stündliche Lauf',
    () async {
      final Device otto = Device(world().stack);
      await otto.register(
        email: world().emailOf('otto'),
        password: password,
        username: world().usernameOf('otto'),
      );
      final String ottosId = otto.id;
      await world().stack.sql("select private.close_account('$ottosId')");
      // Bis dahin sagt die Anmeldung, was los ist, statt ihn in ein totes
      // Konto zu lassen.
      await expectLater(
        Device(world().stack).auth.signInWithPassword(
          email: otto.auth.signedInEmail()!,
          password: password,
        ),
        throwsA(isA<AuthAccountClosed>()),
      );
      await expectLater(
        otto.client.auth.refreshSession(),
        throwsA(isException),
      );
      Future<void> emptyVault() => world().stack.sql(
        'with gone as (delete from vault.secrets '
        "where name in ('project_url', 'publishable_key') returning name) "
        'select count(*) from gone',
      );
      addTearDown(emptyVault);
      await emptyVault();
      // Aus der Datenbank heraus heißt die API kong, lokal wie in der CI.
      await world().stack.sql(
        "select vault.create_secret('http://kong:8000', 'project_url'), "
        "vault.create_secret('${world().stack.publishableKey}', "
        "'publishable_key')",
      );

      final Map<String, Object?> asked = (await world().stack.sql(
        'select private.request_deletion_sweep() as answer',
      )).single;
      expect(asked['answer'], 'sent');

      String gone = '0';
      for (int attempt = 0; attempt < 15 && gone == '0'; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        gone = await count(
          "private.account_closures where user_id = '$ottosId' "
          'and login_deleted_at is not null',
        );
      }
      expect(gone, '1');
      expect(await count("auth.users where id = '$ottosId'"), '0');
      // Jede Abfrage startet die CLI, hier sind es gut zehn.
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('Adresse und Name sind wieder frei', () async {
    expect(await world().guest.auth.checkUsernameTaken(username), isFalse);
    final Device again = Device(world().stack);
    await again.register(email: email, password: password, username: username);
    expect(again.id, isNot(vera.id));
    expect(await again.auth.ownUsername(again.id), username);
    expect((await again.progress.read(again.id)).coinBalance, 0);
    expect((await seenBy(again))!.isMine, isFalse);
  });
}
