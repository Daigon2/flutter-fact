import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_activity_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_balloon.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const MapPosition user = MapPosition(latitude: 48.1351, longitude: 11.582);
  final AppStrings de = AppStrings.of(AppLanguage.de);
  const MapDailyInvite open = MapDailyInvite(headline: 'Teaser');

  late _FakeHost host;
  late _FakeLocation location;
  late DateTime now;
  late int opened;
  late InMemoryMapDailySpeechStore speech;

  setUp(() {
    host = _FakeHost();
    location = _FakeLocation();
    now = DateTime(2026, 12, 18, 12);
    opened = 0;
    speech = InMemoryMapDailySpeechStore();
  });

  tearDown(() async {
    await host.close();
    await location.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    MapDailyInvite? invite = open,
    DateTime? huntSince,
    bool round = false,
    DateTime? lastActive,
    bool reducedMotion = false,
    bool screenReader = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mapHostProvider.overrideWithValue(host),
          locationServiceProvider.overrideWithValue(location),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          mapDailyInviteProvider.overrideWithValue(invite),
          huntStartedAtProvider.overrideWithValue(huntSince),
          groupRoundRunningProvider.overrideWithValue(round),
          mapDailyActivityStoreProvider.overrideWithValue(
            InMemoryMapDailyActivityStore(lastActive),
          ),
          mapDailyClockProvider.overrideWithValue(() => now),
          mapDailySpeechStoreProvider.overrideWithValue(speech),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (BuildContext context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: reducedMotion,
                accessibleNavigation: screenReader,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[MapDailyBalloon(onOpen: () => opened++)],
              ),
            ),
          ),
        ),
      ),
    );
    host.emitCamera(user);
    await tester.pump();
    await tester.pump();
  }

  Future<void> locate(WidgetTester tester, {double metersNorth = 0}) async {
    location.emit(
      DevicePosition(
        latitude: user.latitude + metersNorth * 180 / (math.pi * 6371000),
        longitude: user.longitude,
        accuracyInMeters: 10,
        measuredAtUtc: DateTime.utc(2026, 12, 18, 11),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  final Finder balloon = find.byKey(MapDailyBalloon.balloonKey);

  testWidgets('steht neben der Figur und öffnet die Geschichte', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(tester);
    await locate(tester);

    expect(balloon, findsOneWidget);
    expect(find.bySemanticsLabel(de.text('daily.balloon.aria')), findsOne);
    expect(find.text(de.text('daily.today').toUpperCase()), findsOneWidget);
    // Mindestens 44 Punkte Tippfläche.
    final Size size = tester.getSize(balloon);
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(balloon);
    expect(opened, 1);
    handle.dispose();
  });

  testWidgets('der Ballon steht schräg neben der Figur, nicht auf ihr', (
    tester,
  ) async {
    await pump(tester);
    await locate(tester);
    final MapPosition at = host.projected.last.single;
    expect(at.latitude, greaterThan(user.latitude));
    expect(at.longitude, greaterThan(user.longitude));
    expect(user.distanceInMetersTo(at), inInclusiveRange(20, 30));
  });

  testWidgets('ohne Einladung (Fehler, kein Heute, lädt) kein Ballon', (
    tester,
  ) async {
    await pump(tester, invite: null);
    await locate(tester);
    expect(balloon, findsNothing);
  });

  testWidgets('abgeschaltet im Profil: kein Ballon', (tester) async {
    await pump(
      tester,
      invite: const MapDailyInvite(headline: 'T', eligible: false),
    );
    await locate(tester);
    expect(balloon, findsNothing);
  });

  testWidgets('während einer Jagd und während des Tutorials kein Ballon', (
    tester,
  ) async {
    await pump(tester, huntSince: now);
    await locate(tester);
    expect(balloon, findsNothing);

    await pump(
      tester,
      invite: const MapDailyInvite(headline: 'T', duringTutorial: true),
    );
    expect(balloon, findsNothing);
  });

  group('eine Jagd bleibt über Nacht offen (P121, E-632)', () {
    Future<void> awayFor(WidgetTester tester, Duration pause) async {
      final TestWidgetsFlutterBinding binding = tester.binding;
      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(pause);
      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await tester.pump();
    }

    testWidgets('am Morgen neu gestartet steht der Ballon da', (tester) async {
      final DateTime evening = now.subtract(const Duration(hours: 14));
      await pump(tester, huntSince: evening, lastActive: evening);
      await locate(tester);
      expect(balloon, findsOneWidget);
    });

    testWidgets('auch wenn die App nur im Hintergrund lag', (tester) async {
      await pump(tester, huntSince: now);
      await locate(tester);
      expect(balloon, findsNothing);

      await awayFor(tester, const Duration(minutes: 40));
      expect(balloon, findsNothing, reason: 'die Jagd läuft noch');

      await awayFor(tester, const Duration(hours: 14));
      expect(balloon, findsOneWidget);
    });

    testWidgets('wer weiterspielt und losläuft, ist ihn wieder los', (
      tester,
    ) async {
      final DateTime evening = now.subtract(const Duration(hours: 14));
      await pump(tester, huntSince: evening, lastActive: evening);
      await locate(tester);
      await locate(tester, metersNorth: 160);
      expect(balloon, findsNothing);
    });

    testWidgets('kurz geschlossen und wieder offen: die Jagd läuft', (
      tester,
    ) async {
      final DateTime justNow = now.subtract(const Duration(minutes: 20));
      await pump(tester, huntSince: justNow, lastActive: justNow);
      await locate(tester);
      expect(balloon, findsNothing);
    });

    testWidgets('eine Runde mit Freunden geht immer vor', (tester) async {
      await pump(tester, round: true);
      await locate(tester);
      expect(balloon, findsNothing);
    });
  });

  testWidgets('heute beantwortet: Schild „Mehr“', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(
      tester,
      invite: const MapDailyInvite(headline: 'T', answered: true),
    );
    await locate(tester);
    expect(find.text(de.text('daily.balloon.more').toUpperCase()), findsOne);
    expect(find.bySemanticsLabel(de.text('daily.balloon.ariaMore')), findsOne);
    handle.dispose();
  });

  testWidgets('alles gelesen: klein, still, ohne Schild', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(
      tester,
      invite: const MapDailyInvite(
        headline: 'T',
        answered: true,
        allRead: true,
      ),
    );
    await locate(tester);
    expect(find.bySemanticsLabel(de.text('daily.balloon.ariaDone')), findsOne);
    expect(
      find.text(de.text('daily.balloon.more').toUpperCase()),
      findsNothing,
    );
    expect(tester.hasRunningAnimations, isFalse);
    handle.dispose();
  });

  group('neu gestartet ohne Pause (E-546)', () {
    DateTime recently() => now.subtract(const Duration(hours: 1));

    testWidgets('ungelesen steht er da, bis jemand losläuft', (tester) async {
      await pump(tester, lastActive: recently());
      await locate(tester);
      expect(balloon, findsOneWidget);
      await locate(tester, metersNorth: 160);
      expect(balloon, findsNothing);
    });

    testWidgets('auch ohne Ortung', (tester) async {
      await pump(tester, lastActive: recently());
      expect(balloon, findsOneWidget);
    });

    testWidgets('für heute ausgeblendet kommt er nicht', (tester) async {
      await pump(
        tester,
        invite: const MapDailyInvite(headline: 'T', hiddenToday: true),
        lastActive: recently(),
      );
      await locate(tester);
      expect(balloon, findsNothing);
    });
  });

  testWidgets(
    'gelesen und ohne Pause kein Ballon, nach drei Stunden im Hintergrund '
    'schon',
    (tester) async {
      await pump(
        tester,
        invite: const MapDailyInvite(headline: 'T', answered: true),
        lastActive: now.subtract(const Duration(hours: 1)),
      );
      await locate(tester);
      expect(balloon, findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(hours: 3, minutes: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(balloon, findsOneWidget);
    },
  );

  testWidgets('wer 150 m losläuft, ist unterwegs: der Ballon geht', (
    tester,
  ) async {
    await pump(tester);
    await locate(tester);
    await locate(tester, metersNorth: 140);
    expect(balloon, findsOneWidget);
    await locate(tester, metersNorth: 160);
    expect(balloon, findsNothing);
  });

  testWidgets('ohne Ortung steht er in der Kartenmitte', (tester) async {
    await pump(tester);
    expect(balloon, findsOneWidget);
    expect(host.projected.last.single, user);
  });

  testWidgets('bewegt sich, außer bei reduzierter Bewegung', (tester) async {
    await pump(tester);
    expect(tester.hasRunningAnimations, isTrue);

    await pump(tester, reducedMotion: true);
    await tester.pumpAndSettle();
    expect(balloon, findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('Sprechblasen (P56)', () {
    final String intro = de.text('daily.balloon.intro');
    final DateTime day = DateTime.utc(2026, 12, 18);
    final MapDailyInvite munich = MapDailyInvite(
      headline: 'T',
      cityName: 'München',
      day: day,
    );
    const Duration delay = Duration(milliseconds: 1200);

    testWidgets('beim ersten Mal die Erklärung, 6,5 s lang und vorlesbar', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pump(tester);
      await locate(tester);
      expect(find.text(intro), findsNothing);

      await tester.pump(delay);
      expect(find.text(intro), findsOneWidget);
      // E-153: die PWA versteckt die Blase vor dem Screenreader.
      expect(find.bySemanticsLabel(intro), findsOneWidget);
      expect(speech.read().introSeen, isTrue);

      await tester.pump(const Duration(milliseconds: 6499));
      expect(find.text(intro), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text(intro), findsNothing);
      handle.dispose();
    });

    testWidgets('danach einmal am Tag „Heute: München“, 3,5 s lang', (
      tester,
    ) async {
      speech = InMemoryMapDailySpeechStore(
        MapDailySpeech(introSeen: true, saidOn: DateTime.utc(2026, 12, 17)),
      );
      await pump(tester, invite: munich);
      await locate(tester);
      await tester.pump(delay);
      expect(find.text('Heute: München'), findsOneWidget);
      expect(find.text(intro), findsNothing);
      expect(speech.read().saidOn, day);

      await tester.pump(const Duration(milliseconds: 3500));
      expect(find.text('Heute: München'), findsNothing);
    });

    testWidgets('am selben Tag kein zweites Mal', (tester) async {
      speech = InMemoryMapDailySpeechStore(
        MapDailySpeech(introSeen: true, saidOn: day),
      );
      await pump(tester, invite: munich);
      await locate(tester);
      await tester.pump(const Duration(seconds: 10));
      expect(balloon, findsOneWidget);
      expect(find.textContaining('München'), findsNothing);
    });

    testWidgets('fragt die Geschichte nach der Stadt, bleibt sie geheim', (
      tester,
    ) async {
      speech = InMemoryMapDailySpeechStore(
        const MapDailySpeech(introSeen: true),
      );
      await pump(
        tester,
        invite: MapDailyInvite(headline: 'T', hidesCity: true, day: day),
      );
      await locate(tester);
      await tester.pump(delay);
      expect(
        find.text(
          de.text(
            'daily.balloon.today',
            params: <String, String>{'city': de.text('daily.mystery')},
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('beantwortet: keine Blase', (tester) async {
      await pump(
        tester,
        invite: MapDailyInvite(headline: 'T', answered: true, day: day),
      );
      await locate(tester);
      await tester.pump(const Duration(seconds: 10));
      expect(balloon, findsOneWidget);
      expect(find.text(intro), findsNothing);
      expect(speech.read().introSeen, isFalse);
    });

    testWidgets('ohne Ballon keine Blase, und nichts ist verbraucht', (
      tester,
    ) async {
      await pump(
        tester,
        invite: const MapDailyInvite(headline: 'T', eligible: false),
      );
      await locate(tester);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(intro), findsNothing);
      expect(speech.read(), const MapDailySpeech());
    });

    testWidgets('wer vor der Blase losläuft, hört sie beim nächsten Mal', (
      tester,
    ) async {
      await pump(tester);
      await locate(tester);
      await tester.pump(const Duration(milliseconds: 1000));
      await locate(tester, metersNorth: 160);
      expect(balloon, findsNothing);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(intro), findsNothing);
      expect(speech.read().introSeen, isFalse);
    });

    testWidgets('geht der Ballon, geht die Blase mit', (tester) async {
      await pump(tester);
      await locate(tester);
      await tester.pump(delay);
      expect(find.text(intro), findsOneWidget);
      await locate(tester, metersNorth: 160);
      expect(find.text(intro), findsNothing);

      // Kommt er nach einer Pause wieder, ist die alte Blase nicht mehr da.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(hours: 3, minutes: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(balloon, findsOneWidget);
      expect(find.text(intro), findsNothing);
    });

    testWidgets('bei reduzierter Bewegung ohne Übergang', (tester) async {
      await pump(tester, reducedMotion: true);
      await locate(tester);
      await tester.pump(delay);
      expect(find.text(intro), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('mit Screenreader bleibt die Erklärung stehen', (tester) async {
      await pump(tester, screenReader: true);
      await locate(tester);
      await tester.pump(delay);
      await tester.pump(const Duration(seconds: 30));
      expect(find.text(intro), findsOneWidget);
    });
  });
}

class _FakeHost implements MapHost {
  @override
  Stream<MapPosition> get longPresses => const Stream<MapPosition>.empty();

  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  final List<List<MapPosition>> projected = <List<MapPosition>>[];

  void emitCamera(MapPosition center) => _cameras.add(
    MapCameraView(center: center, zoom: 16, bearing: 0, pitch: 0),
  );

  Future<void> close() => _cameras.close();

  @override
  bool get followsUser => true;

  @override
  MapCameraView? get camera => null;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  @override
  MapViewport? get viewport => null;

  @override
  Stream<MapOverlayGroupTap> get groupTaps => const Stream.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => const Stream.empty();

  @override
  void submitIntent(MapCameraIntent intent) {}

  @override
  void registerOverlayImages(List<MapOverlayImage> images) {}

  @override
  void setOverlay(MapOverlay overlay) {}

  @override
  void removeOverlay(String overlayId) {}

  @override
  void setRouteLine(MapRouteLine line) {}

  @override
  void removeRouteLine(String lineId) {}

  @override
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions) {
    projected.add(positions);
    return Future<List<MapScreenPoint?>>.value(<MapScreenPoint?>[
      for (final MapPosition _ in positions)
        const MapScreenPoint(
          xInScreenPixels: 600,
          yInScreenPixels: 900,
          isInFrontOfCamera: true,
        ),
    ]);
  }
}

class _FakeLocation implements LocationService {
  final StreamController<DevicePosition> _controller =
      StreamController<DevicePosition>.broadcast();

  @override
  Stream<DevicePosition> positionUpdates() => _controller.stream;

  void emit(DevicePosition position) => _controller.add(position);

  Future<void> close() => _controller.close();
}
