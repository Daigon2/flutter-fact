import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/comments/domain/comment_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// B7 und F17: dieselben Beispiele wie auf dem Server.
void main() {
  final Map<String, Object?> examples =
      jsonDecode(
            File(
              'test/features/comments/domain/comment_text_examples.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  List<String> of(String name) => (examples[name]! as List<Object?>).cast();

  test('clean', () {
    for (final Object? pair in examples['clean']! as List<Object?>) {
      final List<Object?> both = pair! as List<Object?>;
      expect(cleanCommentText(both[0]! as String), both[1], reason: '$both');
    }
  });

  test('links', () {
    for (final String text in of('links')) {
      expect(checkCommentText(text), CommentTextIssue.link, reason: text);
    }
    for (final String text in of('notLinks')) {
      expect(checkCommentText(text), isNull, reason: text);
    }
  });

  test('empty', () {
    for (final String text in <String>['', '   ', '\n', ...of('invisible')]) {
      expect(checkCommentText(text), CommentTextIssue.empty, reason: text);
    }
  });

  test('length counts code points after cleaning', () {
    const String family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
    expect(checkCommentText('a' * 500), isNull);
    expect(checkCommentText('  ${'a' * 500}\u200B '), isNull);
    expect(checkCommentText('a' * 501), CommentTextIssue.tooLong);
    expect(commentLength(family * 100), 500);
    expect(checkCommentText(family * 100), isNull);
    expect(checkCommentText('${family * 100}a'), CommentTextIssue.tooLong);
  });
}
