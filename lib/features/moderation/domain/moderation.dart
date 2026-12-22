/// Melden und Blockieren (P84), ohne Flutter, Riverpod und Supabase.
///
/// Beide Stores verlangen das für nutzererstellte Inhalte: Geschichten aus
/// dem Creator und Benutzernamen in der Rangliste. Der Server prüft alles
/// (`20261222120000_report_block.sql`); die App wählt nur Ziel und Grund.
library;

/// Was gemeldet oder blockiert wird.
sealed class ModerationTarget {
  const ModerationTarget();

  /// Die Zielart, wie der Server sie erwartet.
  String get wireType;

  /// Die Kennung, wie der Server sie erwartet.
  String get wireId;
}

/// Eine veröffentlichte Geschichte. Blockieren trifft ihre Verfasserin, und
/// zwar nur ihre Geschichten, nie ihren Platz in der Rangliste: sonst verriete
/// der Block, wer die Geschichte geschrieben hat.
final class StoryTarget extends ModerationTarget {
  /// Die Geschichte mit der Fakt-ID [factId].
  const StoryTarget(this.factId);

  /// Die ID des Fakts.
  final int factId;

  @override
  String get wireType => 'fact';

  @override
  String get wireId => '$factId';

  @override
  bool operator ==(Object other) =>
      other is StoryTarget && other.factId == factId;

  @override
  int get hashCode => Object.hash(StoryTarget, factId);
}

/// Eine Spielerin aus der Rangliste. Blockieren blendet Zeile und Karte aus.
final class PlayerTarget extends ModerationTarget {
  /// Die Spielerin mit der öffentlichen Kennung [handle].
  const PlayerTarget(this.handle);

  /// Die öffentliche Kennung, nicht die Konto-ID.
  final String handle;

  @override
  String get wireType => 'player';

  @override
  String get wireId => handle;

  @override
  bool operator ==(Object other) =>
      other is PlayerTarget && other.handle == handle;

  @override
  int get hashCode => Object.hash(PlayerTarget, handle);
}

/// Die Gründe, die der Server annimmt, in der Reihenfolge der Auswahl.
enum ReportReason {
  /// Beleidigend, hetzerisch oder herabsetzend.
  offensive('offensive'),

  /// Sexueller Inhalt.
  sexual('sexual'),

  /// Gewalt oder Extremismus.
  violence('violence'),

  /// Werbung oder Spam.
  spam('spam'),

  /// Private Angaben über andere.
  personalData('personal_data'),

  /// Gibt sich als jemand anderes aus, etwa als FACT-Team.
  impersonation('impersonation'),

  /// Etwas anderes.
  other('other');

  const ReportReason(this.wireName);

  /// Der Wert für `p_reason`.
  final String wireName;

  /// Die Gründe, die zu [target] passen. Eine Geschichte gibt sich nicht als
  /// jemand aus, ein Name enthält keine privaten Angaben über andere.
  static List<ReportReason> forTarget(ModerationTarget target) =>
      switch (target) {
        StoryTarget() => const <ReportReason>[
          offensive,
          sexual,
          violence,
          spam,
          personalData,
          other,
        ],
        PlayerTarget() => const <ReportReason>[
          offensive,
          sexual,
          violence,
          spam,
          impersonation,
          other,
        ],
      };
}

/// Höchstlänge der Begründung, gleich der Grenze auf dem Server.
const int reportDetailsMaxLength = 500;

/// Wie eine Meldung ausging.
enum ReportOutcome {
  /// Neu angelegt.
  reported,

  /// Dieses Konto hatte das Ziel schon gemeldet, die Meldung ist noch offen.
  alreadyReported,
}

/// Warum Melden oder Blockieren nicht ging.
enum ModerationFailureKind {
  /// Ohne Konto geht beides nicht (`42501`).
  accountRequired,

  /// Zu viele Meldungen oder Blocks (`54000`).
  limitReached,

  /// Die Funktion fehlt auf dem Server (`PGRST202`): der Serverteil ist noch
  /// nicht eingespielt.
  notAvailableYet,

  /// Das Ziel gibt es nicht mehr (`22023`), etwa weil die Geschichte
  /// archiviert ist.
  targetGone,

  /// Kein Netz oder eine unlesbare Antwort.
  unavailable,
}

/// Melden oder Blockieren ist gescheitert.
final class ModerationFailure implements Exception {
  /// Erzeugt den Fehler.
  const ModerationFailure(this.kind, [this.code = '']);

  /// Was der Nutzer daraus machen kann.
  final ModerationFailureKind kind;

  /// Ein kurzer Code für die Diagnose.
  final String code;

  @override
  String toString() => 'ModerationFailure(${kind.name}, $code)';
}

/// Der Server-Vertrag für Melden und Blockieren.
///
/// Beide Methoden werfen [ModerationFailure].
abstract interface class ModerationRepository {
  /// Meldet [target] mit [reason] und optionaler Begründung [details].
  Future<ReportOutcome> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  });

  /// Blockiert, wer hinter [target] steht. Noch einmal blockieren ändert
  /// nichts.
  Future<void> block(ModerationTarget target);
}

/// Der Standard, solange `bootstrap()` keinen Adapter einsetzt.
const ModerationRepository unavailableModerationRepository =
    _UnavailableModerationRepository();

class _UnavailableModerationRepository implements ModerationRepository {
  const _UnavailableModerationRepository();

  static const ModerationFailure _error = ModerationFailure(
    ModerationFailureKind.unavailable,
    'moderation_repository_not_configured',
  );

  @override
  Future<ReportOutcome> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) async => throw _error;

  @override
  Future<void> block(ModerationTarget target) async => throw _error;
}
