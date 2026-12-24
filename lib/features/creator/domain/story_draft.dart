/// Der Entwurf einer eigenen Geschichte, seine Prüfung und die Nutzlast für
/// `save_submission` (P66, P107).
///
/// Pflicht sind Ort, Geschichte und Titel; die Kategorie darf offen bleiben,
/// dann wählt sie die Redaktion (Janek, 22.12.2026; die Quelle verlangt sie,
/// `screen-creator.jsx:457-462`). Die Längen der Quelle, Titel höchstens 120 und
/// Text mindestens 80 Zeichen, prüft die App vor dem Senden. Die Wahrheit hat der
/// Server: er nimmt nur ein JSON-Objekt bis 64 KB
/// (`20261021225158_editorial_puzzles.sql:288`), und wie eine Geschichte
/// freigegeben wird, prüft erst `approve_new_fact_submission`.
library;

import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_photo.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';

/// Mindestlänge des Textes, `CR_MIN_BODY` (`screen-creator.jsx:17`).
const int creatorMinBody = 80;

/// Höchstlänge des Titels, `maxLength={120}` am Feld der Quelle.
const int creatorMaxTitle = 120;

/// Höchstlänge des Textes, gleich der Regel auf dem Server
/// (`private.submission_rules`, P121).
const int creatorMaxBody = 10000;

/// Höchstlänge des Ortsnamens, gleich der Grenze auf dem Server (P121).
const int creatorMaxPlaceName = 200;

/// Obergrenze der Nutzlast in Bytes, wie `octet_length(p_payload::text)` sie
/// misst.
const int submissionPayloadLimit = 65536;

/// Die Kategorien, die der Creator anbietet, in der Reihenfolge der Quelle
/// (`CR_CATEGORIES`, `screen-creator.jsx:22-35`), als Kennungen von
/// `app.categories`. Die Quelle speichert den deutschen Namen
/// („Historisch“), der Server die Kennung.
///
/// Ohne `nat`: `geo` ist in der Datenbank „Geografie & Natur“ (J125). Jede
/// Kennung hier muss es dort geben, sonst scheitert die Freigabe (E-353).
const List<String> creatorCategoryIds = <String>[
  'hist',
  'arch',
  'pers',
  'myth',
  'kult',
  'kirche',
  'kul',
  'geo',
  'fun',
  'dark',
  'heute',
];

/// Die Kategorie zu einer gespeicherten Kennung. Geschichten von vor P122 können
/// noch unter „Natur“ stehen, das gehört heute zu `geo`.
String? storyCategoryOf(String? id) => id == 'nat' ? 'geo' : id;

/// Wo jemand in seiner Geschichte steht (P107).
enum StoryStep {
  /// „Wo?“, auf der Karte.
  place,

  /// „Was ist hier passiert?“
  write,

  /// Titel, dazu freiwillig Quelle und Kategorie.
  title,

  /// So liest man sie später.
  preview,
}

/// Was einem Entwurf zum Einreichen fehlt, in der Reihenfolge der Schritte.
enum StoryDraftProblem {
  /// Kein Ort.
  place,

  /// Zu wenig Text.
  body,

  /// Kein Titel.
  title,

  /// Zu lang für den Server.
  tooLong,
}

/// Ein Einreichungsversuch mit festen Operationskennungen.
///
/// Der Server antwortet auf dieselbe Kennung mit demselben Inhalt ein zweites
/// Mal mit der gespeicherten Antwort (`private.command_begin`). Darum hängen
/// die Kennungen am Inhalt: wer nach einem Netzfehler erneut tippt, sendet
/// dieselben, und es entsteht keine zweite Einreichung.
final class SubmissionAttempt {
  /// Erzeugt den Versuch.
  const SubmissionAttempt({
    required this.payload,
    required this.saveOperation,
    required this.submitOperation,
    this.submissionId,
    this.version,
    this.isSaved = false,
    this.isSubmitOpen = false,
    this.mayHavePhoto = false,
  });

  /// Der Versuch für [payload]: [previous], wenn der Inhalt gleich ist, sonst
  /// ein neuer mit frischen Kennungen aus [newId]. War [previous] schon
  /// gespeichert, ändert der neue dieselbe Einreichung, statt eine zweite
  /// anzulegen.
  factory SubmissionAttempt.forPayload(
    String payload, {
    required SubmissionAttempt? previous,
    required String Function() newId,
  }) {
    if (previous != null && previous.payload == payload) {
      return previous;
    }
    final bool keep = previous != null && previous.submissionId != null;
    return SubmissionAttempt(
      payload: payload,
      saveOperation: newId(),
      submitOperation: newId(),
      submissionId: keep ? previous.submissionId : null,
      version: keep ? previous.version : null,
      mayHavePhoto: keep && previous.mayHavePhoto,
    );
  }

  /// Die Nutzlast als JSON, so wie sie gesendet wird.
  final String payload;

  /// Kennung für `save_submission`.
  final String saveOperation;

  /// Kennung für `transition_submission` mit `submit`.
  final String submitOperation;

  /// Die Einreichung auf dem Server, sobald bekannt.
  final String? submissionId;

  /// Ihr Stand auf dem Server.
  final int? version;

  /// Ob der Server [payload] unter [submissionId] bestätigt hat.
  final bool isSaved;

  /// Ob niemand weiß, was aus der Einreichung geworden ist, meist weil die
  /// Antwort auf das Einreichen fehlt. Derselbe Inhalt geht dann mit derselben
  /// Kennung noch einmal hinaus; bei einem anderen fragt der nächste Versuch
  /// zuerst nach dem Stand.
  final bool isSubmitOpen;

  /// Ob an [submissionId] auf dem Server ein Foto hängen kann (P127). Wer es
  /// danach am Entwurf weglässt, muss es auch dort loswerden, sonst ginge es
  /// ungewollt mit.
  final bool mayHavePhoto;

  /// An derselben Einreichung mit [payload] weiter, mit frischen Kennungen und
  /// noch nicht gespeichert. Was mit den alten unterwegs war, kann die App damit
  /// nicht mehr für erledigt halten.
  SubmissionAttempt renewed(String payload, String Function() newId) =>
      SubmissionAttempt(
        payload: payload,
        saveOperation: newId(),
        submitOperation: newId(),
        submissionId: submissionId,
        version: version,
        mayHavePhoto: mayHavePhoto,
      );

  /// Der Versuch, nachdem der Server gespeichert hat.
  SubmissionAttempt saved({
    required String submissionId,
    required int version,
  }) => SubmissionAttempt(
    payload: payload,
    saveOperation: saveOperation,
    submitOperation: submitOperation,
    submissionId: submissionId,
    version: version,
    isSaved: true,
    mayHavePhoto: mayHavePhoto,
  );

  /// Derselbe Versuch, mit offenem oder geklärtem Einreichen.
  SubmissionAttempt submitting({required bool isOpen}) => SubmissionAttempt(
    payload: payload,
    saveOperation: saveOperation,
    submitOperation: submitOperation,
    submissionId: submissionId,
    version: version,
    isSaved: isSaved,
    isSubmitOpen: isOpen,
    mayHavePhoto: mayHavePhoto,
  );

  /// Derselbe Versuch, siehe [mayHavePhoto].
  SubmissionAttempt withPhoto({required bool mayHavePhoto}) =>
      SubmissionAttempt(
        payload: payload,
        saveOperation: saveOperation,
        submitOperation: submitOperation,
        submissionId: submissionId,
        version: version,
        isSaved: isSaved,
        isSubmitOpen: isSubmitOpen,
        mayHavePhoto: mayHavePhoto,
      );

  /// Ob dieser Versuch schon mit [place] unterwegs war, und welche Stadt und
  /// welchen Namen er dafür nannte.
  ({String? cityId, String? placeName})? sentAt(StoryPlace place) {
    final Object? sent = jsonDecode(payload);
    if (sent is! Map<String, Object?> ||
        sent['latitude'] != place.latitude ||
        sent['longitude'] != place.longitude) {
      return null;
    }
    final Object? city = sent['city_id'];
    final Object? name = sent['place_name'];
    return (
      cityId: city is String ? city : null,
      placeName: name is String ? name : null,
    );
  }

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'payload': payload,
    'save_operation': saveOperation,
    'submit_operation': submitOperation,
    'submission_id': submissionId,
    'version': version,
    'saved': isSaved,
    'submit_open': isSubmitOpen,
    if (mayHavePhoto) 'photo': true,
  };

  /// Aus dem Gerätespeicher, `null` bei unlesbarem Inhalt.
  static SubmissionAttempt? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? payload = raw['payload'];
    final Object? save = raw['save_operation'];
    final Object? submit = raw['submit_operation'];
    if (payload is! String || save is! String || submit is! String) {
      return null;
    }
    try {
      jsonDecode(payload);
    } on FormatException {
      return null;
    }
    final Object? id = raw['submission_id'];
    final Object? version = raw['version'];
    final bool isSaved = raw['saved'] == true && id is String && version is int;
    return SubmissionAttempt(
      payload: payload,
      saveOperation: save,
      submitOperation: submit,
      submissionId: id is String ? id : null,
      version: version is int ? version : null,
      isSaved: isSaved,
      isSubmitOpen: id is String && raw['submit_open'] == true,
      mayHavePhoto: id is String && raw['photo'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SubmissionAttempt &&
      other.payload == payload &&
      other.saveOperation == saveOperation &&
      other.submitOperation == submitOperation &&
      other.submissionId == submissionId &&
      other.version == version &&
      other.isSaved == isSaved &&
      other.isSubmitOpen == isSubmitOpen &&
      other.mayHavePhoto == mayHavePhoto;

  @override
  int get hashCode => Object.hash(
    payload,
    saveOperation,
    submitOperation,
    submissionId,
    version,
    isSaved,
    isSubmitOpen,
    mayHavePhoto,
  );
}

/// Die zurückgegebene Einreichung, die ein Entwurf überarbeitet, und was die
/// Redaktion dazu schrieb.
typedef StoryRevision = ({String id, String? note});

/// Der Entwurf, wie er am Gerät liegt.
///
/// Der eigene Standort gehört erst dazu, wenn ihn jemand als Ort nimmt. Eine
/// gewählte Stelle liegt sofort hier, damit sie eine Zurück-Geste übersteht
/// (P107).
final class StoryDraft {
  /// Erzeugt den Entwurf.
  const StoryDraft({
    this.step = StoryStep.place,
    this.title = '',
    this.body = '',
    this.languageCode,
    this.categoryId,
    this.source = '',
    this.place,
    this.attempt,
    this.revision,
    this.showsAuthorName = false,
    this.photo,
  });

  /// Eine zurückgegebene Geschichte zum Überarbeiten. Die alte Einreichung ist
  /// auf dem Server abgeschlossen; gesendet wird eine neue mit Verweis (P108).
  factory StoryDraft.revising(MyStory story) => StoryDraft(
    step: story.place == null ? StoryStep.place : StoryStep.write,
    title: story.title,
    body: story.body,
    languageCode: story.languageCode,
    categoryId: story.categoryId,
    source: story.source,
    place: story.place,
    revision: (id: story.id, note: story.reviewNote),
    showsAuthorName: story.showsAuthorName,
  );

  /// Eine gespeicherte, aber nie abgeschickte Geschichte zum Weiterschreiben
  /// (P110). Gesendet wird dieselbe Einreichung, keine zweite daneben. [note] ist
  /// der Hinweis zu der zurückgegebenen, die sie überarbeitet. [mayHavePhoto]
  /// steht bei [SubmissionAttempt.mayHavePhoto].
  factory StoryDraft.continuing(
    MyStory story, {
    required String Function() newId,
    String? note,
    bool mayHavePhoto = false,
  }) {
    final StoryDraft draft = StoryDraft.revising(story);
    return StoryDraft(
      step: draft.step,
      title: draft.title,
      body: draft.body,
      languageCode: draft.languageCode,
      categoryId: draft.categoryId,
      source: draft.source,
      place: draft.place,
      showsAuthorName: draft.showsAuthorName,
      revision: switch (story.revisesId) {
        final String id => (id: id, note: note),
        null => null,
      },
      attempt: switch (story.saved) {
        (:final String payload, :final int version) => SubmissionAttempt(
          payload: payload,
          saveOperation: newId(),
          submitOperation: newId(),
          submissionId: story.id,
          version: version,
          isSaved: true,
          // Vielleicht hängt dort eines von einem anderen Handy.
          mayHavePhoto: mayHavePhoto,
        ),
        null => null,
      },
    );
  }

  /// Aus dem Gerätespeicher. Unlesbares fällt auf den leeren Entwurf.
  factory StoryDraft.fromJson(Map<String, Object?> json) {
    final StoryPlace? place = StoryPlace.fromJson(json['place']);
    final Object? category = json['category_id'];
    final Object? language = json['language_code'];
    String text(String key) {
      final Object? value = json[key];
      return value is String ? value : '';
    }

    return StoryDraft(
      step: place == null ? StoryStep.place : _stepOf(json),
      title: text('title'),
      body: text('body'),
      languageCode: language is String ? language : null,
      categoryId: category is String ? storyCategoryOf(category) : null,
      source: text('source'),
      place: place,
      attempt: SubmissionAttempt.fromJson(json['attempt']),
      revision: _revisionOf(json['revision']),
      showsAuthorName: json['show_author_name'] == true,
      photo: StoryPhoto.fromJson(json['photo']),
    );
  }

  static StoryRevision? _revisionOf(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? id = raw['id'];
    final Object? note = raw['note'];
    return id is String ? (id: id, note: note is String ? note : null) : null;
  }

  static StoryStep _stepOf(Map<String, Object?> json) {
    for (final StoryStep step in StoryStep.values) {
      if (step.name == json['stage']) {
        return step;
      }
    }
    // Entwürfe von vor P107 zählen drei Schritte: Wissen, Quelle, Vorschau.
    return switch (json['step']) {
      1 => StoryStep.write,
      2 => StoryStep.title,
      3 => StoryStep.preview,
      _ => StoryStep.place,
    };
  }

  /// Der Schritt.
  final StoryStep step;

  /// Titel, wie getippt.
  final String title;

  /// Text, wie getippt.
  final String body;

  /// Die Sprache des Textes: die der App, als jemand zu schreiben begann. Wer
  /// danach umstellt, hat seine Geschichte trotzdem nicht übersetzt.
  /// `null` ohne Text und in Entwürfen von vor P107.
  final String? languageCode;

  /// Kennung der Kategorie, `null` ohne Wahl. Dann wählt die Redaktion.
  final String? categoryId;

  /// Quelle, wie getippt; leer ohne Quelle.
  final String source;

  /// Der Ort, `null` solange keiner gewählt ist.
  final StoryPlace? place;

  /// Der laufende Einreichungsversuch.
  final SubmissionAttempt? attempt;

  /// Was überarbeitet wird, `null` bei einer neuen Geschichte.
  final StoryRevision? revision;

  /// Ob der eigene Benutzername an der Geschichte stehen soll (P111). Nein,
  /// solange niemand den Schalter umgelegt hat.
  final bool showsAuthorName;

  /// Das eigene Foto dazu, `null` ohne (P127).
  final StoryPhoto? photo;

  /// Ob schon etwas geschrieben ist, das beim Verwerfen fehlen würde. Ein Ort
  /// allein ist mit einem Druck auf die Karte wieder da.
  bool get hasStory =>
      title.trim().isNotEmpty ||
      body.trim().isNotEmpty ||
      source.trim().isNotEmpty ||
      photo != null;

  /// Ob noch nichts eingegeben ist.
  bool get isEmpty =>
      title.isEmpty &&
      body.isEmpty &&
      source.isEmpty &&
      categoryId == null &&
      place == null &&
      attempt == null &&
      revision == null &&
      photo == null &&
      step == StoryStep.place;

  /// Länge des Textes ohne Rand, in Zeichen. Ein Emoji zählt einmal; die
  /// Quelle zählt UTF-16-Einheiten und damit doppelt.
  int get bodyLength => body.trim().runes.length;

  /// Wie viele Zeichen der Geschichte noch fehlen, 0 wenn sie reicht.
  int get missingLength =>
      bodyLength >= creatorMinBody ? 0 : creatorMinBody - bodyLength;

  /// Was noch fehlt, ohne die Größe der Nutzlast.
  StoryDraftProblem? get problem {
    if (place == null) {
      return StoryDraftProblem.place;
    }
    if (missingLength > 0) {
      return StoryDraftProblem.body;
    }
    final String trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      return StoryDraftProblem.title;
    }
    if (trimmedTitle.runes.length > creatorMaxTitle ||
        bodyLength > creatorMaxBody) {
      return StoryDraftProblem.tooLong;
    }
    return null;
  }

  /// Was noch fehlt, mit der Größe der Nutzlast.
  StoryDraftProblem? problemIn({required String languageCode, String? cityId}) {
    final StoryDraftProblem? missing = problem;
    if (missing != null) {
      return missing;
    }
    final int bytes = jsonbTextBytes(
      payload(
        languageCode: languageCode,
        cityId: cityId,
        canShowName: true,
        canNamePlace: true,
      ),
    );
    return bytes > submissionPayloadLimit ? StoryDraftProblem.tooLong : null;
  }

  /// Die Nutzlast für `save_submission`.
  ///
  /// In den Feldern, die `approve_new_fact_submission` liest
  /// (`20261022102402_identity_editorial_compatibility.sql:36`): eine
  /// Fremdform hätte der Server später als `unsupported submission payload
  /// fields` abgelehnt. Ohne Stadt fehlt `city_id`, ohne Kategorie
  /// `category_id`, ohne Quelle bleibt `sources` leer; das ergänzt die Redaktion
  /// (P108). Nur mit [place].
  ///
  /// [languageCode] gilt nur, wenn der Entwurf keine eigene Sprache hat, und
  /// [cityId] nur, solange kein Versuch an diesem Ort unterwegs war: eine
  /// Städteliste, die zwischen zwei Versuchen lädt, ist keine Änderung.
  ///
  /// Der Name geht nur als Ja hinaus und nur, wenn der Schalter in der Vorschau
  /// zu sehen war ([canShowName]). Ein fehlendes Feld heißt dort nein (P108).
  ///
  /// Der Name der Stelle geht nur mit, wenn der Server ihn annimmt
  /// ([canNamePlace], P121): einer davor könnte die Geschichte sonst nie
  /// freigeben. Auch er ändert sich zwischen zwei Versuchen nicht.
  Map<String, Object?> payload({
    required String languageCode,
    String? cityId,
    bool canShowName = false,
    bool canNamePlace = false,
  }) {
    final StoryPlace(:double latitude, :double longitude) = place!;
    final String citation = source.trim();
    final ({String? cityId, String? placeName})? before = attempt?.sentAt(
      place!,
    );
    final String placeName = String.fromCharCodes(
      (place!.name ?? '').trim().runes.take(creatorMaxPlaceName),
    );
    return <String, Object?>{
      'city_id': ?(before == null ? cityId : before.cityId),
      if (creatorCategoryIds.contains(categoryId)) 'category_id': categoryId,
      'latitude': latitude,
      'longitude': longitude,
      'place_name': ?(before != null
          ? before.placeName
          : canNamePlace && placeName.isNotEmpty
          ? placeName
          : null),
      'texts': <Object?>[
        <String, Object?>{
          'language_code': this.languageCode ?? languageCode,
          'title': title.trim(),
          'body': body.trim(),
        },
      ],
      'sources': <Object?>[
        if (citation.isNotEmpty)
          <String, Object?>{'position': 1, 'citation': citation},
      ],
      'revises_submission_id': ?revision?.id,
      if (canShowName && showsAuthorName) 'show_author_name': true,
    };
  }

  /// Der Entwurf mit [body] als Text. Die Sprache steht fest, sobald das erste
  /// Zeichen steht, und ist wieder offen, wenn alles gelöscht ist.
  StoryDraft written(String body, {required String languageCode}) => StoryDraft(
    step: step,
    title: title,
    body: body,
    languageCode: body.trim().isEmpty
        ? null
        : this.languageCode ?? languageCode,
    categoryId: categoryId,
    source: source,
    place: place,
    attempt: attempt,
    revision: _isCleared(title, body, source) ? null : revision,
    showsAuthorName: showsAuthorName && !_isCleared(title, body, source),
    photo: photo,
  );

  /// Der Entwurf, als in [languageCode] geschrieben (P121, E-663). Wer die App
  /// auf Englisch hat und deutsch erzählt, sagt es hier.
  StoryDraft inLanguage(String languageCode) => StoryDraft(
    step: step,
    title: title,
    body: body,
    languageCode: languageCode,
    categoryId: categoryId,
    source: source,
    place: place,
    attempt: attempt,
    revision: revision,
    showsAuthorName: showsAuthorName,
    photo: photo,
  );

  /// Wer Titel, Text und Quelle geleert hat, schreibt danach etwas Neues: es
  /// gehört nicht mehr zur zurückgegebenen Geschichte, und das Ja zum Namen galt
  /// der alten.
  static bool _isCleared(String title, String body, String source) =>
      '$title$body$source'.trim().isEmpty;

  /// Derselbe Entwurf als neue Fassung von [story], die inzwischen zurückkam.
  /// Wie [StoryDraft.revising] beginnt er beim Text, wo der Hinweis der
  /// Redaktion steht, nur mit dem, was hier geschrieben ist.
  StoryDraft returned(MyStory story) => StoryDraft(
    step: place == null ? StoryStep.place : StoryStep.write,
    title: title,
    body: body,
    languageCode: languageCode,
    categoryId: categoryId,
    source: source,
    place: place,
    revision: (id: story.id, note: story.reviewNote),
    showsAuthorName: showsAuthorName,
    photo: photo,
  );

  /// Eine Kopie mit geänderten Feldern. [clearCategory] nimmt die Kategorie
  /// zurück, [clearAttempt] den Versuch, [clearPhoto] das Foto.
  StoryDraft copyWith({
    StoryStep? step,
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    String? source,
    StoryPlace? place,
    SubmissionAttempt? attempt,
    bool clearAttempt = false,
    bool? showsAuthorName,
    StoryPhoto? photo,
    bool clearPhoto = false,
  }) {
    final bool isCleared = _isCleared(
      title ?? this.title,
      body ?? this.body,
      source ?? this.source,
    );
    return StoryDraft(
      step: step ?? this.step,
      title: title ?? this.title,
      body: body ?? this.body,
      languageCode: languageCode,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      source: source ?? this.source,
      place: place ?? this.place,
      attempt: clearAttempt ? null : (attempt ?? this.attempt),
      revision: isCleared ? null : revision,
      showsAuthorName: !isCleared && (showsAuthorName ?? this.showsAuthorName),
      photo: clearPhoto ? null : (photo ?? this.photo),
    );
  }

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'stage': step.name,
    'title': title,
    'body': body,
    'language_code': languageCode,
    'category_id': categoryId,
    'source': source,
    'place': place?.toJson(),
    'attempt': attempt?.toJson(),
    'show_author_name': showsAuthorName,
    'revision': switch (revision) {
      (:final String id, :final String? note) => <String, Object?>{
        'id': id,
        'note': note,
      },
      null => null,
    },
    // Ohne Foto genau der Eintrag von vor P127.
    'photo': ?photo?.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is StoryDraft &&
      other.step == step &&
      other.title == title &&
      other.body == body &&
      other.languageCode == languageCode &&
      other.categoryId == categoryId &&
      other.source == source &&
      other.place == place &&
      other.attempt == attempt &&
      other.revision == revision &&
      other.showsAuthorName == showsAuthorName &&
      other.photo == photo;

  @override
  int get hashCode => Object.hash(
    step,
    title,
    body,
    languageCode,
    categoryId,
    source,
    place,
    attempt,
    revision,
    showsAuthorName,
    photo,
  );
}

/// Länge von [value] in Bytes, so wie `octet_length(value::text)` sie für
/// `jsonb` misst.
///
/// `jsonb::text` setzt nach jedem Doppelpunkt und jedem Komma ein Leerzeichen
/// (`{"a": 1, "b": 2}`); sonst schreibt es Zeichenketten wie `jsonEncode`
/// (Umlaute roh in UTF-8, Steuerzeichen maskiert). Ohne diese Leerzeichen
/// läge die Prüfung der App knapp unter der des Servers.
int jsonbTextBytes(Object? value) =>
    utf8.encode(jsonEncode(value)).length + _separators(value);

int _separators(Object? value) {
  if (value is Map<String, Object?>) {
    int count = value.length + (value.isEmpty ? 0 : value.length - 1);
    for (final Object? entry in value.values) {
      count += _separators(entry);
    }
    return count;
  }
  if (value is List<Object?>) {
    int count = value.isEmpty ? 0 : value.length - 1;
    for (final Object? entry in value) {
      count += _separators(entry);
    }
    return count;
  }
  return 0;
}
