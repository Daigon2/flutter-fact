/// Was einem Spaziergang passieren kann (P147).
///
/// Jedes Ereignis bringt seine Zeit mit. Die Regeln lesen nie selbst eine Uhr.
library;

import 'package:fact_app/features/walk/domain/walk_place.dart';

/// Ein Ereignis.
sealed class WalkEvent {
  /// Erzeugt das Ereignis zur Zeit [at].
  const WalkEvent(this.at);

  /// Wann es passiert ist.
  final DateTime at;
}

/// „Losspazieren“.
final class WalkStarted extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkStarted(super.at);
}

/// Der Knopf zum Beenden.
final class WalkStopped extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkStopped(super.at);
}

/// Eine Ortung, dazu die Geschichten, die gerade offen sind.
final class WalkLocated extends WalkEvent {
  /// Erzeugt das Ereignis.
  WalkLocated(this.fix, this.open) : super(fix.measuredAt);

  /// Die Ortung.
  final WalkFix fix;

  /// Alle Geschichten der Stadt, die noch nicht eingesammelt sind und die sich
  /// melden dürfen. Lesen geht überall und nimmt keine heraus. Gräber und
  /// Friedhöfe gehören nicht dazu.
  final Iterable<WalkStory> open;
}

/// Zeit ist vergangen, ohne dass etwas anderes geschah.
///
/// Schläft die Ortung, kommt sonst nichts, und der Spaziergang endete nie. Ein
/// Ruf alle paar Minuten reicht, dazu einer, wenn FACT wieder läuft.
final class WalkTimePassed extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkTimePassed(super.at);
}

/// Der Akku steht bei [percent].
final class WalkBatteryReported extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkBatteryReported(super.at, this.percent);

  /// Von 0 bis 100.
  final int percent;
}

/// Jemand sieht FACT: beim Öffnen, beim Tipp auf eine Meldung, und bei jeder
/// Meldung, während FACT ohnehin offen ist. Sonst verstummte es mitten auf der
/// Karte.
final class WalkAppOpened extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkAppOpened(super.at);
}

/// Die Geschichte [storyId] wurde geöffnet.
///
/// Das zählt als Reaktion und wird an ihrem Eintrag in der Liste des Tages
/// vermerkt. Offen bleibt sie trotzdem, bis [WalkStoryCollected] kommt.
final class WalkStoryRead extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkStoryRead(super.at, this.storyId);

  /// Die Nummer des Fakts.
  final int storyId;
}

/// Die Geschichte [storyId] ist eingesammelt, egal an welchem Gerät.
final class WalkStoryCollected extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkStoryCollected(super.at, this.storyId);

  /// Die Nummer des Fakts.
  final int storyId;
}

/// „Ruhe für heute“.
final class WalkQuietRequested extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkQuietRequested(super.at);
}

/// „Wieder vibrieren“.
final class WalkVibrationRequested extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkVibrationRequested(super.at);
}

/// Die leise Erinnerung am Abend wurde gezeigt.
final class WalkEveningReminded extends WalkEvent {
  /// Erzeugt das Ereignis.
  const WalkEveningReminded(super.at);
}
