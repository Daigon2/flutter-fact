import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../editorial_fixtures.dart';

/// Was die Redaktion zu einem Foto entscheidet (P127, F11).
void main() {
  const PhotoWork nothing = PhotoWork(photoId: 'p1');
  final PhotoWork taken = nothing
      .decided(PhotoVerdict.take)
      .withText('de', 'Eine Uhr an der Wand.')
      .withText('en', ' A clock on the wall. ');

  group('Was noch offen ist', () {
    test('erst die Entscheidung, dann die Beschreibung', () {
      expect(photoQuestionOf(nothing), PhotoQuestion.verdict);
      expect(
        photoQuestionOf(nothing.decided(PhotoVerdict.take)),
        PhotoQuestion.texts,
      );
      expect(photoQuestionOf(taken), isNull);
    });

    test('E2: fehlt eine Sprache, bleibt es offen', () {
      for (final String code in <String>['de', 'en']) {
        expect(
          photoQuestionOf(taken.withText(code, '  ')),
          PhotoQuestion.texts,
          reason: code,
        );
      }
    });

    test('zu lang ist auch nicht fertig', () {
      expect(photoQuestionOf(taken.withText('de', 'a' * 500)), isNull);
      expect(
        photoQuestionOf(taken.withText('de', 'a' * 501)),
        PhotoQuestion.texts,
      );
    });

    test('nicht nehmen und später brauchen keine Beschreibung', () {
      expect(
        photoQuestionOf(
          nothing.decided(PhotoVerdict.refuse, reason: PhotoReason.plate),
        ),
        isNull,
      );
      expect(photoQuestionOf(nothing.decided(PhotoVerdict.later)), isNull);
    });
  });

  group('E1: was mit der Geschichte hinausgeht', () {
    PhotoReview? review(PhotoWork work, {required bool storyAppears}) =>
        photoReviewOf(reviewPhoto(), work, storyAppears: storyAppears);

    final PhotoWork refused = nothing.decided(
      PhotoVerdict.refuse,
      reason: PhotoReason.plate,
    );

    test('beides', () {
      final PhotoReview? sent = review(taken, storyAppears: true);
      expect(sent?.action, PhotoAction.approve);
      expect(sent?.altTexts, <String, String>{
        'de': 'Eine Uhr an der Wand.',
        'en': 'A clock on the wall.',
      });
      expect(sent?.reason, isNull);
    });

    test('nur der Text: das Foto geht mit seinem Grund zurück', () {
      final PhotoReview? sent = review(refused, storyAppears: true);
      expect(sent?.action, PhotoAction.reject);
      expect(sent?.reason, PhotoReason.plate);
      expect(sent?.altTexts, isEmpty);
    });

    test('nichts von beidem: auch das Nein zum Foto geht hinaus', () {
      expect(review(refused, storyAppears: false)?.action, PhotoAction.reject);
    });

    test('die Geschichte geht zurück: ein Ja zum Foto wartet mit ihr', () {
      expect(review(taken, storyAppears: false), isNull);
    });

    test('offen, halb fertig oder später: zum Foto geht nichts hinaus', () {
      for (final PhotoWork work in <PhotoWork>[
        nothing,
        nothing.decided(PhotoVerdict.take),
        nothing.decided(PhotoVerdict.later),
      ]) {
        expect(review(work, storyAppears: true), isNull);
      }
    });
  });

  group('Arbeit', () {
    test('übersteht den Gerätespeicher', () {
      final PhotoWork read = PhotoWork.fromJson(
        nothing
            .withText('de', 'Uhr')
            .decided(PhotoVerdict.refuse, reason: PhotoReason.notOwn)
            .toJson(),
      )!;
      expect(read.photoId, 'p1');
      expect(read.verdict, PhotoVerdict.refuse);
      expect(read.reason, PhotoReason.notOwn);
      expect(read.altTexts, <String, String>{'de': 'Uhr'});
    });

    test('Unlesbares gilt als nichts', () {
      expect(PhotoWork.fromJson('x'), isNull);
      expect(
        PhotoWork.fromJson(<String, Object?>{
          'id': 'p1',
          'verdict': 'refuse',
          'reason': 'neu',
          'alt': 7,
        })?.verdict,
        isNull,
        reason: 'ein Nein ohne Grund nimmt der Server nicht',
      );
    });

    test('ein neues Urteil vergisst den alten Grund, nicht den Text', () {
      final PhotoWork now = taken
          .decided(PhotoVerdict.refuse, reason: PhotoReason.person)
          .decided(PhotoVerdict.take);
      expect(now.reason, isNull);
      expect(photoQuestionOf(now), isNull);
    });
  });
}
