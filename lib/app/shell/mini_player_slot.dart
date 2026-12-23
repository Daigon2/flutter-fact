import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:flutter/widgets.dart';

/// Der Platz des Mini-Players, direkt über der Tab-Leiste.
///
/// ## Eine bewusste Abweichung
///
/// In der PWA schwebt der Player über dem Inhalt (`position: absolute`,
/// `bottom: 64`, `zIndex: 200`) und überlappt dabei die oberen 14 Pixel der
/// Tab-Leiste, die von 14 bis 78 reicht. Hier sitzt er statt dessen als
/// Zeile über der Leiste im unteren Rahmen des `Scaffold`.
///
/// Grund: so zählt seine Höhe automatisch in den unteren Freiraum, den
/// scrollende Seiten bekommen (siehe `AppShell`). Ein überlagernder Player
/// verdeckt sonst die letzte Zeile jeder Liste, und jede künftige Seite müsste
/// von ihm wissen. Wer die Überlappung der PWA doch will, ändert das in
/// `AppShell` und nicht in jeder Seite.
///
/// Über der Shell (Kiosk, Creator, Anmeldung) gibt es ihn nicht, siehe
/// `story_voice_guard.dart`.
class MiniPlayerSlot extends StatelessWidget {
  /// Erzeugt den Platz.
  const MiniPlayerSlot({super.key});

  @override
  Widget build(BuildContext context) => const StoryPlayerBar();
}
