/// Der Entwurf einer eigenen Geschichte, seine Prüfung und die Nutzlast für
/// `save_submission` (P66).
///
/// Quelle: `02_Frontend/app/screen-creator.jsx`. Die Grenzen der Quelle
/// (Titel Pflicht und höchstens 120 Zeichen, Kategorie Pflicht, Text
/// mindestens 80 Zeichen) prüft die App vor dem Senden. Die Wahrheit hat der
/// Server: er nimmt nur ein JSON-Objekt bis 64 KB
/// (`20261021225158_editorial_puzzles.sql:288`), und wie eine Geschichte
/// freigegeben wird, prüft erst `approve_new_fact_submission`.
library;

import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_place.dart';

/// Mindestlänge des Textes, `CR_MIN_BODY` (`screen-creator.jsx:17`).
const int creatorMinBody = 80;

/// Höchstlänge des Titels, `maxLength={120}` am Feld der Quelle.
const int creatorMaxTitle = 120;

/// Obergrenze der Nutzlast in Bytes, wie `octet_length(p_payload::text)` sie
/// misst.
const int submissionPayloadLimit = 65536;

/// Die Kategorien, die der Creator anbietet, in der Reihenfolge der Quelle
/// (`CR_CATEGORIES`, `screen-creator.jsx:22-35`), als Kennungen von
/// `app.categories`. Die Quelle speichert den deutschen Namen
/// („Historisch“), der Server die Kennung.
const List<String> creatorCategoryIds = <String>[
  'hist',
  'arch',
  'pers',
  'myth',
  'kult',
  'kirche',
  'nat',
  'kul',
  'geo',
  'fun',
  'dark',
  'heute',
];

/// Was einem Entwurf zum Einreichen fehlt, in der Reihenfolge, in der die
/// Quelle es meldet (`screen-creator.jsx:457-462`).
enum StoryDraftProblem {
  /// Kein Titel.
  title,

  /// Keine Kategorie.
  category,

  /// Zu wenig Text.
  body,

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
  );

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'payload': payload,
    'save_operation': saveOperation,
    'submit_operation': submitOperation,
    'submission_id': submissionId,
    'version': version,
    'saved': isSaved,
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
    final Object? id = raw['submission_id'];
    final Object? version = raw['version'];
    return SubmissionAttempt(
      payload: payload,
      saveOperation: save,
      submitOperation: submit,
      submissionId: id is String ? id : null,
      version: version is int ? version : null,
      isSaved: raw['saved'] == true && id is String && version is int,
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
      other.isSaved == isSaved;

  @override
  int get hashCode => Object.hash(
    payload,
    saveOperation,
    submitOperation,
    submissionId,
    version,
    isSaved,
  );
}

/// Der Entwurf, wie er am Gerät liegt.
///
/// Der eigene Standort gehört nicht dazu: er wird bei jedem Öffnen neu
/// gemessen, wie in der Quelle. Ein auf der Karte gewählter Ort schon (P99).
final class StoryDraft {
  /// Erzeugt den Entwurf.
  const StoryDraft({
    this.step = 1,
    this.title = '',
    this.body = '',
    this.categoryId,
    this.source = '',
    this.place,
    this.attempt,
  });

  /// Aus dem Gerätespeicher. Unlesbares fällt auf den leeren Entwurf.
  factory StoryDraft.fromJson(Map<String, Object?> json) {
    final Object? step = json['step'];
    final Object? category = json['category_id'];
    String text(String key) {
      final Object? value = json[key];
      return value is String ? value : '';
    }

    return StoryDraft(
      step: step is int && step >= 1 && step <= 3 ? step : 1,
      title: text('title'),
      body: text('body'),
      categoryId: category is String ? category : null,
      source: text('source'),
      place: StoryPlace.fromJson(json['place']),
      attempt: SubmissionAttempt.fromJson(json['attempt']),
    );
  }

  /// Der Schritt, 1 bis 3.
  final int step;

  /// Titel, wie getippt.
  final String title;

  /// Text, wie getippt.
  final String body;

  /// Kennung der Kategorie, `null` ohne Wahl.
  final String? categoryId;

  /// Quelle, wie getippt; leer ohne Quelle.
  final String source;

  /// Der auf der Karte gewählte Ort, `null` für den eigenen Standort (P99).
  final StoryPlace? place;

  /// Der laufende Einreichungsversuch.
  final SubmissionAttempt? attempt;

  /// Ob noch nichts eingegeben ist.
  bool get isEmpty =>
      title.isEmpty &&
      body.isEmpty &&
      source.isEmpty &&
      categoryId == null &&
      place == null &&
      attempt == null &&
      step == 1;

  /// Wo die Geschichte liegt: am gewählten Ort, sonst am eigenen Standort
  /// [own]. `null`, wenn es beides nicht gibt.
  StoryPlace? placeOr(StoryPlace? own) => place ?? own;

  /// Länge des Textes ohne Rand, in Zeichen. Ein Emoji zählt einmal; die
  /// Quelle zählt UTF-16-Einheiten und damit doppelt.
  int get bodyLength => body.trim().runes.length;

  /// Was noch fehlt, ohne die Größe der Nutzlast.
  StoryDraftProblem? get problem {
    final String trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      return StoryDraftProblem.title;
    }
    if (!creatorCategoryIds.contains(categoryId)) {
      return StoryDraftProblem.category;
    }
    if (bodyLength < creatorMinBody) {
      return StoryDraftProblem.body;
    }
    if (trimmedTitle.runes.length > creatorMaxTitle) {
      return StoryDraftProblem.tooLong;
    }
    return null;
  }

  /// Was noch fehlt, mit der Größe der Nutzlast am Ort.
  StoryDraftProblem? problemAt({
    required String languageCode,
    required double latitude,
    required double longitude,
    String? cityId,
  }) {
    final StoryDraftProblem? missing = problem;
    if (missing != null) {
      return missing;
    }
    final int bytes = jsonbTextBytes(
      payload(
        languageCode: languageCode,
        latitude: latitude,
        longitude: longitude,
        cityId: cityId,
      ),
    );
    return bytes > submissionPayloadLimit ? StoryDraftProblem.tooLong : null;
  }

  /// Die Nutzlast für `save_submission`.
  ///
  /// In den Feldern, die `approve_new_fact_submission` liest
  /// (`20261022102402_identity_editorial_compatibility.sql:36`): eine
  /// Fremdform hätte der Server später als `unsupported submission payload
  /// fields` abgelehnt. Ohne Stadt fehlt `city_id`, ohne Quelle bleibt
  /// `sources` leer; beides lehnt die Freigabe heute ab (D27).
  Map<String, Object?> payload({
    required String languageCode,
    required double latitude,
    required double longitude,
    String? cityId,
  }) {
    final String citation = source.trim();
    return <String, Object?>{
      'city_id': ?cityId,
      'category_id': categoryId,
      'latitude': latitude,
      'longitude': longitude,
      'texts': <Object?>[
        <String, Object?>{
          'language_code': languageCode,
          'title': title.trim(),
          'body': body.trim(),
        },
      ],
      'sources': <Object?>[
        if (citation.isNotEmpty)
          <String, Object?>{'position': 1, 'citation': citation},
      ],
    };
  }

  /// Eine Kopie mit geänderten Feldern. [clearCategory] nimmt die Kategorie
  /// zurück, [clearPlace] den gewählten Ort, [clearAttempt] den Versuch.
  StoryDraft copyWith({
    int? step,
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    String? source,
    StoryPlace? place,
    bool clearPlace = false,
    SubmissionAttempt? attempt,
    bool clearAttempt = false,
  }) => StoryDraft(
    step: step ?? this.step,
    title: title ?? this.title,
    body: body ?? this.body,
    categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
    source: source ?? this.source,
    place: clearPlace ? null : (place ?? this.place),
    attempt: clearAttempt ? null : (attempt ?? this.attempt),
  );

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'step': step,
    'title': title,
    'body': body,
    'category_id': categoryId,
    'source': source,
    'place': place?.toJson(),
    'attempt': attempt?.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is StoryDraft &&
      other.step == step &&
      other.title == title &&
      other.body == body &&
      other.categoryId == categoryId &&
      other.source == source &&
      other.place == place &&
      other.attempt == attempt;

  @override
  int get hashCode =>
      Object.hash(step, title, body, categoryId, source, place, attempt);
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
