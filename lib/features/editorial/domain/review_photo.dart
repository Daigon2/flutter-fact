/// Ein Foto zu einer eingereichten Geschichte und was die Redaktion dazu sagt
/// (P127, F11).
library;

import 'package:fact_app/features/editorial/domain/open_story.dart';

/// So lang darf eine Beschreibung sein, in Codepunkten. Der Server nimmt mehr;
/// ein Vorleser liest sie aber am Stück vor.
const int photoTextMaxLength = 500;

/// Wie ein Foto am Server steht, soweit es die Redaktion angeht.
enum ReviewPhotoState {
  /// Angekommen, die Redaktion entscheidet.
  uploaded,

  /// Freigegeben.
  published,

  /// Nach einer Meldung vorerst ausgeblendet.
  hidden,

  /// Abgelehnt.
  rejected,

  /// Weg, von der Redaktion oder von der Person selbst.
  removed;

  /// Der Stand zu einem Namen des Servers, `null` bei allen anderen.
  static ReviewPhotoState? ofName(Object? name) => values.asNameMap()[name];
}

/// Warum ein Foto nicht dazukommt oder weg muss.
enum PhotoReason {
  /// Jemand ist zu erkennen.
  person('person'),

  /// Ein Kennzeichen ist zu lesen.
  plate('plate'),

  /// Nicht dieser Ort.
  wrongPlace('wrong_place'),

  /// Von jemand anderem.
  notOwn('not_own'),

  /// Unscharf.
  blurry('blurry'),

  /// Passt nicht.
  unsuitable('unsuitable');

  const PhotoReason(this.serverName);

  /// Wie der Server ihn nennt.
  final String serverName;
}

/// Eine offene Meldung zu einem Foto.
final class PhotoReport {
  /// Erzeugt sie.
  const PhotoReport({required this.reason, required this.details});

  /// Der Grund, wie ihn der Server nennt.
  final String reason;

  /// Was die Person dazugeschrieben hat.
  final String? details;
}

/// Ein Foto, das auf die Redaktion wartet.
final class ReviewPhoto {
  /// Erzeugt es.
  const ReviewPhoto({
    required this.id,
    required this.submissionId,
    required this.path,
    required this.state,
    required this.isStoryOpen,
    required this.width,
    required this.height,
    required this.changedAt,
    required this.altTexts,
    required this.wasRestored,
    required this.reports,
  });

  /// Kennung am Server.
  final String id;

  /// Zu welcher Einreichung.
  final String submissionId;

  /// Wo die private Datei liegt. Lesen darf sie nur, wen der Server lässt.
  final String path;

  /// Neu, ausgeblendet oder zu sehen.
  final ReviewPhotoState state;

  /// Ob die Geschichte selbst noch nicht entschieden ist.
  final bool isStoryOpen;

  /// Breite in Bildpunkten.
  final int width;

  /// Höhe in Bildpunkten.
  final int height;

  /// Seit wann es so steht.
  final DateTime changedAt;

  /// Die Beschreibungen je Sprache, leer vor der Freigabe.
  final Map<String, String> altTexts;

  /// Ob die Redaktion es nach einer Meldung schon einmal stehen ließ.
  final bool wasRestored;

  /// Die offenen Meldungen, die älteste zuerst.
  final List<PhotoReport> reports;

  /// Breite durch Höhe.
  double get aspectRatio => width / height;

  /// Ob es schon freigegeben war und jemand etwas daran auszusetzen hat.
  bool get isReported => state != ReviewPhotoState.uploaded;

  /// Ob es um [other] in genau diesem Stand geht. Nach einer Entscheidung ist
  /// es ein anderer, und eine spätere Meldung zählt neu.
  bool isSameAs(ReviewPhoto other) =>
      id == other.id && changedAt == other.changedAt;
}

/// Was die Redaktion von einem neuen Foto hält.
enum PhotoVerdict {
  /// Kommt an die Geschichte.
  take,

  /// Kommt nicht dazu, mit einem Grund.
  refuse,

  /// Die Geschichte wartet nicht darauf.
  later,
}

/// Die halbe Arbeit an einem Foto, am Gerät. Das Foto selbst liegt dort nie.
final class PhotoWork {
  /// Erzeugt sie.
  const PhotoWork({
    required this.photoId,
    this.verdict,
    this.reason,
    this.altTexts = const <String, String>{},
  });

  /// Zu welchem Foto.
  final String photoId;

  /// `null`, solange niemand entschieden hat.
  final PhotoVerdict? verdict;

  /// Warum nicht, nur mit [PhotoVerdict.refuse].
  final PhotoReason? reason;

  /// Was darauf ist, je Sprache, so wie es getippt wurde.
  final Map<String, String> altTexts;

  /// Dieselbe Arbeit mit einem anderen Urteil.
  PhotoWork decided(PhotoVerdict verdict, {PhotoReason? reason}) => PhotoWork(
    photoId: photoId,
    verdict: verdict,
    reason: reason,
    altTexts: altTexts,
  );

  /// Dieselbe Arbeit mit [text] in der Sprache [code].
  PhotoWork withText(String code, String text) => PhotoWork(
    photoId: photoId,
    verdict: verdict,
    reason: reason,
    altTexts: <String, String>{...altTexts, code: text},
  );

  /// Für den Speicher am Gerät.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': photoId,
    'verdict': verdict?.name,
    'reason': reason?.name,
    'alt': altTexts,
  };

  /// Liest [json], `null` wenn es unlesbar ist.
  static PhotoWork? fromJson(Object? json) {
    if (json case {'id': final String id}) {
      final PhotoVerdict? verdict = PhotoVerdict.values
          .asNameMap()[json['verdict']];
      final PhotoReason? reason = PhotoReason.values
          .asNameMap()[json['reason']];
      return PhotoWork(
        photoId: id,
        verdict: verdict == PhotoVerdict.refuse && reason == null
            ? null
            : verdict,
        reason: reason,
        altTexts: photoTextsOf(json['alt']),
      );
    }
    return null;
  }
}

/// Beschreibungen je Sprache aus [json], ohne alles, was kein Text ist.
Map<String, String> photoTextsOf(Object? json) => <String, String>{
  if (json is Map)
    for (final MapEntry<Object?, Object?> entry in json.entries)
      if ((entry.key, entry.value) case (final String code, final String text))
        code: text,
};

/// Was an einem Foto noch offen ist, in der Reihenfolge der Fragen.
enum PhotoQuestion {
  /// Nehmen oder nicht.
  verdict,

  /// Was darauf zu sehen ist.
  texts,
}

/// Was an [work] noch offen ist, `null` wenn alles beantwortet ist.
PhotoQuestion? photoQuestionOf(PhotoWork work) => switch (work.verdict) {
  null => PhotoQuestion.verdict,
  PhotoVerdict.take
      when !storyLanguages.every(
        (String code) => isPhotoTextFine(work.altTexts[code]),
      ) =>
    PhotoQuestion.texts,
  _ => null,
};

/// Ob [text] dasteht und nicht zu lang ist.
bool isPhotoTextFine(String? text) {
  final int length = text?.trim().runes.length ?? 0;
  return length > 0 && length <= photoTextMaxLength;
}

/// Was der Server mit einem Foto machen kann. Die Namen sind seine.
enum PhotoAction {
  /// Freigeben, mit Beschreibungen.
  approve,

  /// Nicht nehmen, mit einem Grund.
  reject,

  /// Nach einer Meldung wieder zeigen oder stehen lassen.
  restore,

  /// Für immer wegnehmen, mit einem Grund.
  remove,
}

/// Eine fertige Entscheidung über ein Foto.
final class PhotoReview {
  /// Erzeugt sie.
  const PhotoReview({
    required this.photo,
    required this.action,
    this.reason,
    this.altTexts = const <String, String>{},
  });

  /// Worüber.
  final ReviewPhoto photo;

  /// Was damit geschieht.
  final PhotoAction action;

  /// Warum es nicht dazukommt oder weg muss.
  final PhotoReason? reason;

  /// Die Beschreibungen je Sprache, nur beim Freigeben.
  final Map<String, String> altTexts;
}

/// Was zu [photo] nach [work] hinausgeht, `null` für nichts.
///
/// Geht die Geschichte zurück, wartet ein Ja mit ihr: das Foto wandert an die
/// neue Fassung, und die sieht sich die Redaktion ohnehin wieder an. Ein Nein
/// geht hinaus, sonst schickt die Person dasselbe Foto noch einmal (J284).
PhotoReview? photoReviewOf(
  ReviewPhoto photo,
  PhotoWork work, {
  required bool storyAppears,
}) => photoQuestionOf(work) != null
    ? null
    : switch (work.verdict) {
        PhotoVerdict.take when storyAppears => PhotoReview(
          photo: photo,
          action: PhotoAction.approve,
          altTexts: <String, String>{
            for (final String code in storyLanguages)
              code: work.altTexts[code]!.trim(),
          },
        ),
        PhotoVerdict.refuse => PhotoReview(
          photo: photo,
          action: PhotoAction.reject,
          reason: work.reason,
        ),
        _ => null,
      };
