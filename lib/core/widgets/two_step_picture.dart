import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lädt ein Bild erst klein, dann groß (F2). Scheitert nur die große Fassung,
/// bleibt die kleine stehen.
final class TwoStepPicture extends ChangeNotifier {
  /// Bereitet das Bild vor, geladen wird erst mit [load].
  TwoStepPicture({required this.small, required this.large});

  /// Die Fassung mit 480 Pixeln.
  final Uri small;

  /// Die Fassung mit 1600 Pixeln.
  final Uri large;

  /// Die beste Fassung, die schon da ist.
  ImageProvider? get shown => _shown;
  ImageProvider? _shown;

  /// Ob beide Fassungen gescheitert sind.
  bool get failed => _failed;
  bool _failed = false;

  bool _disposed = false;

  /// Lädt beide Fassungen nacheinander, auch für einen neuen Versuch.
  Future<void> load(BuildContext context) async {
    _failed = false;
    _tell();
    for (final Uri address in <Uri>[small, large]) {
      final ImageProvider candidate = NetworkImage('$address');
      final bool there = await _fetch(candidate, context);
      if (_disposed || !context.mounted) {
        return;
      }
      if (there) {
        _shown = candidate;
        _tell();
      }
    }
    _failed = _shown == null;
    _tell();
  }

  static Future<bool> _fetch(ImageProvider image, BuildContext context) async {
    bool there = true;
    await precacheImage(image, context, onError: (_, _) => there = false);
    return there;
  }

  void _tell() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
