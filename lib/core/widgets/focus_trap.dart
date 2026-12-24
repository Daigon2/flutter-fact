import 'package:flutter/widgets.dart';

/// Hält die Tab-Taste in [child], solange es über einer Seite liegt, ohne eine
/// eigene Route zu sein (E-874). Das Gegenstück zu `BlockSemantics`.
class FocusTrap extends StatefulWidget {
  /// Erzeugt ihn.
  const FocusTrap({required this.child, super.key});

  /// Was darüber liegt.
  final Widget child;

  @override
  State<FocusTrap> createState() => _FocusTrapState();
}

class _FocusTrapState extends State<FocusTrap> {
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'FocusTrap',
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scope.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FocusScope(node: _scope, child: widget.child);
}
