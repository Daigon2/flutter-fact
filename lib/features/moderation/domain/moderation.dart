/// Melden und Blockieren (P84), ohne Flutter, Riverpod und Supabase.
///
/// Beide Stores verlangen das für nutzererstellte Inhalte: Geschichten aus
/// dem Creator und Benutzernamen in der Rangliste. Der Server prüft alles
/// (`20261222120000_report_block.sql`); die App wählt nur Ziel und Grund.
library;

/// Was ein Block ausblendet.
enum BlockScope {
  /// Die Geschichten einer Person, nie ihren Platz in der Rangliste.
  stories,

  /// Zeile und Karte in der Rangliste, dazu ihre Kommentare (P129).
  player,
}

/// Was gemeldet oder blockiert wird.
sealed class ModerationTarget {
  const ModerationTarget();

  /// Was ein Block auf dieses Ziel ausblendet.
  BlockScope get scope;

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
  BlockScope get scope => BlockScope.stories;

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
  BlockScope get scope => BlockScope.player;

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

/// Ein Kommentar unter einer Geschichte (P129d). Blockieren trifft die Person,
/// die ihn schrieb: ihr Name stand dabei, anders als bei einer Geschichte
/// verrät der Block also nichts.
final class CommentTarget extends ModerationTarget {
  /// Der Kommentar [commentId].
  const CommentTarget(this.commentId);

  /// Die Kennung des Kommentars.
  final String commentId;

  @override
  BlockScope get scope => BlockScope.player;

  @override
  String get wireType => 'comment';

  @override
  String get wireId => commentId;

  @override
  bool operator ==(Object other) =>
      other is CommentTarget && other.commentId == commentId;

  @override
  int get hashCode => Object.hash(CommentTarget, commentId);
}

/// Das Nutzerfoto an einer Geschichte (P127, F14). Es hat eine eigene Meldung:
/// wer erst die Geschichte meldet, muss danach noch sagen können, dass er auf
/// dem Foto zu sehen ist. Blockieren gibt es dazu nicht, das steht unter der
/// Geschichte.
final class PhotoTarget extends ModerationTarget {
  /// Das Foto [photoId].
  const PhotoTarget(this.photoId);

  /// Die Kennung des Fotos.
  final String photoId;

  @override
  BlockScope get scope => BlockScope.stories;

  @override
  String get wireType => 'photo';

  @override
  String get wireId => photoId;

  @override
  bool operator ==(Object other) =>
      other is PhotoTarget && other.photoId == photoId;

  @override
  int get hashCode => Object.hash(PhotoTarget, photoId);
}

/// Ein eigener Block, wie der Server ihn nennt (P98).
sealed class BlockedEntry {
  const BlockedEntry({required this.blockId});

  /// Die Kennung des Blocks, nicht der Person.
  final String blockId;

  /// Was der Block ausblendet.
  BlockScope get scope;
}

/// Eine Person aus der Rangliste. Ihr Name war beim Blockieren zu sehen.
final class BlockedPlayer extends BlockedEntry {
  /// Der Block [blockId] auf [username].
  const BlockedPlayer({required super.blockId, this.username});

  /// Der heutige Name, `null`, wenn die Person keinen mehr hat.
  final String? username;

  @override
  BlockScope get scope => BlockScope.player;
}

/// Wer eine Geschichte geschrieben hat. Wer das ist, weiß die App nicht, und
/// sie darf es nicht zeigen: der Block merkt sich nur die Geschichte, über die
/// er entstand.
final class BlockedStoryAuthor extends BlockedEntry {
  /// Der Block [blockId] über die Geschichte mit den Titeln [titles].
  const BlockedStoryAuthor({
    required super.blockId,
    this.titles = const <String, String>{},
  });

  /// Die Titel der Geschichte je Sprachkürzel. Leer, wenn es keinen
  /// freigegebenen mehr gibt.
  final Map<String, String> titles;

  @override
  BlockScope get scope => BlockScope.stories;

  /// Der Titel für [languageCode], sonst Deutsch, Englisch oder irgendeiner.
  String? titleIn(String languageCode) => <String?>[
    titles[languageCode],
    titles['de'],
    titles['en'],
    ...titles.values,
  ].nonNulls.where((String title) => title.trim().isNotEmpty).firstOrNull;
}

/// Die Gründe, die der Server annimmt, in der Reihenfolge der Auswahl.
enum ReportReason {
  /// Die meldende Person ist auf dem Foto. Nur für Fotos, blendet es aus.
  depictsMe('depicts_me'),

  /// Das Foto gehört der meldenden Person. Nur für Fotos, blendet es aus.
  myPhoto('my_photo'),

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

  /// Was dort steht, stimmt nicht (P121, E-657). Nur für Geschichten, und für
  /// Fotos, die einen anderen Ort zeigen.
  incorrect('incorrect'),

  /// Etwas anderes.
  other('other');

  const ReportReason(this.wireName);

  /// Der Wert für `p_reason`.
  final String wireName;

  /// Die Gründe, eine Person zu melden, von der man nur den Namen kennt.
  static const List<ReportReason> forPerson = <ReportReason>[
    offensive,
    sexual,
    violence,
    spam,
    impersonation,
    other,
  ];

  /// Die Gründe, die zu [target] passen. Eine Geschichte gibt sich nicht als
  /// jemand aus, ein Name enthält keine privaten Angaben über andere.
  static List<ReportReason> forTarget(ModerationTarget target) =>
      switch (target) {
        StoryTarget() => const <ReportReason>[
          incorrect,
          offensive,
          sexual,
          violence,
          spam,
          personalData,
          other,
        ],
        PlayerTarget() => forPerson,
        // Ein Name steht dabei und freier Text auch. Ob ein Kommentar stimmt,
        // entscheidet niemand.
        CommentTarget() => const <ReportReason>[
          offensive,
          sexual,
          violence,
          spam,
          personalData,
          impersonation,
          other,
        ],
        PhotoTarget() => const <ReportReason>[
          depictsMe,
          myPhoto,
          incorrect,
          offensive,
          sexual,
          violence,
          spam,
          personalData,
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

  /// Angekommen, und das Foto ist jetzt für alle ausgeblendet.
  hidden,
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
/// Alle Methoden werfen [ModerationFailure].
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

  /// Die eigenen Blocks, neueste zuerst.
  Future<List<BlockedEntry>> myBlocks();

  /// Hebt den Block [blockId] auf. Ist er schon weg, gilt das als Erfolg.
  ///
  /// Wer nach einem Fehler noch einmal sendet, nimmt dieselbe [operationId]:
  /// der Server beantwortet sie dann mit dem ersten Ergebnis.
  Future<void> unblock(String blockId, {required String operationId});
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

  @override
  Future<List<BlockedEntry>> myBlocks() async => throw _error;

  @override
  Future<void> unblock(String blockId, {required String operationId}) async =>
      throw _error;
}
