import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const MapDailyInvite open = MapDailyInvite(headline: 'Teaser');

  group('mapDailyIsReturn (dailyCheckReturn)', () {
    test('ohne frühere Aktivität ist jeder Start ein neuer Moment', () {
      expect(
        mapDailyIsReturn(lastActive: null, now: DateTime(2026, 12, 18, 12)),
        isTrue,
      );
    });

    test('genau drei Stunden Pause reichen nicht, eine Minute mehr schon', () {
      final DateTime last = DateTime(2026, 12, 18, 9);
      expect(
        mapDailyIsReturn(lastActive: last, now: DateTime(2026, 12, 18, 12)),
        isFalse,
      );
      expect(
        mapDailyIsReturn(lastActive: last, now: DateTime(2026, 12, 18, 12, 1)),
        isTrue,
      );
    });

    test('der Tag wechselt um vier Uhr, nicht um Mitternacht', () {
      // 23 Uhr bis 1 Uhr: derselbe Daily-Tag, kurze Pause.
      expect(
        mapDailyIsReturn(
          lastActive: DateTime(2026, 12, 18, 23),
          now: DateTime(2026, 12, 19, 1),
        ),
        isFalse,
      );
      // 3:30 bis 4:10: neuer Tag trotz kurzer Pause.
      expect(
        mapDailyIsReturn(
          lastActive: DateTime(2026, 12, 19, 3, 30),
          now: DateTime(2026, 12, 19, 4, 10),
        ),
        isTrue,
      );
    });
  });

  group('showsDailyBalloon', () {
    test('mit Einladung, im Moment, ohne Jagd', () {
      expect(
        showsDailyBalloon(open, huntActive: false, inMoment: true),
        isTrue,
      );
    });

    test('ohne Einladung (kein Heute, Fehler, lädt) kein Ballon', () {
      expect(
        showsDailyBalloon(null, huntActive: false, inMoment: true),
        isFalse,
      );
    });

    test('Schalter aus oder zu neu', () {
      expect(
        showsDailyBalloon(
          const MapDailyInvite(headline: 'T', eligible: false),
          huntActive: false,
          inMoment: true,
        ),
        isFalse,
      );
    });

    test('während Tutorial, Jagd oder nach dem Loslaufen', () {
      expect(
        showsDailyBalloon(
          const MapDailyInvite(headline: 'T', duringTutorial: true),
          huntActive: false,
          inMoment: true,
        ),
        isFalse,
      );
      expect(
        showsDailyBalloon(open, huntActive: true, inMoment: true),
        isFalse,
      );
      expect(
        showsDailyBalloon(open, huntActive: false, inMoment: false),
        isFalse,
      );
    });

    test('beantwortet bleibt er (Schild „Mehr“)', () {
      expect(
        showsDailyBalloon(
          const MapDailyInvite(headline: 'T', answered: true, allRead: true),
          huntActive: false,
          inMoment: true,
        ),
        isTrue,
      );
    });
  });

  group('showsDailyCard', () {
    bool card(
      MapDailyInvite? invite, {
      bool tapped = false,
      bool near = false,
      bool hasPick = false,
      bool collapsed = true,
      bool located = true,
      double? pickDistance,
      bool walking = true,
    }) => showsDailyCard(
      invite,
      tapped: tapped,
      near: near,
      hasPick: hasPick,
      collapsed: collapsed,
      located: located,
      pickDistance: pickDistance,
      walking: walking,
    );

    test('ohne Fakt in der Nähe steht die Geschichte unten', () {
      expect(card(open), isTrue);
      expect(card(open, located: false), isTrue);
    });

    test(
      'ohne Einladung, angetippt, im Sammelradius oder ausgeblendet nicht',
      () {
        expect(card(null), isFalse);
        expect(card(open, tapped: true), isFalse);
        expect(card(open, near: true), isFalse);
        expect(
          card(const MapDailyInvite(headline: 'T', hiddenToday: true)),
          isFalse,
        );
        expect(
          card(const MapDailyInvite(headline: 'T', eligible: false)),
          isFalse,
        );
      },
    );

    test('eingeklappte Fakten-Karte bleibt eingeklappt', () {
      expect(
        card(open, hasPick: true, pickDistance: 900, walking: false),
        isFalse,
      );
    });

    test('aufgeklappt: erst ab 600 m oder ohne Schritttempo', () {
      expect(
        card(open, hasPick: true, collapsed: false, pickDistance: 600),
        isFalse,
      );
      expect(
        card(open, hasPick: true, collapsed: false, pickDistance: 601),
        isTrue,
      );
      expect(
        card(
          open,
          hasPick: true,
          collapsed: false,
          pickDistance: 100,
          walking: false,
        ),
        isTrue,
      );
    });

    test('gelesen und ein Fakt da: zurück zur Fakten-Karte', () {
      const MapDailyInvite read = MapDailyInvite(headline: 'T', answered: true);
      expect(
        card(read, hasPick: true, collapsed: false, pickDistance: 900),
        isFalse,
      );
      expect(card(read), isTrue);
    });
  });

  group('mapDailyBubbleFor (P56)', () {
    final DateTime day = DateTime.utc(2026, 12, 18);
    final DateTime now = DateTime(2026, 12, 18, 12);
    final MapDailyInvite munich = MapDailyInvite(
      headline: 'T',
      cityName: 'München',
      day: day,
    );

    MapDailyBubble? bubble(MapDailyInvite invite, MapDailySpeech said) =>
        mapDailyBubbleFor(invite, said: said, now: now);

    test('beim allerersten Mal die Erklärung, auch ohne Stadt', () {
      expect(bubble(open, const MapDailySpeech()), MapDailyBubble.intro);
    });

    test('danach einmal je Tag der Geschichte „Heute“', () {
      final MapDailySpeech yesterday = MapDailySpeech(
        introSeen: true,
        saidOn: DateTime.utc(2026, 12, 17),
      );
      expect(bubble(munich, yesterday), MapDailyBubble.today);
      expect(
        bubble(munich, MapDailySpeech(introSeen: true, saidOn: day)),
        isNull,
      );
    });

    test('die Rätselstadt spricht, eine unbekannte Stadt nicht', () {
      const MapDailySpeech seen = MapDailySpeech(introSeen: true);
      expect(
        bubble(MapDailyInvite(headline: 'T', hidesCity: true, day: day), seen),
        MapDailyBubble.today,
      );
      expect(bubble(MapDailyInvite(headline: 'T', day: day), seen), isNull);
    });

    test('beantwortet: keine Blase, auch nicht die Erklärung', () {
      expect(
        bubble(
          MapDailyInvite(headline: 'T', answered: true, day: day),
          const MapDailySpeech(),
        ),
        isNull,
      );
    });

    test('ohne Server-Tag zählt der Tag am Gerät ab vier Uhr', () {
      const MapDailyInvite noDay = MapDailyInvite(
        headline: 'T',
        cityName: 'München',
      );
      expect(
        bubble(noDay, MapDailySpeech(introSeen: true, saidOn: day)),
        isNull,
      );
      expect(
        mapDailyBubbleFor(
          noDay,
          said: MapDailySpeech(introSeen: true, saidOn: day),
          now: DateTime(2026, 12, 19, 3),
        ),
        isNull,
      );
      expect(
        mapDailyBubbleFor(
          noDay,
          said: MapDailySpeech(introSeen: true, saidOn: day),
          now: DateTime(2026, 12, 19, 4),
        ),
        MapDailyBubble.today,
      );
    });
  });
}
