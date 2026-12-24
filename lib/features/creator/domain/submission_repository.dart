/// Einreichungen des eigenen Kontos auf dem Server (P66).
library;

import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';

/// Der Zustand einer Einreichung, `app.fact_submissions.state`.
enum SubmissionState {
  /// Gespeichert, aber nicht eingereicht.
  draft,

  /// Eingereicht, wartet auf die Redaktion.
  submitted,

  /// Freigegeben.
  approved,

  /// Abgelehnt.
  rejected,

  /// Zurückgezogen.
  withdrawn;

  /// Der Zustand zu [name], `null` bei einem unbekannten.
  static SubmissionState? ofName(Object? name) {
    for (final SubmissionState state in values) {
      if (state.name == name) {
        return state;
      }
    }
    return null;
  }
}

/// Was der Server nach einem Schreibbefehl bestätigt.
final class SubmissionReceipt {
  /// Erzeugt die Bestätigung.
  const SubmissionReceipt({
    required this.submissionId,
    required this.state,
    required this.version,
  });

  /// Kennung der Einreichung.
  final String submissionId;

  /// Ihr Zustand danach.
  final SubmissionState state;

  /// Ihr Stand danach, für den nächsten Befehl.
  final int version;
}

/// Die neue Fassung einer zurückgegebenen Geschichte (P110).
typedef StorySuccessor = ({String id, SubmissionState state});

/// Wann und warum die Redaktion eine erschienene Geschichte von der Karte nahm
/// (P121, E-653). `reason` fehlt, wenn der Server keinen nennt.
typedef StoryTakedown = ({DateTime? at, String? reason});

/// Eine eigene Einreichung für „Meine Geschichten“.
final class MySubmission {
  /// Erzeugt den Eintrag.
  const MySubmission({
    required this.id,
    required this.state,
    required this.createdAt,
    this.title,
    this.reviewNote,
    this.categoryId,
    this.place,
    this.isReadable = false,
    this.revisedBy,
    this.takenDown,
  });

  /// Kennung.
  final String id;

  /// Zustand.
  final SubmissionState state;

  /// Wann angelegt.
  final DateTime createdAt;

  /// Titel aus dem Entwurf, `null` ohne.
  final String? title;

  /// Begründung der Ablehnung; der Server gibt sie nur bei `rejected` heraus.
  final String? reviewNote;

  /// Kennung der Kategorie, `null` ohne.
  final String? categoryId;

  /// Der Ort, `null` wenn er fehlt oder nur zur Hälfte da ist.
  final StoryPlace? place;

  /// Ob man sie öffnen und überarbeiten kann. Das geht erst mit dem Server aus
  /// P108; davor bleibt „Meine Geschichten“ eine Liste.
  final bool isReadable;

  /// Die neue Fassung, `null` ohne und bei einem Server vor P110. Zurückgezogene
  /// nennt der Server nicht.
  final StorySuccessor? revisedBy;

  /// Gesetzt, wenn sie erschienen war und nicht mehr auf der Karte steht. Der
  /// Server lässt [state] dabei auf `approved`. Vor P121 immer `null`.
  final StoryTakedown? takenDown;

  /// Ob sie heute auf der Karte steht.
  bool get isPublished =>
      state == SubmissionState.approved && takenDown == null;

  /// Ob sie zurückkam und noch niemand an einer neuen Fassung sitzt. Der Server
  /// lehnt eine zweite ab.
  bool get canRevise =>
      isReadable && state == SubmissionState.rejected && revisedBy == null;

  /// Ob sie gespeichert, aber nie abgeschickt wurde und man hier weiterschreiben
  /// oder sie löschen kann.
  bool get isUnsent => isReadable && state == SubmissionState.draft;

  /// Dieselbe, ohne die neue Fassung.
  MySubmission get withoutSuccessor => MySubmission(
    id: id,
    state: state,
    createdAt: createdAt,
    title: title,
    reviewNote: reviewNote,
    categoryId: categoryId,
    place: place,
    isReadable: isReadable,
  );

  /// Ob sie als blasser Ballon auf die Karte gehört: bei der Redaktion und mit
  /// Ort. Nach der Freigabe steht dort der Fakt.
  bool get isWaitingOnMap =>
      state == SubmissionState.submitted && place != null;
}

/// Eine eigene Geschichte zum Lesen, so wie sie eingereicht wurde.
final class MyStory {
  /// Erzeugt sie.
  const MyStory({
    required this.id,
    required this.state,
    required this.title,
    required this.body,
    this.languageCode,
    this.categoryId,
    this.source = '',
    this.place,
    this.reviewNote,
    this.revisedBy,
    this.revisesId,
    this.saved,
    this.factId,
    this.showsAuthorName = false,
    this.takenDown,
    this.published,
  });

  /// Kennung der Einreichung.
  final String id;

  /// Zustand.
  final SubmissionState state;

  /// Titel.
  final String title;

  /// Text.
  final String body;

  /// Sprache des Textes.
  final String? languageCode;

  /// Kennung der Kategorie, `null` ohne.
  final String? categoryId;

  /// Quelle, leer ohne.
  final String source;

  /// Der Ort.
  final StoryPlace? place;

  /// Was die Redaktion dazu schrieb, nur bei `rejected`.
  final String? reviewNote;

  /// Siehe [MySubmission.revisedBy].
  final StorySuccessor? revisedBy;

  /// Welche zurückgegebene sie überarbeitet, `null` ohne.
  final String? revisesId;

  /// Nutzlast und Stand auf dem Server, zum Weiterschreiben. Nur bei `draft`.
  final ({String payload, int version})? saved;

  /// Der Fakt, der daraus wurde, `null` bis zur Freigabe und vor P108.
  final int? factId;

  /// Ob der eigene Name dabeisteht: nach der Freigabe, was heute gilt, davor,
  /// was beim Einreichen gewählt war (P111).
  final bool showsAuthorName;

  /// Siehe [MySubmission.takenDown].
  final StoryTakedown? takenDown;

  /// Wie sie heute auf der Karte steht, in der Sprache des Textes. `null` vor
  /// der Freigabe und bei einem Server vor P121.
  final PublishedStory? published;

  /// Siehe [MySubmission.isPublished].
  bool get isPublished =>
      state == SubmissionState.approved && takenDown == null;

  /// Ob die Redaktion am Wortlaut etwas geändert hat.
  bool get isEdited => switch (published) {
    final PublishedStory now =>
      now.title != title ||
          now.body != body ||
          (source.isNotEmpty && now.source != source),
    null => false,
  };

  /// Dieselbe, wie alle anderen sie lesen.
  MyStory get asPublished => switch (published) {
    final PublishedStory now => MyStory(
      id: id,
      state: state,
      title: now.title,
      body: now.body,
      languageCode: languageCode,
      categoryId: now.categoryId ?? categoryId,
      source: now.source,
      place: place,
      reviewNote: reviewNote,
      revisedBy: revisedBy,
      revisesId: revisesId,
      saved: saved,
      factId: factId,
      showsAuthorName: showsAuthorName,
      takenDown: takenDown,
      published: published,
    ),
    null => this,
  };
}

/// Was an einer erschienenen Geschichte steht (P121, E-659).
typedef PublishedStory = ({
  String title,
  String body,
  String source,
  String? categoryId,
});

/// Warum ein Aufruf nicht ging.
enum SubmissionFailureKind {
  /// Ohne Konto, oder die Sitzung gehört inzwischen einem anderen.
  account,

  /// Der Server lehnt den Inhalt ab (`22023`).
  invalid,

  /// Der Stand hat sich geändert (`40001`).
  conflict,

  /// Zu der zurückgegebenen Geschichte gibt es schon eine neue Fassung (`23505`,
  /// P110).
  superseded,

  /// Die Redaktion hat sie inzwischen zurückgegeben (P112).
  returned,

  /// Der Server findet Text oder Titel zu kurz (`23514`, P121).
  tooShort,

  /// Heute gehen keine weiteren mehr hinaus (`54000`, P121).
  limitReached,

  /// Netz weg oder Antwort unlesbar.
  unavailable,

  /// Der Platz für das Foto ist verfallen (P127). Der nächste Versuch beginnt
  /// nur das Foto neu, siehe `_Sending`.
  photoExpired,

  /// Dieses Foto nimmt der Server nicht (P127).
  photoRefused,

  /// Heute gehen keine weiteren Fotos hinaus (`54000`, P127).
  photoLimit,

  /// Die Datei liegt nicht mehr am Handy (P127).
  photoMissing,

  /// Fotos sind gerade aus: der Schalter in der App, oder der Server kennt sie
  /// noch nicht (P127).
  photoOff;

  /// Ob es am Foto liegt. Dann entscheidet der Mensch, wie es ohne dieses Bild
  /// weitergeht; still ohne Foto geht nichts hinaus (E-406).
  bool get isAboutPhoto => switch (this) {
    photoRefused || photoLimit || photoMissing || photoOff => true,
    _ => false,
  };
}

/// Ein Aufruf ging nicht.
final class SubmissionFailure implements Exception {
  /// Erzeugt den Fehler.
  const SubmissionFailure(this.kind, [this.detail = '']);

  /// Art.
  final SubmissionFailureKind kind;

  /// Für das Protokoll.
  final String detail;

  @override
  String toString() => 'SubmissionFailure(${kind.name} $detail)';
}

/// Was der Creator vom Server braucht.
abstract interface class SubmissionRepository {
  /// `save_submission`: legt an ([submissionId] `null`, [expectedVersion] 0)
  /// oder ändert einen Entwurf.
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  });

  /// `transition_submission` mit `submit`.
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  });

  /// Wo die Einreichung [submissionId] gerade steht.
  Future<SubmissionReceipt> status(
    String account, {
    required String submissionId,
  });

  /// `transition_submission` mit `withdraw`.
  Future<SubmissionReceipt> withdraw(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  });

  /// Die eigenen Einreichungen, neueste zuerst.
  Future<List<MySubmission>> mine(String account);

  /// Die eigenen, die als blasser Ballon auf die Karte gehören. Leer, solange
  /// der Server in der Liste keinen Ort nennt.
  Future<List<MySubmission>> waiting(String account);

  /// Eine eigene Einreichung mit Text.
  Future<MyStory> story(String account, String id);

  /// `get_story_terms`: ob der Server den Namen kennt und wie viele Münzen eine
  /// Freigabe bringt. Fehlt die Funktion, scheitert der Aufruf.
  Future<StoryTerms> terms(String account);

  /// `set_story_author_name` für die eigene, schon erschienene Geschichte
  /// [factId]. Liefert, was der Server bestätigt.
  Future<bool> setAuthorName(
    String account, {
    required int factId,
    required bool isShown,
    required String operation,
  });
}

/// Platzhalter, bis die Komposition den echten Adapter einsetzt.
const SubmissionRepository unavailableSubmissionRepository =
    _UnavailableSubmissionRepository();

class _UnavailableSubmissionRepository implements SubmissionRepository {
  const _UnavailableSubmissionRepository();

  static const SubmissionFailure _failure = SubmissionFailure(
    SubmissionFailureKind.unavailable,
    'submission_repository_not_configured',
  );

  @override
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  }) async => throw _failure;

  @override
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) async => throw _failure;

  @override
  Future<SubmissionReceipt> status(
    String account, {
    required String submissionId,
  }) async => throw _failure;

  @override
  Future<SubmissionReceipt> withdraw(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) async => throw _failure;

  @override
  Future<List<MySubmission>> mine(String account) async => throw _failure;

  @override
  Future<List<MySubmission>> waiting(String account) async => throw _failure;

  @override
  Future<MyStory> story(String account, String id) async => throw _failure;

  @override
  Future<StoryTerms> terms(String account) async => throw _failure;

  @override
  Future<bool> setAuthorName(
    String account, {
    required int factId,
    required bool isShown,
    required String operation,
  }) async => throw _failure;
}

/// Ein erstes Speichern, dessen Antwort fehlt (E-345). Mit derselben Kennung und
/// demselben Inhalt noch einmal geschickt, nennt der Server die Einreichung.
typedef LostSave = ({String operation, String payload});

/// Wo der Entwurf am Gerät liegt, je Konto.
abstract interface class CreatorDraftStore {
  /// Der Entwurf von [account], `null` ohne.
  Map<String, Object?>? read(String account);

  /// Ersetzt ihn; `null` entfernt ihn.
  Future<void> write(String account, Map<String, Object?>? draft);

  /// Verworfene Einreichungen, die der Server noch zurückziehen soll (P110).
  Set<String> readDiscarded(String account);

  /// Ersetzt sie; leer entfernt sie.
  Future<void> writeDiscarded(String account, Set<String> ids);

  /// Verworfene Entwürfe, deren Nummer die App nie erfahren hat (E-345).
  List<LostSave> readLostSaves(String account);

  /// Ersetzt sie; leer entfernt sie.
  Future<void> writeLostSaves(String account, List<LostSave> saves);
}

/// Im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryCreatorDraftStore implements CreatorDraftStore {
  final Map<String, Map<String, Object?>> _drafts =
      <String, Map<String, Object?>>{};
  final Map<String, Set<String>> _discarded = <String, Set<String>>{};
  final Map<String, List<LostSave>> _lost = <String, List<LostSave>>{};

  @override
  List<LostSave> readLostSaves(String account) =>
      _lost[account] ?? const <LostSave>[];

  @override
  Future<void> writeLostSaves(String account, List<LostSave> saves) async =>
      _lost[account] = saves;

  @override
  Set<String> readDiscarded(String account) =>
      _discarded[account] ?? const <String>{};

  @override
  Future<void> writeDiscarded(String account, Set<String> ids) async =>
      _discarded[account] = ids;

  @override
  Map<String, Object?>? read(String account) => _drafts[account];

  @override
  Future<void> write(String account, Map<String, Object?>? draft) async {
    if (draft == null) {
      _drafts.remove(account);
    } else {
      _drafts[account] = draft;
    }
  }
}
