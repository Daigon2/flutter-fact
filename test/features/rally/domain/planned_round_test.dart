import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/guest_match.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('T122: der Termin steht wie auf der Uhr der Stadt', () {
    test('auch in der Nacht der Zeitumstellung und am Monatsanfang', () {
      final RoundAppointment night = RoundAppointment(
        DateTime(2027, 3, 28, 23, 59),
        minuteOfDay: 2 * 60 + 30,
      );
      expect(night.day, DateTime.utc(2027, 3, 28));
      expect((night.hour, night.minute), (2, 30));
      final RoundAppointment july = RoundAppointment(
        DateTime.utc(2027, 7),
        minuteOfDay: 2 * 60,
      );
      expect((july.day.day, july.hour, july.minute), (1, 2, 0));
    });

    test('Tage zählt der Kalender der Stadt, nicht der des Handys', () {
      // In New York ist noch Samstag, in der Stadt schon Sonntag.
      const PlannedRound round = PlannedRound(
        settings: RoundSettings(title: 'x', teamCount: 2),
        place: '',
        cityOffset: Duration(hours: 1),
      );
      final DateTime today = round.todayAt(DateTime.utc(2027, 1, 16, 23, 30));
      expect(today, DateTime.utc(2027, 1, 17));
      expect(RoundAppointment(DateTime(2027, 1, 18)).daysFrom(today), 1);
      expect(RoundAppointment(DateTime(2027, 1, 16)).daysFrom(today), -1);
    });

    test('vorbei ist eine Uhrzeit, sobald sie schlägt, ein Tag erst am '
        'nächsten (E-869)', () {
      const PlannedRound round = PlannedRound(
        settings: RoundSettings(title: 'x', teamCount: 2),
        place: '',
        cityOffset: Duration(hours: 1),
      );
      final DateTime cityNow = round.cityTimeAt(
        DateTime.utc(2027, 1, 16, 18, 25, 59),
      );
      bool isPast(int day, [int? minute]) => RoundAppointment(
        DateTime(2027, 1, day),
        minuteOfDay: minute,
      ).isPast(cityNow);

      expect(isPast(16, 10 * 60), isTrue);
      expect(isPast(16, 19 * 60 + 25), isTrue);
      expect(isPast(16, 19 * 60 + 26), isFalse);
      expect(isPast(16), isFalse);
      expect(isPast(15), isTrue);
      expect(isPast(15, 23 * 60), isTrue);
      expect(isPast(17, 0), isFalse);
    });

    test('der nächste zuerst, am selben Tag die ohne Uhrzeit zuletzt', () {
      final DateTime day = DateTime(2027, 5, 15);
      final RoundAppointment noon = RoundAppointment(day, minuteOfDay: 720);
      final RoundAppointment open = RoundAppointment(day);
      final RoundAppointment before = RoundAppointment(DateTime(2027, 5, 14));
      expect(<RoundAppointment>[open, noon, before]..sort(), <Object>[
        before,
        noon,
        open,
      ]);
      expect(noon, RoundAppointment(day, minuteOfDay: 720));
      expect(noon, isNot(open));
    });
  });

  test('etwa vier Leute in jedes Team', () {
    expect(<int>[2, 5, 10, 14, 20, 31, 60].map(teamsFor), <int>[
      2,
      2,
      3,
      4,
      5,
      8,
      8,
    ]);
  });

  group('wer auf der Liste gemeint ist', () {
    String? find(List<String> list, String typed) {
      final GuestMatch? match = matchGuest(list, typed);
      return match == null ? null : list[match.index];
    }

    test('gleich ist gleich, auch mit Akzent, Leerzeichen und groß', () {
      expect(find(<String>['René', 'Mia'], ' rene '), 'René');
      expect(find(<String>['Lea  Ott'], 'lea ott'), 'Lea  Ott');
      expect(find(<String>['Jana', 'Jane'], 'Jane'), 'Jane');
    });

    test('ein Tippfehler ab vier Zeichen, wenn nur einer passt', () {
      expect(find(<String>['Sophie'], 'Sophi'), 'Sophie');
      expect(find(<String>['Sophie'], 'Sopphie'), 'Sophie');
      expect(find(<String>['Sophie'], 'Sofie'), isNull);
      expect(find(<String>['Tom'], 'Tim'), isNull);
      expect(find(<String>['Jana', 'Jane'], 'Janx'), isNull);
    });

    test('der Vorname, wenn er einmal vorkommt', () {
      expect(find(<String>['Lisa Müller', 'Tom B'], 'Lisa'), 'Lisa Müller');
      expect(find(<String>['Lisa Müller', 'Lisa Maier'], 'Lisa'), isNull);
      expect(find(<String>['Lisa Müller'], ''), isNull);
    });
  });
}
