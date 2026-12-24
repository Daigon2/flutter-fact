import 'dart:typed_data';

import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';

/// Alle Geschichten hier sind erfunden.
const EditorialCity goettingen = EditorialCity(
  id: 'city-goe',
  name: 'Göttingen',
  distanceMeters: 40,
  isWithinReach: true,
);

/// Eine offene Geschichte, wie die App sie einreicht: eine Sprache, eine Quelle.
OpenStory openStory({
  String id = 's1',
  int version = 2,
  String title = 'Die Uhr, die rückwärts ging',
  String body =
      'Im Friseursalon hing eine Uhr, die rückwärts ging. Wer vor dem Spiegel '
      'saß, konnte darin die richtige Zeit lesen.',
  String language = 'de',
  List<StoryText>? texts,
  String source = 'Von meinem Nachbarn',
  bool hasSourceRows = true,
  String? categoryId = 'kult',
  String? submittedCategoryId = 'kult',
  double? latitude = 51.5351,
  double? longitude = 9.9398,
  String? placeName = 'Lindengasse 4',
  bool isMine = false,
  int? targetFactId,
  bool showsAuthorName = true,
  String? authorName = 'mira_k',
  EditorialCity? city = goettingen,
  EditorialCity? nearestCity = goettingen,
  List<NearbyStory> nearby = const <NearbyStory>[],
  EarlierVersion? earlier,
  DateTime? submittedAt,
}) => OpenStory(
  id: id,
  version: version,
  submittedAt: submittedAt ?? DateTime.utc(2026, 12, 21, 9),
  texts:
      texts ??
      <StoryText>[StoryText(languageCode: language, title: title, body: body)],
  source: source,
  hasSourceRows: hasSourceRows,
  categoryId: categoryId,
  submittedCategoryId: submittedCategoryId,
  latitude: latitude,
  longitude: longitude,
  placeName: placeName,
  isMine: isMine,
  targetFactId: targetFactId,
  showsAuthorName: showsAuthorName,
  authorName: authorName,
  city: city,
  nearestCity: nearestCity,
  nearby: nearby,
  earlier: earlier,
);

/// Das Foto zu `s1`, geprüft und noch nicht entschieden.
ReviewPhoto reviewPhoto({
  String id = 'p1',
  String submissionId = 's1',
  ReviewPhotoState state = ReviewPhotoState.uploaded,
  bool isStoryOpen = true,
  int width = 1600,
  int height = 1200,
  DateTime? changedAt,
  Map<String, String> altTexts = const <String, String>{},
  bool wasRestored = false,
  List<PhotoReport> reports = const <PhotoReport>[],
}) => ReviewPhoto(
  id: id,
  submissionId: submissionId,
  path: 'story-photos/$id.jpg',
  state: state,
  isStoryOpen: isStoryOpen,
  width: width,
  height: height,
  changedAt: changedAt ?? DateTime.utc(2026, 12, 21, 9),
  altTexts: altTexts,
  wasRestored: wasRestored,
  reports: reports,
);

/// Ein Server im Speicher. [failWith] gilt für jeden Aufruf, bis es weg ist.
class FakeEditorialServer implements EditorialRepository {
  FakeEditorialServer([List<OpenStory>? stories])
    : stories = stories ?? <OpenStory>[openStory()];

  List<OpenStory> stories;
  EditorialFailureKind? failWith;
  bool hasRole = true;
  int waitingCalls = 0;
  int loads = 0;

  /// Was hinausging, der Reihe nach, auch die Fotos.
  final List<String> log = <String>[];

  /// Läuft, bevor eine Entscheidung beantwortet wird.
  void Function()? beforeAnswer;

  final List<({String id, int version, String note, String operation})>
  returned = <({String id, int version, String note, String operation})>[];
  final List<({StoryApproval approval, String operation})> approved =
      <({StoryApproval approval, String operation})>[];

  void _check() {
    if (!hasRole) {
      throw const EditorialFailure(EditorialFailureKind.notAllowed);
    }
    if (failWith case final EditorialFailureKind kind) {
      throw EditorialFailure(kind);
    }
  }

  @override
  Future<EditorialWaiting?> waiting(String account) async {
    waitingCalls++;
    if (!hasRole) {
      return null;
    }
    _check();
    return EditorialWaiting(
      count: stories.length,
      oldest: stories.isEmpty ? null : stories.first.submittedAt,
    );
  }

  @override
  Future<List<OpenStory>> openStories(String account) async {
    loads++;
    _check();
    return List<OpenStory>.of(stories);
  }

  void _take(String id, int version) {
    final int at = stories.indexWhere((OpenStory s) => s.id == id);
    if (at < 0 || stories[at].version != version) {
      throw const EditorialFailure(EditorialFailureKind.gone);
    }
    stories.removeAt(at);
  }

  @override
  Future<void> giveBack(
    String account, {
    required String storyId,
    required int version,
    required String note,
    required String operation,
  }) async {
    log.add('return $storyId');
    returned.add((
      id: storyId,
      version: version,
      note: note,
      operation: operation,
    ));
    _check();
    _take(storyId, version);
  }

  @override
  Future<void> approve(
    String account,
    StoryApproval approval, {
    required String operation,
  }) async {
    log.add('approve ${approval.storyId}');
    beforeAnswer?.call();
    approved.add((approval: approval, operation: operation));
    _check();
    _take(approval.storyId, approval.version);
  }
}

/// Die Fotos dazu. Wird die Geschichte in [stories] entschieden, weiß es auch
/// das Foto.
class FakePhotoServer implements EditorialPhotoRepository {
  FakePhotoServer(this.stories, [List<ReviewPhoto>? photos])
    : photos = photos ?? <ReviewPhoto>[reviewPhoto()];

  final FakeEditorialServer stories;
  List<ReviewPhoto> photos;
  EditorialFailureKind? failWith;

  /// Scheitert nur beim Bild selbst.
  EditorialFailureKind? failPicture;

  /// Wie es bei `40001` jetzt steht.
  ReviewPhotoState? now;
  int loads = 0;
  int pictures = 0;
  final List<({PhotoReview review, String operation})> reviewed =
      <({PhotoReview review, String operation})>[];

  void _check() {
    if (failWith case final EditorialFailureKind kind) {
      throw EditorialFailure(kind);
    }
  }

  @override
  Future<List<ReviewPhoto>> photosToReview(String account) async {
    loads++;
    _check();
    return <ReviewPhoto>[
      for (final ReviewPhoto photo in photos)
        if (!stories.returned.any((r) => r.id == photo.submissionId))
          reviewPhoto(
            id: photo.id,
            submissionId: photo.submissionId,
            state: photo.state,
            width: photo.width,
            height: photo.height,
            changedAt: photo.changedAt,
            altTexts: photo.altTexts,
            wasRestored: photo.wasRestored,
            reports: photo.reports,
            isStoryOpen:
                photo.isStoryOpen &&
                !stories.approved.any(
                  (a) => a.approval.storyId == photo.submissionId,
                ),
          ),
    ];
  }

  @override
  Future<Uint8List> picture(String account, String path) async {
    pictures++;
    if (failPicture case final EditorialFailureKind kind) {
      throw EditorialFailure(kind);
    }
    _check();
    return Uint8List.fromList(<int>[1]);
  }

  @override
  Future<void> review(
    String account,
    PhotoReview review, {
    required String operation,
  }) async {
    stories.log.add('photo ${review.action.name} ${review.photo.id}');
    reviewed.add((review: review, operation: operation));
    _check();
    final int at = photos.indexWhere((p) => p.id == review.photo.id);
    if (at < 0) {
      throw EditorialFailure(EditorialFailureKind.gone, photoNow: now);
    }
    photos.removeAt(at);
  }
}
