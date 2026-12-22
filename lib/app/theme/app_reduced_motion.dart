import 'package:flutter/widgets.dart';

/// Reicht „Bewegung reduzieren“ vom iPhone an die ganze App weiter (P98,
/// E-273).
///
/// Alle Animationen der App fragen `MediaQuery.disableAnimationsOf`. Den Wert
/// setzt Flutter nur aus `AccessibilityFeatures.disableAnimations`, und das
/// meldet Android. iOS meldet dieselbe Einstellung als `reduceMotion`, und
/// davon weiß `MediaQuery` nichts. Ohne diese Stelle liefe auf dem iPhone
/// alles weiter.
class AppReducedMotion extends StatefulWidget {
  /// Legt sich um [child].
  const AppReducedMotion({required this.child, super.key});

  /// Alles, was die Einstellung achten soll.
  final Widget child;

  @override
  State<AppReducedMotion> createState() => _AppReducedMotionState();
}

class _AppReducedMotionState extends State<AppReducedMotion>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// `MediaQuery` baut bei `reduceMotion` nicht neu, weil es den Wert nicht
  /// führt.
  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData data = MediaQuery.of(context);
    // `MediaQuery` steht immer im Baum, wie bei `AppTextScale`: käme er erst
    // mit der Umschaltung dazu, verlöre alles darunter seinen Zustand.
    return MediaQuery(
      data: data.copyWith(
        disableAnimations:
            data.disableAnimations ||
            View.of(
              context,
            ).platformDispatcher.accessibilityFeatures.reduceMotion,
      ),
      child: widget.child,
    );
  }
}
