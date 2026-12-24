import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob auf der Karte gerade etwas eingerichtet wird (P133, Abschnitt 3).
///
/// Dann gehört die Karte dem Blatt: `AppShell` nimmt die Tab-Leiste weg,
/// `MapTopChrome` Stadt, Coins, Level und Kompass. Der Mini-Player bleibt.
///
/// Gemeldet wird nur über [PlanningModeScope]. Wer den Wert von Hand setzte,
/// müsste an jeden Weg aus dem Blatt heraus denken, auch an die Mitteilung, die
/// eine andere Seite öffnet.
final NotifierProvider<PlanningModeNotifier, bool> planningModeProvider =
    NotifierProvider<PlanningModeNotifier, bool>(PlanningModeNotifier.new);

/// Besitzer von [planningModeProvider].
final class PlanningModeNotifier extends Notifier<bool> {
  /// Wer gerade plant. Beim Wechsel der Seite kann die neue schon da sein,
  /// bevor die alte geht.
  final Set<Object> _planners = <Object>{};

  @override
  bool build() => _planners.isNotEmpty;

  void _report(Object planner, {required bool isPlanning}) {
    if (!ref.mounted) {
      return;
    }
    if (isPlanning) {
      _planners.add(planner);
    } else {
      _planners.remove(planner);
    }
    state = _planners.isNotEmpty;
  }
}

/// Umschließt das Blatt, mit dem geplant wird, und meldet es.
///
/// Es zählt nur, solange [isPlanning] stimmt, dieses Widget lebt und seine Seite
/// oben liegt. Öffnet sich im selben Reiter eine andere Seite, sind Kopf und
/// Leiste zurück, und mit dem Blatt gehen sie wieder. Dialoge und Blätter auf
/// dem Wurzel-Navigator (`useRootNavigator: true`) ändern nichts.
class PlanningModeScope extends ConsumerStatefulWidget {
  /// Erzeugt den Rahmen.
  const PlanningModeScope({
    required this.isPlanning,
    required this.child,
    super.key,
  });

  /// Ob das Blatt offen ist.
  final bool isPlanning;

  /// Das Blatt, oder was sonst an seiner Stelle steht.
  final Widget child;

  @override
  ConsumerState<PlanningModeScope> createState() => _PlanningModeScopeState();
}

class _PlanningModeScopeState extends ConsumerState<PlanningModeScope> {
  late final PlanningModeNotifier _mode;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    _mode = ref.read(planningModeProvider.notifier);
  }

  /// Erst nach dem Aufbau: mitten darin darf niemand einen Provider ändern.
  void _report(bool isPlanning) {
    if (_reported == isPlanning) {
      return;
    }
    _reported = isPlanning;
    scheduleMicrotask(() => _mode._report(this, isPlanning: isPlanning));
  }

  @override
  void dispose() {
    _report(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _report(widget.isPlanning && (ModalRoute.isCurrentOf(context) ?? true));
    return widget.child;
  }
}
