/// Die Seite der Runde auf einem Testhandy.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/round_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'in_memory_rally_world.dart';
import 'rally_game.dart';
import 'rally_phone.dart';

/// Das Eingabefeld der Attrappe.
const Key testAnswerField = Key('test-answer');

/// Ein Handy, das die Seite zeigt.
final class PagePhone {
  PagePhone._(this.tester, this.phone, this.location);

  /// Der Test.
  final WidgetTester tester;

  /// Die App dahinter.
  final AppPhone phone;

  /// Wo das Handy ist.
  final ValueNotifier<PlayerLocation> location;

  /// Die Orte, die an die Karten-App gingen.
  final List<RoundPoint> openedMaps = <RoundPoint>[];

  /// Die Stationen, deren Texte jemand gemeldet hat.
  final List<int> reportedStations = <int>[];

  /// Die Pläne, die jemand ansehen wollte.
  final List<PlanId> openedPlans = <PlanId>[];

  /// Wie oft die Seite geschlossen wurde.
  int closed = 0;

  /// Wie oft die Seite zum Konto geführt hat.
  int createdAccounts = 0;

  /// Öffnet die Seite für [player]. [beforeOpen] läuft, sobald der erste Stand
  /// da ist und bevor die Seite steht.
  static Future<PagePhone> open(
    WidgetTester tester,
    RallyPlayer player, {
    AppPhone? phone,
    VoidCallback? beforeOpen,
    PlayerLocation location = const PlayerLocation(),
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final PagePhone page = PagePhone._(
      tester,
      phone ??
          AppPhone(
            player,
            more: [
              languagePreferenceStoreProvider.overrideWithValue(
                InMemoryLanguagePreferenceStore(language),
              ),
            ],
          ),
      ValueNotifier<PlayerLocation>(location),
    );
    if (beforeOpen != null) {
      await tester.pump();
      await tester.pump();
      beforeOpen();
    }
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) =>
              MediaQuery.withClampedTextScaling(
                minScaleFactor: textScale,
                maxScaleFactor: textScale,
                child: page._page(),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: page.phone.container,
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return page;
  }

  Widget _page() => ValueListenableBuilder<PlayerLocation>(
    valueListenable: location,
    builder: (BuildContext context, PlayerLocation here, _) => RoundPage(
      location: here,
      onClose: () => closed++,
      onTurnLocationOn: () {},
      onOpenMaps: openedMaps.add,
      map: (RoundPoint point) => const SizedBox(height: 120),
      answerInput: (AnswerField field) => TextFormField(
        key: testAnswerField,
        initialValue: field.draft,
        enabled: field.enabled,
        onChanged: field.onChanged,
        decoration: const InputDecoration(labelText: 'A'),
      ),
      fact: (RoundStation station) => Text('fact ${station.factId}'),
      waitingRoom: (_) => const Text('waiting room'),
      onCreateAccount: () => createdAccounts++,
      onOpenPlan: openedPlans.add,
      onReportStation: (RoundStation station) =>
          reportedStations.add(station.no),
    ),
  );

  /// Tippt auf den Knopf [key], auch wenn er erst hereinscrollen muss.
  Future<void> tap(Key key) => tapOn(find.byKey(key));

  /// Tippt auf [target].
  Future<void> tapOn(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Das Team ist da: „Wir kommen nicht hin“, „Wir sind da“.
  Future<void> reportArrival() async {
    await tap(RoundPageKeys.cannotReach);
    await tap(RoundPageKeys.arrived);
  }

  /// Tippt [answer] und schickt sie ab, mit Rückfrage [confirm].
  Future<void> send(String answer, {bool confirm = false}) async {
    await tester.enterText(find.byKey(testAnswerField), answer);
    await tester.pumpAndSettle();
    await tap(RoundPageKeys.send);
    if (confirm) {
      await tap(RoundPageKeys.confirm);
    }
  }

  /// Steht [meters] nördlich vom Startpunkt.
  Future<void> walkTo(double meters, {double accuracy = 5}) async {
    location.value = at(meters, accuracy: accuracy);
    await tester.pumpAndSettle();
  }

  /// [meters] nördlich vom Startpunkt. Dort liegen die Stationen der Tests.
  static PlayerLocation at(double meters, {double accuracy = 5}) =>
      PlayerLocation(
        position: MapPosition(
          latitude: testStart.latitude + meters / 111194.93,
          longitude: testStart.longitude,
        ),
        accuracyMeters: accuracy,
      );

  /// Räumt Zeitgeber ab, die eine laufende Runde stehen lässt.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    phone.kill();
    await tester.pump(const Duration(seconds: 11));
  }
}
