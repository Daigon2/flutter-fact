import 'package:fact_app/services/share/link_sharer.dart';

/// [LinkSharer] für Tests: merkt sich jede Nachricht und antwortet mit
/// [outcome].
final class FakeLinkSharer implements LinkSharer {
  /// Erzeugt den Fake. Ohne Angabe geht das Teilen-Menü auf.
  FakeLinkSharer({this.outcome = ShareOutcome.opened});

  /// Was das Teilen ergibt.
  ShareOutcome outcome;

  /// Jede Nachricht, die geteilt werden sollte, in Reihenfolge.
  final List<ShareMessage> shared = <ShareMessage>[];

  @override
  Future<ShareOutcome> share(ShareMessage message) async {
    shared.add(message);
    return outcome;
  }
}
