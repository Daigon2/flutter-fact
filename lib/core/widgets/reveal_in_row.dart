import 'package:fact_app/core/async/detached_work.dart';
import 'package:flutter/widgets.dart';

/// Rollt die Reihe um [context] so, dass er ganz zu sehen ist (E-871).
///
/// Für Reiter und Filter nebeneinander: Der letzte ist am Handy oft
/// angeschnitten. Nur die Reihe rollt, nicht die Seite darum.
void revealInRow(BuildContext context) => reportDetached(
  Scrollable.of(context).position.ensureVisible(
    context.findRenderObject()!,
    alignment: 0.5,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200),
    curve: Curves.easeOut,
  ),
  origin: 'core.reveal_in_row',
);
