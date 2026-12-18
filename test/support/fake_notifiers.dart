/// Notifier-Doppelgänger, die mehrere Testdateien brauchen (P20).
library;

import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Sitzung, die immer abgemeldet ist.
class SignedOutSession extends AuthSessionNotifier {
  @override
  AuthSession build() => const AuthSession.signedOut();
}

/// Eine Jagd, die mit [initial] beginnt.
class SeededHuntRunNotifier extends HuntRunNotifier {
  /// Startet mit [initial], `null` heißt keine Jagd.
  SeededHuntRunNotifier(this.initial);

  /// Der Anfangszustand.
  final HuntRun? initial;

  @override
  HuntRun? build() => initial;
}

/// Eine Nachbarschaft, die der Test setzt.
class ProbeProximity extends Notifier<FactProximity> {
  @override
  FactProximity build() => FactProximity.empty;

  /// Setzt die Nachbarschaft.
  void put(FactProximity value) => state = value;
}
