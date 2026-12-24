import 'package:fact_app/features/rally/domain/plan_rules.dart';

/// Warum sich eine Gruppe trifft. Danach fragt der Planer zuerst (J240).
enum PlanOccasion {
  /// Ein Geburtstag.
  birthday(RallyAudience.adults),

  /// Eine Firma oder ein Verein.
  company(RallyAudience.adults),

  /// Ein Junggesellenabschied.
  bachelorParty(RallyAudience.bachelorParty),

  /// Eine Klasse oder Kinder. Es gilt das Tempo der Kleineren: Zu früh fertig
  /// ärgert niemanden, zu spät zurück schon.
  kids(RallyAudience.kids),

  /// Einfach so.
  justSo(RallyAudience.adults);

  const PlanOccasion(this.audience);

  /// Für wen das Tempo und die Zahl der Stationen gelten.
  final RallyAudience audience;
}
