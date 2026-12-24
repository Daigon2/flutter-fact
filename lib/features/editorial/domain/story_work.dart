import 'dart:convert';

import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';

/// Was die Redaktion an einer offenen Geschichte schon getan hat (J214). Der
/// Server weiß davon nichts, für ihn bleibt sie eingereicht.
///
/// Darin steht nur die eigene Arbeit, nicht der Text der Person.
final class StoryWork {
  /// Erzeugt sie.
  const StoryWork({
    required this.storyId,
    required this.version,
    this.isTaken = false,
    this.categoryId,
    this.title,
    this.body,
    this.source,
    this.translatedTitle,
    this.translatedBody,
    this.translatedSource,
    this.showsPlace = true,
    this.quality = 2,
    this.note = '',
  });

  /// Zu welcher Einreichung.
  final String storyId;

  /// Zu welchem Stand. Ein anderer macht die Arbeit wertlos.
  final int version;

  /// Ob sie genommen ist und nur noch etwas fehlt.
  final bool isTaken;

  /// Die gewählte Kategorie.
  final String? categoryId;

  /// Ausgebesserter Titel, `null` unverändert.
  final String? title;

  /// Ausgebesserter Text, `null` unverändert.
  final String? body;

  /// Ausgebesserte oder nachgetragene Quelle, `null` unverändert.
  final String? source;

  /// Titel in der zweiten Sprache.
  final String? translatedTitle;

  /// Text in der zweiten Sprache.
  final String? translatedBody;

  /// Quelle in der zweiten Sprache.
  final String? translatedSource;

  /// Ob der Name der Stelle an der Geschichte steht (J210).
  final bool showsPlace;

  /// Wie gern Rundgang und Jagd vorbeikommen, 1 bis 3.
  final int quality;

  /// Der angefangene Satz an die Person.
  final String note;

  /// Dieselbe Arbeit mit Änderungen.
  StoryWork copyWith({
    bool? isTaken,
    String? categoryId,
    String? title,
    String? body,
    String? source,
    String? translatedTitle,
    String? translatedBody,
    String? translatedSource,
    bool? showsPlace,
    int? quality,
    String? note,
  }) => StoryWork(
    storyId: storyId,
    version: version,
    isTaken: isTaken ?? this.isTaken,
    categoryId: categoryId ?? this.categoryId,
    title: title ?? this.title,
    body: body ?? this.body,
    source: source ?? this.source,
    translatedTitle: translatedTitle ?? this.translatedTitle,
    translatedBody: translatedBody ?? this.translatedBody,
    translatedSource: translatedSource ?? this.translatedSource,
    showsPlace: showsPlace ?? this.showsPlace,
    quality: quality ?? this.quality,
    note: note ?? this.note,
  );

  /// Für den Speicher am Gerät.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': storyId,
    'version': version,
    'taken': isTaken,
    'category': categoryId,
    'title': title,
    'body': body,
    'source': source,
    'title2': translatedTitle,
    'body2': translatedBody,
    'source2': translatedSource,
    'place': showsPlace,
    'quality': quality,
    'note': note,
  };

  /// Liest [json], `null` wenn es unlesbar ist.
  static StoryWork? fromJson(Object? json) {
    if (json case {'id': final String id, 'version': final int version}) {
      String? text(String key) => switch (json[key]) {
        final String value => value,
        _ => null,
      };
      return StoryWork(
        storyId: id,
        version: version,
        isTaken: json['taken'] == true,
        categoryId: text('category'),
        title: text('title'),
        body: text('body'),
        source: text('source'),
        translatedTitle: text('title2'),
        translatedBody: text('body2'),
        translatedSource: text('source2'),
        showsPlace: json['place'] != false,
        quality: switch (json['quality']) {
          final int value when value >= 1 && value <= 3 => value,
          _ => 2,
        },
        note: text('note') ?? '',
      );
    }
    return null;
  }
}

/// Was vor der Freigabe noch fehlt, in der Reihenfolge der Fragen.
enum StoryQuestion {
  /// Welche Kategorie.
  category,

  /// Die zweite Sprache.
  translation,

  /// Woher die Geschichte ist.
  source,

  /// Titel oder Text der Person ist leer geräumt.
  original,

  /// Ein Feld ist zu lang für den Server.
  tooLong,
}

/// Beide Sprachen, so wie sie auf der Karte stünden.
({StoryText original, StoryText other, String source, String otherSource})
storyAsPublished(OpenStory story, StoryWork work) {
  final StoryText first =
      story.original ??
      StoryText(languageCode: storyLanguages.first, title: '', body: '');
  final StoryText? second = story.texts
      .where((StoryText t) => t.languageCode == story.otherLanguage)
      .firstOrNull;
  final String source = work.source ?? story.source;
  return (
    original: StoryText(
      languageCode: first.languageCode,
      title: work.title ?? first.title,
      body: work.body ?? first.body,
    ),
    other: StoryText(
      languageCode: story.otherLanguage,
      title: work.translatedTitle ?? second?.title ?? '',
      body: work.translatedBody ?? second?.body ?? '',
    ),
    source: source,
    // Ohne eigene Zeile setzt der Server die der ersten Sprache ein.
    otherSource: _filled(work.translatedSource) ?? source,
  );
}

/// Was an [story] mit [work] noch offen ist.
List<StoryQuestion> openQuestionsOf(OpenStory story, StoryWork work) {
  final (:StoryText original, :StoryText other, :source, :otherSource) =
      storyAsPublished(story, work);
  bool isBlank(StoryText text) =>
      text.title.trim().isEmpty || text.body.trim().isEmpty;
  return <StoryQuestion>[
    if ((work.categoryId ?? story.categoryId) == null) StoryQuestion.category,
    if (isBlank(other)) StoryQuestion.translation,
    if (source.trim().isEmpty) StoryQuestion.source,
    if (isBlank(original)) StoryQuestion.original,
    if (<String>[
      original.title,
      original.body,
      other.title,
      other.body,
      source,
      otherSource,
    ].any((String text) => utf8.encode(text).length > storyFieldMaxBytes))
      StoryQuestion.tooLong,
  ];
}

/// Die Freigabe zu [story]: nur, was sich gegenüber der Einreichung ändert.
StoryApproval approvalOf(OpenStory story, StoryWork work) {
  final String? categoryId = work.categoryId ?? story.categoryId;
  final String? cityId = story.cityForMap?.id;
  final String? place = work.showsPlace ? _filled(story.placeName) : null;
  final String? source = _changed(work.source, story.source);
  final bool isTranslated = story.missingLanguage != null;
  final List<StoryTextFix> fixes = <StoryTextFix>[
    for (final StoryText text in story.texts)
      if (text.languageCode == story.original?.languageCode)
        StoryTextFix(
          languageCode: text.languageCode,
          title: _changed(work.title, text.title),
          body: _changed(work.body, text.body),
          source: story.hasSourceRows ? source : null,
          place: place,
        )
      else
        StoryTextFix(
          languageCode: text.languageCode,
          title: _changed(work.translatedTitle, text.title),
          body: _changed(work.translatedBody, text.body),
          source: _filled(work.translatedSource),
          place: place,
        ),
  ];
  return StoryApproval(
    storyId: story.id,
    version: story.version,
    quality: work.quality,
    cityId: cityId == story.city?.id ? null : cityId,
    categoryId: categoryId == story.submittedCategoryId ? null : categoryId,
    addedSource: story.hasSourceRows ? null : source,
    fixes: <StoryTextFix>[
      for (final StoryTextFix fix in fixes)
        if (fix.title != null ||
            fix.body != null ||
            fix.source != null ||
            fix.place != null)
          fix,
    ],
    translation: isTranslated
        ? StoryTextFix(
            languageCode: story.otherLanguage,
            title: work.translatedTitle?.trim(),
            body: work.translatedBody?.trim(),
            source: _filled(work.translatedSource),
            place: place,
          )
        : null,
  );
}

String? _filled(String? text) {
  final String clean = text?.trim() ?? '';
  return clean.isEmpty ? null : clean;
}

String? _changed(String? now, String was) {
  final String? clean = _filled(now);
  return clean == was.trim() ? null : clean;
}
