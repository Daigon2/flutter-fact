import 'package:fact_app/services/links/link_opener.dart';

/// [LinkOpener] für Tests: merkt sich jede Adresse und antwortet mit
/// [succeeds].
final class FakeLinkOpener implements LinkOpener {
  /// Erzeugt den Fake. Ohne Angabe gelingt jedes Öffnen.
  FakeLinkOpener({this.succeeds = true});

  /// Ob das Öffnen gelingt.
  bool succeeds;

  /// Jede Adresse, die geöffnet werden sollte, in Reihenfolge.
  final List<Uri> opened = <Uri>[];

  @override
  Future<bool> open(Uri address) async {
    opened.add(address);
    return succeeds;
  }
}
