import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_store.dart';

/// [PlaceQuestionStore] im Gerätespeicher (P130a).
///
/// Beide Schlüssel eines Kontos löscht das Abmelden (`accountScopedKeys`). Der
/// Entwurf des Gastes gehört dem Gerät.
final class KeyValuePlaceQuestionStore implements PlaceQuestionStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValuePlaceQuestionStore(this._store);

  /// Der Schlüssel des Gastes.
  static const String guestKey = 'fact_place_questions';

  /// Entwürfe und offene Fragen von [account].
  static String questionsKeyFor(String account) => '$guestKey.$account';

  /// Die letzten Antworten von [account].
  static String answersKeyFor(String account) => 'fact_place_answers.$account';

  final KeyValueStore _store;

  static String _questionsKey(String? account) =>
      account == null ? guestKey : questionsKeyFor(account);

  @override
  List<StoredPlaceQuestion> readQuestions(String? account) =>
      _read(_questionsKey(account), _questionOf);

  @override
  Future<void> writeQuestions(
    String? account,
    List<StoredPlaceQuestion> questions,
  ) => _write(_questionsKey(account), <Object>[
    for (final StoredPlaceQuestion question in questions)
      <String, Object>{
        'fact': question.factId,
        'text': question.text,
        if (question.sent case final PlaceQuestion sent)
          'sent': <String, Object>{
            'text': sent.text,
            'language': sent.languageCode,
            'operation': sent.operationId,
            if (sent.previous case final PreviousPair previous)
              'previous': <String>[previous.question, previous.answer],
          },
      },
  ]);

  @override
  List<PlaceAnswer> readAnswers(String account) =>
      _read(answersKeyFor(account), _answerOf);

  @override
  Future<void> writeAnswers(String account, List<PlaceAnswer> answers) =>
      _write(answersKeyFor(account), <Object>[
        for (final PlaceAnswer answer in answers)
          <String, Object>{
            'fact': answer.factId,
            'id': answer.questionId,
            'question': answer.question,
            'text': answer.text,
            'language': answer.languageCode,
            'reported': answer.isReported,
            'sources': <Object>[
              for (final AnswerSource source in answer.sources)
                <String, Object?>{
                  'sheet': source.isSheet,
                  'heading': source.heading,
                  'language': source.languageCode,
                  'name': source.name,
                  'link': source.link?.toString(),
                },
            ],
          },
      ]);

  List<T> _read<T extends Object>(String key, T? Function(Object?) read) {
    try {
      final Object? decoded = jsonDecode(_store.readString(key) ?? '[]');
      return <T>[
        if (decoded is List<Object?>)
          for (final Object? entry in decoded) ?read(entry),
      ];
    } on FormatException {
      return <T>[];
    }
  }

  Future<void> _write(String key, List<Object> entries) => entries.isEmpty
      ? _store.remove(key)
      : _store.writeString(key, jsonEncode(entries));

  static StoredPlaceQuestion? _questionOf(Object? entry) => switch (entry) {
    {'fact': final int factId, 'text': final String text} =>
      StoredPlaceQuestion(
        factId: factId,
        text: text,
        sent: switch (entry['sent']) {
          final Map<String, Object?> sent => _sentOf(factId, sent),
          _ => null,
        },
      ),
    _ => null,
  };

  static PlaceQuestion? _sentOf(int factId, Map<String, Object?> sent) =>
      switch (sent) {
        {
          'text': final String text,
          'language': final String languageCode,
          'operation': final String operationId,
        } =>
          PlaceQuestion(
            factId: factId,
            text: text,
            languageCode: languageCode,
            operationId: operationId,
            previous: switch (sent['previous']) {
              [final String question, final String answer] => (
                question: question,
                answer: answer,
              ),
              _ => null,
            },
          ),
        _ => null,
      };

  static PlaceAnswer? _answerOf(Object? entry) => switch (entry) {
    {
      'fact': final int factId,
      'id': final String questionId,
      'question': final String question,
      'text': final String text,
      'language': final String languageCode,
      'sources': final List<Object?> sources,
    } =>
      PlaceAnswer(
        factId: factId,
        questionId: questionId,
        question: question,
        text: text,
        languageCode: languageCode,
        isReported: entry['reported'] == true,
        sources: <AnswerSource>[
          for (final Object? source in sources) ?_sourceOf(source),
        ],
      ),
    _ => null,
  };

  static AnswerSource? _sourceOf(Object? source) => switch (source) {
    {
      'sheet': final bool isSheet,
      'heading': final String heading,
      'language': final String languageCode,
    } =>
      AnswerSource(
        isSheet: isSheet,
        heading: heading,
        languageCode: languageCode,
        name: switch (source['name']) {
          final String name => name,
          _ => null,
        },
        link: switch (source['link']) {
          final String link => Uri.tryParse(link),
          _ => null,
        },
      ),
    _ => null,
  };
}
