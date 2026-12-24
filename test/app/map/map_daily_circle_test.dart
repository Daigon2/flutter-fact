import 'dart:io';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_circle.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../store_screenshots/store_fixture.dart';
import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/fake_location.dart';
import '../../support/main_screens.dart';
import '../../support/text_layout.dart';
import '../tours/tour_map_harness.dart';

/// Die Geschichte des Tages als goldener Kreis (P134). Die Nummern stehen in
/// `docs/rebuild/p134-tageskreis.md`.
void main() {
  setUpAll(loadAppFonts);

  final DateTime day = DateTime.utc(2026, 12, 24);
  final MapDailyInvite unread = MapDailyInvite(
    headline: 'T',
    cityName: 'München',
    day: day,
  );
  final MapDailyInvite read = MapDailyInvite(
    headline: 'T',
    cityName: 'München',
    answered: true,
    day: day,
  );
  final AppStrings de = AppStrings.of(AppLanguage.de);
  final String intro = de.text('daily.circle.intro');

  final Finder circle = find.byKey(MapDailyCircle.circleKey);
  Rect rim(WidgetTester tester) =>
      tester.getRect(circle).inflate(MapDailyCircle.outline);

  testWidgets('T1: ungelesen 60, gelesen 46 auf derselben Mitte, beide '
      'antippbar', (WidgetTester tester) async {
    int opened = 0;
    final TourMapHarness phone = TourMapHarness()
      ..onOpenDaily = (() => opened++)
      ..daily = unread;
    await phone.pump(tester);
    expect(tester.getSize(circle), const Size(60, 60));
    expect(tester.getRect(circle).right, 390 - 18);
    expect(find.text('24'), findsOne);
    expect(find.text('Dez'), findsOne);
    final Offset middle = tester.getCenter(circle);
    await tester.tap(circle);
    expect(opened, 1);

    phone.daily = read;
    phone.container.invalidate(mapDailyInviteProvider);
    await tester.pump();
    expect(tester.getSize(circle), const Size(46, 46));
    expect(tester.getCenter(circle), middle);
    expect(find.text('24'), findsOne);
    expect(find.text('Dez'), findsNothing);
    // Die Tippfläche ist größer als der Kreis.
    await tester.tapAt(middle + const Offset(23.5, 0));
    expect(opened, 2);
  });

  testWidgets('T1: ohne Server-Tag gilt der Tag am Gerät ab vier Uhr', (
    WidgetTester tester,
  ) async {
    final TourMapHarness phone = TourMapHarness()
      ..onOpenDaily = () {}
      ..now = DateTime(2027, 3, 1, 3, 59)
      ..daily = const MapDailyInvite(headline: 'T');
    await phone.pump(tester);
    expect(find.text('28'), findsOne);
    expect(find.text('Feb'), findsOne);
  });

  group('T2: wann er da ist', () {
    for (final (String name, MapDailyInvite? invite, bool isThere)
        in <(String, MapDailyInvite?, bool)>[
          ('ungelesen', unread, true),
          ('gelesen', read, true),
          ('Feed lädt, scheitert oder ist leer', null, false),
          (
            'Tutorial läuft',
            const MapDailyInvite(headline: 'T', duringTutorial: true),
            false,
          ),
          (
            'Schalter aus',
            const MapDailyInvite(headline: 'T', eligible: false),
            false,
          ),
          (
            'Karte unten für heute ausgeblendet',
            const MapDailyInvite(headline: 'T', hiddenToday: true),
            true,
          ),
        ]) {
      testWidgets(name, (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          MainScreen.mapNextPill,
          dailyInvite: (_) => invite,
        );
        expect(circle, isThere ? findsOne : findsNothing);
        await leaveMainScreen(tester, app);
      });
    }

    for (final MainScreen screen in <MainScreen>[
      MainScreen.mapHunt,
      MainScreen.mapRound,
      MainScreen.mapTour,
    ]) {
      testWidgets('${screen.name}: weg', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          screen,
          dailyInvite: (_) => unread,
        );
        expect(circle, findsNothing);
        await leaveMainScreen(tester, app);
      });
    }

    testWidgets('kein Standort: da', (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapLocationSearching,
        dailyInvite: (_) => unread,
      );
      expect(circle, findsOne);
      await leaveMainScreen(tester, app);
    });

    testWidgets('beim Planen weg, danach wieder da; 500 Meter gelaufen und '
        'nach drei Stunden wieder offen ändert nichts', (
      WidgetTester tester,
    ) async {
      final TourMapHarness phone = TourMapHarness()
        ..onOpenDaily = () {}
        ..daily = unread;
      await phone.pump(tester);
      await phone.walkTo(tester, 0);
      expect(circle, findsOne);
      final Rect before = tester.getRect(circle);
      await phone.walkTo(tester, 500);
      expect(tester.getRect(circle), before);

      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        if (state == AppLifecycleState.hidden) {
          phone.now = phone.now.add(const Duration(hours: 2));
        }
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(tester.getRect(circle), before);

      phone.select(MapMode.tour);
      await tester.pump();
      expect(circle, findsNothing);
      phone.select(MapMode.factFinder);
      await tester.pump();
      await tester.pump();
      expect(circle, findsOne);
    });

    testWidgets('Mitternacht: neuer Tag, wieder groß', (
      WidgetTester tester,
    ) async {
      final TourMapHarness phone = TourMapHarness()
        ..onOpenDaily = () {}
        ..daily = read;
      await phone.pump(tester);
      expect(tester.getSize(circle).width, 46);
      phone.daily = MapDailyInvite(
        headline: 'T',
        day: day.add(const Duration(days: 1)),
      );
      phone.container.invalidate(mapDailyInviteProvider);
      await tester.pump();
      expect(tester.getSize(circle).width, 60);
      expect(find.text('25'), findsOne);
    });
  });

  group('T3: nie überdeckt, und er verdeckt keinen Knopf', () {
    for (final (MainScreen screen, Type? below) in <(MainScreen, Type?)>[
      (MainScreen.mapNextPill, FactNextPill),
      (MainScreen.mapShowWay, FactTeaserCard),
      (MainScreen.mapCollect, FactTeaserCard),
      (MainScreen.mapLocationSearching, MapDailyCard),
      (MainScreen.mapNudge, null),
      (MainScreen.mapLocationQuestion, LocationPrimeCard),
    ]) {
      for (final MapDailyInvite invite in <MapDailyInvite>[unread, read]) {
        testWidgets(
          '${screen.name}, ${invite.answered ? 'gelesen' : 'ungelesen'}',
          (WidgetTester tester) async {
            final ProviderContainer app = await showMainScreen(
              tester,
              screen,
              dailyInvite: (_) => invite,
            );
            if (below != null) {
              expect(find.byType(below), findsOne);
            }
            final Rect card = bottomCardRects(tester).single;
            // Gemessen am Platz des großen Kreises, der kleine sitzt mittig.
            final double foot =
                tester.getCenter(circle).dy + 30 + MapDailyCircle.outline;
            expect(card.top - foot, moreOrLessEquals(12, epsilon: 0.5));
            _expectFree(tester, circle, rim(tester));
            await leaveMainScreen(tester, app);
          },
        );
      }
    }

    testWidgets('ohne etwas unten steht er dort, wo er über der Pille stünde', (
      WidgetTester tester,
    ) async {
      final ProviderContainer pill = await showMainScreen(
        tester,
        MainScreen.mapNextPill,
        dailyInvite: (_) => unread,
      );
      final Rect abovePill = tester.getRect(circle);
      await leaveMainScreen(tester, pill);
      final ProviderContainer nothing = await showMainScreen(
        tester,
        MainScreen.mapLocationSearching,
        dailyInvite: (_) =>
            MapDailyInvite(headline: 'T', hiddenToday: true, day: day),
      );
      expect(bottomCardRects(tester), isEmpty);
      expect(tester.getRect(circle), abovePill);
      _expectFree(tester, circle, rim(tester));
      await leaveMainScreen(tester, nothing);
    });

    testWidgets('mit Bewegung rückt er in 200 ms über die Karte', (
      WidgetTester tester,
    ) async {
      final TourMapHarness phone = TourMapHarness()
        ..onOpenDaily = () {}
        ..daily = unread;
      await phone.pump(tester);
      await phone.walkTo(tester, 0);
      final double low = tester.getRect(circle).bottom;
      await tester.tap(find.byType(FactNextPill));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final double half = tester.getRect(circle).bottom;
      // Die Karte selbst wächst beim Aufklappen noch ein wenig.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      final double high = tester.getRect(circle).bottom;
      expect(half, allOf(lessThan(low), greaterThan(high)));
      expect(
        tester.getRect(find.byType(FactTeaserCard)).top - high,
        moreOrLessEquals(12 + MapDailyCircle.outline, epsilon: 0.5),
      );
      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(circle).bottom, low);
    });
  });

  for (final double scale in const <double>[1, 2, 3]) {
    testWidgets('T4: 320 mal 568 bei Schrift $scale, mit und ohne Karte', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapShowWay,
        size: const Size(320, 568),
        textScale: scale,
        dailyInvite: (_) => unread,
      );
      final Rect compass = tester.getRect(find.byType(MapCompassButton));
      final double top = bottomCardRects(tester).single.top;
      if (scale == 3) {
        expect(circle, findsNothing);
      }
      if (circle.evaluate().isEmpty) {
        expect(top - compass.bottom, lessThan(12 + 70 + 12));
      } else {
        _expectFree(tester, circle, rim(tester));
      }
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(circle, findsOne);
      _expectFree(tester, circle, rim(tester));
      expect(tester.takeException(), isNull);
      await leaveMainScreen(tester, app);
    });
  }

  testWidgets('T4: die Zahl wächst nur bis 1,3 und bleibt im Kreis', (
    WidgetTester tester,
  ) async {
    Future<Size> numberAt(double scale) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapNextPill,
        textScale: scale,
        dailyInvite: (_) => unread,
      );
      final Rect number = tester.getRect(find.text('24'));
      final Rect month = tester.getRect(find.text('Dez'));
      for (final Offset corner in <Offset>[
        number.topLeft,
        month.bottomLeft,
        month.bottomRight,
      ]) {
        expect((corner - tester.getCenter(circle)).distance, lessThan(30));
      }
      await leaveMainScreen(tester, app);
      return number.size;
    }

    final Size normal = await numberAt(1);
    final Size large = await numberAt(1.3);
    expect(large.height, moreOrLessEquals(normal.height * 1.3, epsilon: 1));
    expect(await numberAt(3), large);
  });

  testWidgets('T5: Schnitzeljagd gestartet und beendet', (
    WidgetTester tester,
  ) async {
    final TourMapHarness phone = TourMapHarness()
      ..onOpenDaily = () {}
      ..daily = unread;
    await phone.pump(tester);
    expect(circle, findsOne);
    phone.container.read(huntSwitch.notifier).set(isRunning: true);
    await tester.pump();
    expect(circle, findsNothing);
    phone.container.read(huntSwitch.notifier).set(isRunning: false);
    await tester.pump();
    await tester.pump();
    expect(circle, findsOne);
  });

  for (final (AppLanguage language, String name, String state)
      in <(AppLanguage, String, String)>[
        (AppLanguage.de, 'Geschichte des Tages, 24. Dezember', 'gelesen'),
        (AppLanguage.en, 'Story of the day, December 24', 'read'),
      ]) {
    testWidgets('T6: ein Knopf mit Namen und Zustand, ${language.code}', (
      WidgetTester tester,
    ) async {
      for (final MapDailyInvite invite in <MapDailyInvite>[unread, read]) {
        final ProviderContainer app = await showMainScreen(
          tester,
          MainScreen.mapNextPill,
          language: language,
          dailyInvite: (_) => invite,
        );
        final Control button = controlsOnScreen(
          tester,
        ).singleWhere((Control it) => it.name.contains(name));
        expect(button.data.label, name);
        expect(button.data.value, invite.answered ? state : '');
        expect(button.data.flagsCollection.isButton, isTrue);
        expect(button.canBeTriggered, isTrue);
        expect(button.rect.shortestSide, greaterThanOrEqualTo(48));
        expect(isHitInTheMiddle(tester, button), isTrue);
        await leaveMainScreen(tester, app);
      }
    });
  }

  group('die Blase', () {
    Finder bubble() => find.byKey(MapDailyCircle.bubbleKey);

    testWidgets('hängt links am Kreis, 6,5 s lang, und kommt nur einmal', (
      WidgetTester tester,
    ) async {
      final TourMapHarness phone = TourMapHarness()
        ..onOpenDaily = () {}
        ..daily = unread;
      await phone.pump(tester);
      await phone.walkTo(tester, 0);
      expect(bubble(), findsNothing);
      await tester.pump(mapDailyBubbleDelay);
      await tester.pump();
      expect(find.text(intro), findsOne);
      expect(tester.getRect(bubble()).right, lessThan(rim(tester).left));
      expect(
        tester.getCenter(bubble()).dy,
        moreOrLessEquals(tester.getCenter(circle).dy, epsilon: 4),
      );
      expect(phone.speech.read().introSeen, isTrue);
      await tester.pump(const Duration(milliseconds: 6500));
      await tester.pump();
      expect(bubble(), findsNothing);
      await tester.pump(const Duration(seconds: 10));
      expect(bubble(), findsNothing);
    });

    testWidgets('danach einmal am Tag die Stadt, die Rätselstadt verdeckt', (
      WidgetTester tester,
    ) async {
      for (final (MapDailyInvite invite, String said)
          in <(MapDailyInvite, String)>[
            (unread, 'Heute: München'),
            (
              MapDailyInvite(headline: 'T', hidesCity: true, day: day),
              'Heute: Rätselstadt',
            ),
          ]) {
        final TourMapHarness phone = TourMapHarness()
          ..onOpenDaily = () {}
          ..speech = InMemoryMapDailySpeechStore(
            MapDailySpeech(
              introSeen: true,
              saidOn: day.subtract(const Duration(days: 1)),
            ),
          )
          ..daily = invite;
        await tester.pumpWidget(const SizedBox.shrink());
        await phone.pump(tester);
        await phone.walkTo(tester, 0);
        await tester.pump(mapDailyBubbleDelay);
        await tester.pump();
        expect(find.text(said), findsOne);
        expect(phone.speech.read().saidOn, day);
        await tester.pump(const Duration(milliseconds: 3500));
        await tester.pump();
        expect(bubble(), findsNothing);
      }
    });

    testWidgets('gelesen: keine, und nichts ist verbraucht', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapNextPill,
        dailyInvite: (_) => read,
      );
      await tester.pump(const Duration(seconds: 10));
      expect(bubble(), findsNothing);
      expect(
        app.read(mapDailySpeechStoreProvider).read(),
        const MapDailySpeech(),
      );
      await leaveMainScreen(tester, app);
    });

    testWidgets('T7: die Standort-Anzeige ist offen: keine Blase, sie kommt '
        'beim nächsten Mal', (WidgetTester tester) async {
      final StreamingFakeLocationService gps = StreamingFakeLocationService();
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapLocationSearching,
        dailyInvite: (_) => unread,
        location: gps,
      );
      await tester.pump(const Duration(seconds: 10));
      expect(find.byType(GpsStatusPill), findsOne);
      expect(circle, findsOne);
      expect(bubble(), findsNothing);
      expect(
        app.read(mapDailySpeechStoreProvider).read(),
        const MapDailySpeech(),
      );

      gps.emit(
        DevicePosition(
          latitude: 48.1374,
          longitude: 11.5755,
          accuracyInMeters: 6,
          measuredAtUtc: storeNow,
        ),
      );
      for (int frame = 0; frame < 4; frame++) {
        await tester.pump();
      }
      expect(find.byType(GpsStatusPill), findsNothing);
      await tester.pump(mapDailyBubbleDelay);
      await tester.pump();
      expect(find.text(intro), findsOne);
      await leaveMainScreen(tester, app);
    });

    for (final double scale in const <double>[1, 2, 3]) {
      for (final Size size in const <Size>[Size(320, 568), Size(390, 844)]) {
        testWidgets('liegt bei Schrift $scale auf ${size.width.round()} mal '
            '${size.height.round()} auf keinem Knopf, und kein Wort bricht', (
          WidgetTester tester,
        ) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            MainScreen.mapNextPill,
            size: size,
            textScale: scale,
            dailyInvite: (_) => unread,
          );
          if (scale > 1) {
            // Neben die breite Pille passt der Kartennachweis nicht. Steht er
            // lang über ihr, wartet die Blase, bis er wieder ein „i“ ist.
            expect(bubble(), findsNothing);
            await tester.pump(MapAttribution.readingTime);
            await tester.pump();
            await tester.pump(mapDailyBubbleDelay);
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(bubble(), findsOne);
          expect(wordsBrokenApart(), isEmpty);
          expect(tester.getRect(bubble()).left, greaterThanOrEqualTo(12));
          // Ein Finger geht durch sie hindurch, auf der Karte darf sie liegen.
          final Rect said = tester.getRect(bubble());
          for (final Finder part in <Finder>[
            find.byType(MapCompassButton),
            find.byType(FactNextPill),
            // Was von ihm zu sehen ist, seine Tippfläche ist größer.
            find.descendant(
              of: find.byType(MapAttribution),
              matching: find.byType(DecoratedBox),
            ),
          ]) {
            expect(tester.getRect(part).overlaps(said), isFalse);
          }
          expect(said.overlaps(tester.getRect(circle)), isFalse);
          expect(tester.takeException(), isNull);
          await leaveMainScreen(tester, app);
        });
      }
    }
  });

  for (final ThemeChoice theme in <ThemeChoice>[
    ThemeChoice.light,
    ThemeChoice.dark,
  ]) {
    testWidgets('T8: die Schrift ist lesbar, ${theme.name}', (
      WidgetTester tester,
    ) async {
      for (final MapDailyInvite invite in <MapDailyInvite>[unread, read]) {
        final ProviderContainer app = await showMainScreen(
          tester,
          MainScreen.mapNextPill,
          theme: theme,
          dailyInvite: (_) => invite,
        );
        final Color ground =
            (tester.widget<Container>(circle).decoration! as BoxDecoration)
                .color!;
        final Iterable<Text> texts = tester.widgetList<Text>(
          find.descendant(of: circle, matching: find.byType(Text)),
        );
        expect(texts, hasLength(invite.answered ? 1 : 2));
        for (final Text text in texts) {
          expect(
            contrastBetween(text.style!.color!, ground),
            greaterThanOrEqualTo(4.5),
          );
        }
        await leaveMainScreen(tester, app);
      }
    });
  }

  test('T8: der Rand hebt sich von jeder Farbe beider Karten ab', () {
    for (final String asset in <String>[
      'assets/map/fact_map_style.json',
      'assets/map/fact_map_style_night.json',
    ]) {
      final Iterable<Color> colors = RegExp('"#([0-9A-Fa-f]{6})"')
          .allMatches(File(asset).readAsStringSync())
          .map(
            (RegExpMatch it) =>
                Color(0xFF000000 | int.parse(it[1]!, radix: 16)),
          );
      expect(colors, isNotEmpty);
      for (final Color color in colors.toSet()) {
        expect(
          math.max(
            contrastBetween(MapDailyCircle.ringColor, color),
            contrastBetween(MapDailyCircle.edgeColor, color),
          ),
          greaterThanOrEqualTo(3),
          reason: '$asset: $color',
        );
      }
    }
  });
}

/// [area] liegt unter keinem anderen Bedienelement und auf keinem.
void _expectFree(WidgetTester tester, Finder circle, Rect area) {
  final Offset own = tester.getCenter(circle);
  for (final Control control in controlsOnScreen(tester)) {
    if (control.rect.contains(own) && control.rect.shortestSide < 70) {
      expect(isHitInTheMiddle(tester, control), isTrue);
      continue;
    }
    expect(control.rect.overlaps(area), isFalse, reason: '$control und $area');
  }
  expect(tester.getRect(find.byType(MapAttribution)).overlaps(area), isFalse);
}
