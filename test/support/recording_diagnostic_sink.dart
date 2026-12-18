/// Ein Diagnose-Empfänger, der mitschreibt (P20).
///
/// Stand vorher als `RecordingSink`, `_RecordingSink` oder
/// `RecordingDiagnosticSink` in vierzehn Testdateien, in zwei Fassungen, die
/// sich nur im Getter [RecordingDiagnosticSink.names] unterschieden.
library;

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';

/// Hält jede gemeldete [DiagnosticEvent] fest.
class RecordingDiagnosticSink implements DiagnosticSink {
  /// Alles, was gemeldet wurde, in der Reihenfolge des Eingangs.
  final List<DiagnosticEvent> events = <DiagnosticEvent>[];

  @override
  void report(DiagnosticEvent event) => events.add(event);

  /// Die Namen der Ereignisse, in derselben Reihenfolge.
  List<String> get names =>
      events.map((DiagnosticEvent event) => event.name).toList();
}
