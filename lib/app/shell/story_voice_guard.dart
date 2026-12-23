/// Wann die App selbst das Vorlesen beendet oder anhält (P131b, J15).
///
/// Der Vortrag überlebt den Wechsel der Seite. Damit er nie ohne Knopf
/// weiterläuft und nie in eine Lage hineinredet, in der er stört, wacht dieser
/// Provider über alles, was die Features nicht voneinander wissen. Die ganze
/// Tabelle steht in `docs/rebuild/nv1-restliste.md`, Abschnitt 10.
///
/// | Was passiert | Was die Stimme tut |
/// |---|---|
/// | Bildschirm gesperrt, App im Hintergrund | hört auf (P39, bis P131g) |
/// | Abmelden oder anderes Konto | hört auf |
/// | Schnitzeljagd beginnt, Rätsel geht auf | hört auf |
/// | Geschichte einer erledigten Station, über der Jagd | spricht weiter |
/// | Audio-Modus wird ausgeschaltet | hört auf |
/// | Seite über den Reitern, ohne Mini-Player | wartet und spricht danach weiter |
library;

import 'dart:async';

import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Nach so langer Zeit auf einer anderen Seite spricht die Stimme nicht mehr
/// von selbst weiter. Wer eine halbe Stunde im Creator war, erschrickt sonst.
/// Der Mini-Player steht dann noch da, angehalten.
const Duration storyVoiceResumeWithin = Duration(minutes: 2);

/// Die Uhr dafür, in Tests ersetzt.
final Provider<Duration Function()> storyVoiceClockProvider =
    Provider<Duration Function()>((ref) {
      final Stopwatch watch = Stopwatch()..start();
      return () => watch.elapsed;
    });

/// Ob [location] ein offenes Rätsel zeigt. Rätsel verraten sich sonst: die
/// Geschichte enthält oft die Antwort. Von der Geschichte einer erledigten
/// Station kommt man auf deren Seite zurück, dort gibt es nichts mehr zu
/// verraten (E-520).
bool _endsStory(Uri location, HuntRun? run) => switch (location.pathSegments) {
  ['puzzle', ...] => true,
  ['hunt', final String index] =>
    run?.stops.elementAtOrNull(int.tryParse(index) ?? 0)?.status ==
        HuntStopStatus.pending,
  _ => false,
};

/// Läuft, solange die App läuft (`FactApp`).
final Provider<void> storyVoiceGuardProvider = Provider<void>((ref) {
  void silence() => reportDetached(
    ref.read(voiceProvider.notifier).stop(),
    origin: 'app.voice.silence',
  );
  void endStory() => reportDetached(
    ref.read(factSpeechProvider.notifier).stop(),
    origin: 'app.voice.end_story',
  );

  ref
    ..listen(appForegroundProvider, (_, bool foreground) {
      if (!foreground) {
        silence();
      }
    })
    ..listen<String?>(authSessionProvider.select((AuthSession s) => s.userId), (
      String? previous,
      String? next,
    ) {
      // Vom Gast zum Konto bleibt alles, wie es ist.
      if (previous != null) {
        silence();
      }
    })
    ..listen(audioModeProvider, (_, bool on) {
      if (!on) {
        silence();
      }
    })
    ..listen(activeHuntProvider.select((ActiveHunt? hunt) => hunt?.startedAt), (
      _,
      DateTime? started,
    ) {
      if (started != null) {
        endStory();
      }
    });

  Duration? waitingSince;
  final GoRouterDelegate delegate = ref.watch(appRouterProvider).routerDelegate;

  void onRoute() {
    if (!ref.mounted || delegate.currentConfiguration.matches.isEmpty) {
      return;
    }
    final RouteMatchBase top = delegate.currentConfiguration.matches.last;
    final FactSpeechStatus story = ref.read(factSpeechProvider);
    final FactSpeechNotifier notifier = ref.read(factSpeechProvider.notifier);
    final Uri location = Uri.parse(top.matchedLocation);
    // Die Geschichte über der Jagd hat ihren eigenen Knopf.
    if (top is ShellRouteMatch ||
        location.pathSegments.firstOrNull == 'hunt-story') {
      final Duration? since = waitingSince;
      waitingSince = null;
      if (since != null &&
          ref.read(storyVoiceClockProvider)() - since <=
              storyVoiceResumeWithin) {
        reportDetached(notifier.resume(), origin: 'app.voice.uncovered');
      }
      return;
    }
    if (_endsStory(location, ref.read(huntRunProvider))) {
      waitingSince = null;
      endStory();
    } else if (story.state == SpeechState.speaking) {
      waitingSince = ref.read(storyVoiceClockProvider)();
      reportDetached(notifier.pause(), origin: 'app.voice.covered');
    }
  }

  // Der Router meldet auch mitten im Aufbau, und dort darf sich kein
  // Provider ändern.
  void onRouteLater() => scheduleMicrotask(onRoute);
  delegate.addListener(onRouteLater);
  ref.onDispose(() => delegate.removeListener(onRouteLater));
});
