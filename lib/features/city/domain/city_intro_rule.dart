/// Wann die Einladung zum Stadt-Intro erscheint (P43), `app.jsx:777-813`.
///
/// Spezifikation: `docs/rebuild/p42-p43-staedte.md`.
library;

/// So lange steht die Karte ruhig, bevor die Einladung kommt (`app.jsx:795`).
const Duration cityIntroInviteDelay = Duration(milliseconds: 2500);

/// Bewegt sich die Karte dann noch, wird in diesem Takt neu geschaut.
const Duration cityIntroCameraRetry = Duration(milliseconds: 400);

/// Nach dieser Zeit erscheint die Einladung auch über einer bewegten Karte.
const Duration cityIntroCameraPatience = Duration(seconds: 8);

/// Bis hierhin bietet die letzte Karte den nächsten Fakt an, ausschließend
/// (`screen-city-intro.jsx:160`).
const double cityIntroNearestLimitMeters = 3000;

/// Ob die Einladung für die Stadt, in der jemand steht, jetzt dran ist.
///
/// Alle Bedingungen zugleich. Die Reihenfolge über der Karte ergibt sich
/// daraus: Tutorial, Standort-Erklärkarte, Einladung.
///
/// Eine laufende Schnitzeljagd steht nicht in der Liste, wie in der Quelle.
bool cityIntroInviteAllowed({
  required bool hasIntro,
  required bool seen,
  required bool newcomer,
  required bool tutorialPending,
  required bool mapSettled,
  required bool locationCardShown,
  required bool mapOnTop,
}) =>
    hasIntro &&
    !seen &&
    newcomer &&
    !tutorialPending &&
    mapSettled &&
    !locationCardShown &&
    mapOnTop;
