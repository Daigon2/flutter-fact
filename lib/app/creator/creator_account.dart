/// Was der Creator über das eigene Konto wissen muss (P111).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`: der
/// Benutzername gehört `identity`, der Münzstand `progression`, die Geschichte
/// `creator`.
library;

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Für `creatorUsernameProvider`: der Benutzername des angemeldeten Kontos.
AsyncValue<String?> creatorUsernameOf(Ref ref) =>
    switch (ref.watch(creatorAccountProvider)) {
      final String account => ref.watch(ownUsernameProvider(account)),
      null => const AsyncData<String?>(null),
    };

/// Für `storyDecidedProvider`: liest den Münzstand neu.
void Function(String account) storyDecidedOf(Ref ref) =>
    (String account) => ref.invalidate(progressProvider(account));
