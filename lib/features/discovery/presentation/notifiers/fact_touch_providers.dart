/// Wann jemand sich gerade einem Fakt zugewandt hat, für das, was sonst noch
/// auf der Karte offen steht (P107).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Meldet einen Tipp auf einen lebenden Ballon und jedes Sammeln, auch das von
/// selbst beim Ankommen.
///
/// Ein Ereignis und kein Zustand: `factCardTargetProvider` wechselt auch beim
/// bloßen Vorbeilaufen. Tipps auf native Ballons und Gruppen meldet der
/// `MapHost` selbst.
final factTouchesProvider = Provider<FactTouches>((ref) {
  final FactTouches touches = FactTouches();
  ref.onDispose(touches.dispose);
  return touches;
});

/// Siehe [factTouchesProvider].
class FactTouches extends ChangeNotifier {
  /// Jemand hat sich einem Fakt zugewandt.
  void note() => notifyListeners();
}
