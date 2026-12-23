import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob im Reisebuch gerade eine Buchseite offen ist (P123, E-82).
///
/// `AppShell` nimmt dann die Reiter weg, wie die Quelle mit
/// `{view !== 'reader' && <TabBar …>}`. Geschrieben wird der Wert von der
/// Route des Reisebuchs; das Feature selbst kennt die Shell nicht.
final NotifierProvider<ReadingModeNotifier, bool> readingModeProvider =
    NotifierProvider<ReadingModeNotifier, bool>(ReadingModeNotifier.new);

/// Besitzer von [readingModeProvider].
final class ReadingModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Meldet, ob gelesen wird.
  void report(bool reading) => state = reading;
}
