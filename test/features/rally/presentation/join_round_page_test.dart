import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/setup_phone.dart';

/// Beitreten mit Code (T65, T66, T84). Die Regeln dahinter prüft
/// `round_join_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  late RallyPlayer host;
  late RallyPlayer ben;
  late RoundSnapshot opened;
  late List<String> events;

  setUp(() async {
    game = RallyGame(InMemoryRallyWorld());
    host = await game.account('Lea');
    ben = await game.account('Ben');
    opened = await game.open(host, teams: 2);
    events = <String>[];
  });

  Future<ProviderContainer> show(
    WidgetTester tester, {
    RallyPlayer? as,
    PhoneLook look = const PhoneLook(),
    String? code,
    bool hasHuntWaiting = false,
    bool knowsPlaces = true,
  }) => showRallyPage(
    tester,
    SetupPhone.of(as ?? ben),
    JoinRoundPage(
      cityName: (CityId _) => knowsPlaces ? 'München' : null,
      placeNear: (RoundPoint _) => knowsPlaces ? 'Hofgarten' : null,
      onClose: () => events.add('close'),
      onShowRound: () => events.add('round'),
      onShowAppointment: (_) => events.add('appointment'),
      onSignIn: () => events.add('signIn'),
      initialCode: code,
      nameSuggestion: 'Ben',
      hasHuntWaiting: hasHuntWaiting,
    ),
    look: look,
  );

  Future<void> type(WidgetTester tester, String code) async {
    await tester.enterText(find.byKey(JoinRoundPage.codeKey), code);
    await tester.pumpAndSettle();
  }

  Future<void> takeName(WidgetTester tester) =>
      tapRound(tester, find.byKey(RoundNameField.suggestionKey));

  testWidgets('Code tippen, nachsehen, Name, dabei', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await type(tester, opened.code!.value.toLowerCase());

    expect(find.text('Runde in München'), findsOneWidget);
    expect(find.text('Start in der Nähe von Hofgarten'), findsOneWidget);
    expect(find.text('60 Minuten'), findsOneWidget);
    expect(find.text('3 Stationen'), findsOneWidget);
    expect(find.text('2 Teams'), findsOneWidget);
    expect(find.text('1 schon dabei'), findsOneWidget);
    // Wer schon da ist, verrät die Vorschau nicht.
    expect(shownText(tester), isNot(contains('Lea')));

    await takeName(tester);
    await tapRound(tester, find.byKey(JoinRoundPage.joinKey));
    expect(events, <String>['round']);
    expect((await host.look()).present, hasLength(2));
  });

  testWidgets('kennt die App Stadt und Ort nicht, stehen sie nicht da', (
    WidgetTester tester,
  ) async {
    await show(tester, code: opened.code!.value, knowsPlaces: false);
    expect(find.text('60 Minuten'), findsOneWidget);
    expect(shownText(tester), isNot(contains('null')));
  });

  testWidgets('T5: das falsche Zeichen wird genannt', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await type(tester, 'K7MQ0');
    expect(
      find.text('Das Zeichen 0 kommt in keinem Code vor.'),
      findsOneWidget,
    );
  });

  for (final (RallyFailure failure, String text) in <(RallyFailure, String)>[
    (const RoundNotFound(), 'Zu diesem Code gibt es keine Runde.'),
    (
      const RoundHalfOver(),
      'Die Runde ist schon über der Hälfte. '
          'Jetzt kann niemand mehr einsteigen.',
    ),
    (const RemovedFromRound(), 'Du bist nicht mehr dabei.'),
    (
      TooManyAttempts(DateTime(2026, 12, 23, 14, 35).toUtc()),
      'Versuch es um 14:35 noch mal.',
    ),
    (
      const RallyUpdateRequired(),
      'Bitte aktualisiere FACT, dann kannst du mitspielen.',
    ),
  ]) {
    testWidgets('Suche abgelehnt, $failure: der Satz und der Code', (
      WidgetTester tester,
    ) async {
      await show(tester);
      ben.fake.failNext(failure);
      await type(tester, opened.code!.value);
      expect(find.text(text), findsOneWidget);
      expect(find.text(opened.code!.value), findsOneWidget);
      expect(find.byKey(JoinRoundPage.retryKey), findsNothing);
    });
  }

  testWidgets('ohne Netz: Satz, Code bleibt, noch mal', (
    WidgetTester tester,
  ) async {
    await show(tester);
    ben.fake.isOnline = false;
    await type(tester, opened.code!.value);
    expect(
      find.text('Zum Beitreten brauchst du Netz. Dein Code bleibt stehen.'),
      findsOneWidget,
    );
    ben.fake.isOnline = true;
    await tapRound(tester, find.byKey(JoinRoundPage.retryKey));
    expect(find.text('Runde in München'), findsOneWidget);
  });

  testWidgets('voll: Satz statt Namensfeld, Nachsehen lässt einen hinein', (
    WidgetTester tester,
  ) async {
    late RallyPlayer last;
    for (int i = 2; i <= RoundRules.maxPeople; i++) {
      last = await game.guest('P $i');
      await last.join(opened);
    }
    await show(tester, code: opened.code!.value);
    expect(find.text('Diese Runde ist voll (8 Personen).'), findsOneWidget);
    expect(find.byKey(RoundNameField.inputKey), findsNothing);

    await last.leave();
    await tapRound(tester, find.byKey(JoinRoundPage.retryKey));
    expect(find.byKey(RoundNameField.inputKey), findsOneWidget);
  });

  testWidgets('T65: läuft sie schon, steht das vor dem Namen', (
    WidgetTester tester,
  ) async {
    await (await game.account('Mia')).join(opened);
    await host.start();
    await show(tester, code: opened.code!.value);
    final Finder late = find.text(
      'Die Rallye läuft schon. Du steigst direkt ein und kommst in das Team '
      'mit den wenigsten Leuten.',
    );
    expect(late, findsOneWidget);
    expect(
      tester.getTopLeft(late).dy,
      lessThan(tester.getTopLeft(find.byKey(RoundNameField.inputKey)).dy),
    );
  });

  testWidgets('T66: zwei Knöpfe, der Wechsel verlässt die alte Runde', (
    WidgetTester tester,
  ) async {
    await game.open(ben);
    await show(tester, code: opened.code!.value);
    expect(find.byKey(JoinRoundPage.joinKey), findsNothing);
    await tapRound(tester, find.byKey(JoinRoundPage.existingKey));
    expect(events, <String>['round']);

    await takeName(tester);
    await tapRound(tester, find.byKey(JoinRoundPage.switchKey));
    expect(events, <String>['round', 'round']);
    expect((await ben.look()).id, opened.id);
  });

  testWidgets('der eigene Code führt einfach zurück', (
    WidgetTester tester,
  ) async {
    await show(tester, as: host, code: opened.code!.value);
    expect(find.text('In dieser Runde bist du schon.'), findsOneWidget);
    await tapRound(tester, find.byKey(JoinRoundPage.existingKey));
    expect(events, <String>['round']);
  });

  testWidgets('Gast: was ohne Konto fehlt, und die Jagd ruht', (
    WidgetTester tester,
  ) async {
    final RallyPlayer guest = await game.guest('Mia');
    await show(
      tester,
      as: guest,
      code: opened.code!.value,
      hasHuntWaiting: true,
    );
    expect(
      find.text(
        'Ohne Konto spielst du normal mit. '
        'Fakten und Coins sammelst du nur mit Konto.',
      ),
      findsOneWidget,
    );
    expect(find.text('Deine Schnitzeljagd wartet so lange.'), findsOneWidget);
    expect(findSymbol(AppSymbols.backpack), findsOneWidget);
    expect(findSymbol(AppSymbols.target), findsOneWidget);
    // Dieselbe Lücke wie überall auf der Seite (E-854).
    final Finder notices = find.byType(RoundNotice);
    expect(
      tester.getRect(notices.last).top - tester.getRect(notices.first).bottom,
      18,
    );
    await takeName(tester);
    await tapRound(tester, find.byKey(JoinRoundPage.joinKey));
    expect(events, <String>['round']);
  });

  testWidgets('ein abgelehnter Name steht am Feld', (
    WidgetTester tester,
  ) async {
    await show(tester, code: opened.code!.value);
    await takeName(tester);
    ben.fake.failNext(const NameNotAllowed());
    await tapRound(tester, find.byKey(JoinRoundPage.joinKey));
    expect(find.text('Diesen Namen können wir nicht nehmen.'), findsOneWidget);
    expect(find.byKey(JoinRoundPage.joinKey), findsOneWidget);
  });

  testWidgets('anderer Code: das Feld ist wieder leer', (
    WidgetTester tester,
  ) async {
    await show(tester, code: opened.code!.value);
    await tapRound(tester, find.byKey(JoinRoundPage.otherCodeKey));
    expect(
      tester
          .widget<TextField>(find.byKey(JoinRoundPage.codeKey))
          .controller!
          .text,
      isEmpty,
    );
  });

  group('T84 lesbar und bedienbar', () {
    for (final (String name, PhoneLook look) in <(String, PhoneLook)>[
      ('hell', const PhoneLook()),
      ('dunkel', const PhoneLook(isDark: true)),
      ('klein, größte Schrift, dunkel, Englisch', PhoneLook.worst),
      (
        'klein, größte Schrift',
        const PhoneLook(size: Size(320, 640), textScale: 3),
      ),
    ]) {
      testWidgets('Code, $name', (WidgetTester tester) async {
        await show(tester, look: look);
        await expectReadable(tester);
        await type(tester, 'K7MQ0');
        await expectReadable(tester);
      });

      testWidgets('Name als Gast, $name', (WidgetTester tester) async {
        await show(
          tester,
          as: await game.guest('Mia'),
          look: look,
          code: opened.code!.value,
          hasHuntWaiting: true,
        );
        await expectReadable(tester);
      });

      testWidgets('Wechsel, $name', (WidgetTester tester) async {
        await game.open(ben);
        await show(tester, look: look, code: opened.code!.value);
        await expectReadable(tester);
      });
    }

    testWidgets('auf Englisch steht nichts Deutsches da', (
      WidgetTester tester,
    ) async {
      await show(tester, look: PhoneLook.worst, knowsPlaces: false);
      expect(shownText(tester), isNot(matches(RegExp('[äöüßÄÖÜ]'))));
      await type(tester, opened.code!.value);
      expect(shownText(tester), isNot(matches(RegExp('[äöüßÄÖÜ]'))));
    });
  });
}
