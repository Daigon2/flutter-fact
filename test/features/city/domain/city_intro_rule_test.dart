import 'package:fact_app/features/city/domain/city_intro_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Regel „Einladung zeigen“, `app.jsx:777-813`. Jede Bedingung kippt hier
/// einmal allein: so fällt jede einzeln gestrichene auf.
void main() {
  bool allowed({
    bool hasIntro = true,
    bool seen = false,
    bool newcomer = true,
    bool tutorialPending = false,
    bool mapSettled = true,
    bool locationCardShown = false,
    bool mapOnTop = true,
  }) => cityIntroInviteAllowed(
    hasIntro: hasIntro,
    seen: seen,
    newcomer: newcomer,
    tutorialPending: tutorialPending,
    mapSettled: mapSettled,
    locationCardShown: locationCardShown,
    mapOnTop: mapOnTop,
  );

  test('erlaubt, wenn alles zusammenkommt', () {
    expect(allowed(), isTrue);
  });

  test('nicht in einer Stadt ohne Intro', () {
    expect(allowed(hasIntro: false), isFalse);
  });

  test('nicht, wenn die Stadt auf dem Gerät schon dran war', () {
    expect(allowed(seen: true), isFalse);
  });

  test('nur für Neulinge', () {
    expect(allowed(newcomer: false), isFalse);
  });

  test('erst das Tutorial', () {
    expect(allowed(tutorialPending: true), isFalse);
  });

  test('erst wenn die Karte steht', () {
    expect(allowed(mapSettled: false), isFalse);
  });

  test('erst die Standort-Erklärkarte', () {
    expect(allowed(locationCardShown: true), isFalse);
  });

  test('nicht, solange etwas über der Karte liegt', () {
    expect(allowed(mapOnTop: false), isFalse);
  });

  test('die Wartezeiten der Quelle', () {
    expect(cityIntroInviteDelay, const Duration(milliseconds: 2500));
    expect(cityIntroCameraRetry, const Duration(milliseconds: 400));
    expect(cityIntroCameraPatience, const Duration(seconds: 8));
    expect(cityIntroNearestLimitMeters, 3000);
  });
}
