import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf die Einreichungen (P66).
///
/// Schreiben über `public.save_submission` und
/// `public.transition_submission` (Migration `20261021225158`), lesen über
/// `public.list_my_submissions` und `public.get_my_submission` (Migration
/// `20261212084716`). Name und Münzen kommen aus `public.get_story_terms` und
/// `public.set_story_author_name` (P108). Alle verlangen ein Konto; wie bei der Vitrine prüft
/// der Adapter vor und nach jeder Anfrage, dass die Sitzung noch dem Konto
/// gehört (E-100).
class SupabaseSubmissionRepository implements SubmissionRepository {
  /// Erzeugt den Adapter. Nach [_timeout] ohne Antwort gilt der Server als
  /// nicht erreichbar, wie bei den anderen Adaptern.
  SupabaseSubmissionRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Anlegen oder Ändern eines Entwurfs.
  static const String saveFunction = 'save_submission';

  /// Zustandswechsel, hier `submit` und `withdraw`.
  static const String transitionFunction = 'transition_submission';

  /// Die eigene Liste.
  static const String listFunction = 'list_my_submissions';

  /// Eine eigene Einreichung mit Entwurf.
  static const String getFunction = 'get_my_submission';

  /// Ob es den Namen an der Geschichte gibt und was eine Freigabe bringt.
  static const String termsFunction = 'get_story_terms';

  /// Der Name an einer erschienenen Geschichte.
  static const String nameFunction = 'set_story_author_name';

  /// So viele holt die App je Seite, die Obergrenze des Servers.
  static const int pageSize = 50;

  /// So viele zeigt „Meine Geschichten“ vor P108. Dort kostet jede eine eigene
  /// Anfrage.
  static const int legacyPageSize = 20;

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  }) => _command(account, saveFunction, <String, Object?>{
    'p_id': submissionId,
    'p_target': null,
    'p_base_version': null,
    'p_payload': jsonDecode(payload),
    'p_expected_version': expectedVersion,
    'p_operation': operation,
  });

  @override
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) => _transition(
    account,
    'submit',
    submissionId: submissionId,
    expectedVersion: expectedVersion,
    operation: operation,
  );

  @override
  Future<SubmissionReceipt> withdraw(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) => _transition(
    account,
    'withdraw',
    submissionId: submissionId,
    expectedVersion: expectedVersion,
    operation: operation,
  );

  Future<SubmissionReceipt> _transition(
    String account,
    String action, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) => _command(account, transitionFunction, <String, Object?>{
    'p_id': submissionId,
    'p_action': action,
    'p_note': null,
    'p_expected_version': expectedVersion,
    'p_operation': operation,
  });

  @override
  Future<SubmissionReceipt> status(
    String account, {
    required String submissionId,
  }) async {
    final Object? answer = await _call(account, getFunction, <String, Object?>{
      'p_id': submissionId,
    });
    try {
      final Map<String, Object?> detail = answer! as Map<String, Object?>;
      return SubmissionReceipt(
        submissionId: submissionId,
        state: SubmissionState.ofName(detail['state'])!,
        version: (detail['version']! as num).toInt(),
      );
    } on Object {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
  }

  @override
  Future<List<MySubmission>> mine(String account) async {
    final List<MySubmission> rows = await _list(account);
    if (rows.every((MySubmission row) => row.isReadable)) {
      return rows;
    }
    // Vor P108 nennt die Liste keinen Titel; er steht nur im Entwurf. Fehlt
    // er, bleibt der Eintrag mit „Ohne Titel“ stehen (D27).
    return Future.wait(<Future<MySubmission>>[
      for (final MySubmission row in rows.take(legacyPageSize))
        _detailed(account, row),
    ]);
  }

  @override
  Future<List<MySubmission>> waiting(String account) async => <MySubmission>[
    for (final MySubmission row in await _list(account))
      if (row.isWaitingOnMap) row,
  ];

  @override
  Future<MyStory> story(String account, String id) async {
    final Object? answer = await _call(account, getFunction, <String, Object?>{
      'p_id': id,
    });
    try {
      final Map<String, Object?> detail = answer! as Map<String, Object?>;
      final Map<String, Object?> payload =
          detail['draft_payload']! as Map<String, Object?>;
      final Map<String, Object?> text =
          (payload['texts']! as List<Object?>).first! as Map<String, Object?>;
      final SubmissionState state = SubmissionState.ofName(detail['state'])!;
      return MyStory(
        id: id,
        state: state,
        title: _text(text['title']) ?? '',
        body: _text(text['body'])!,
        languageCode: _text(text['language_code']),
        categoryId: storyCategoryOf(_text(payload['category_id'])),
        source: _sourcesOf(payload['sources']),
        place: StoryPlace.fromJson(<String, Object?>{
          ...payload,
          'name': _text(payload['place_name']),
        }),
        reviewNote: state == SubmissionState.rejected
            ? _text(detail['review_note'])
            : null,
        revisedBy: _successorOf(detail),
        revisesId: _text(payload['revises_submission_id']),
        saved: switch (detail['version']) {
          final num version when state == SubmissionState.draft => (
            payload: jsonEncode(payload),
            version: version.toInt(),
          ),
          _ => null,
        },
        factId: switch (detail['fact_id']) {
          final num fact => fact.toInt(),
          _ => null,
        },
        showsAuthorName: detail['show_author_name'] == true,
        takenDown: _takedownOf(detail),
        published: _publishedOf(
          detail['published'],
          languageCode: _text(text['language_code']),
        ),
      );
    } on Object {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
  }

  @override
  Future<StoryTerms> terms(String account) async {
    final Object? answer = await _call(
      account,
      termsFunction,
      const <String, Object?>{},
    );
    if (answer is! Map<String, Object?>) {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
    // Im Zweifel verspricht die App nichts.
    return StoryTerms(
      canShowName: answer['author_name'] == true,
      approvalCoins: switch (answer['approval_coins']) {
        final num coins when coins > 0 => coins.toInt(),
        _ => 0,
      },
      takesPlaceName: answer['place_name'] == true,
    );
  }

  @override
  Future<bool> setAuthorName(
    String account, {
    required int factId,
    required bool isShown,
    required String operation,
  }) async {
    final Object? answer = await _call(account, nameFunction, <String, Object?>{
      'p_fact_id': factId,
      'p_visible': isShown,
      'p_operation': operation,
    });
    if (answer case {'data': {'show_author_name': final bool confirmed}}) {
      return confirmed;
    }
    throw const SubmissionFailure(
      SubmissionFailureKind.unavailable,
      'unreadable',
    );
  }

  /// Fehlt vor P110. Unlesbar gilt wie keine: der Server lehnt eine zweite
  /// Fassung ohnehin ab.
  static StorySuccessor? _successorOf(Map<String, Object?> row) {
    final Object? raw = row['revised_by'];
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final String? id = _text(raw['id']);
    final SubmissionState? state = SubmissionState.ofName(raw['state']);
    return id == null || state == null ? null : (id: id, state: state);
  }

  /// Fehlt vor P121 und solange sie auf der Karte steht. Ein unlesbarer
  /// Zeitpunkt nimmt die Aussage nicht zurück.
  static StoryTakedown? _takedownOf(Map<String, Object?> row) {
    final Object? raw = row['taken_down'];
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? at = raw['at'];
    return (
      at: at is String ? DateTime.tryParse(at)?.toUtc() : null,
      reason: _text(raw['reason']),
    );
  }

  /// Die erschienene Fassung in [languageCode]. `null` heißt, die App zeigt die
  /// eingereichte: ein Server vor P121, oder die Sprache fehlt.
  static PublishedStory? _publishedOf(
    Object? raw, {
    required String? languageCode,
  }) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? texts = raw['texts'];
    for (final Object? text
        in texts is List<Object?> ? texts : const <Object?>[]) {
      if (text is Map<String, Object?> &&
          text['language_code'] == languageCode) {
        final String? title = _text(text['title']);
        final String? body = _text(text['body']);
        return title == null || body == null
            ? null
            : (
                title: title,
                body: body,
                source: _text(text['source_display']) ?? '',
                categoryId: storyCategoryOf(_text(raw['category_id'])),
              );
      }
    }
    return null;
  }

  static String? _text(Object? raw) =>
      raw is String && raw.trim().isNotEmpty ? raw.trim() : null;

  static String _sourcesOf(Object? raw) => <String>[
    if (raw is List<Object?>)
      for (final Object? source in raw)
        if (source is Map<String, Object?>) ?_text(source['citation']),
  ].join(', ');

  /// Alle Seiten, damit auch die älteste Geschichte noch zu öffnen und ihr Name
  /// noch zu ändern ist (P111). Vor P108 nur die erste.
  Future<List<MySubmission>> _list(String account) async {
    final Map<String, MySubmission> rows = <String, MySubmission>{};
    Map<String, Object?>? cursor;
    do {
      final Object? answer = await _call(
        account,
        listFunction,
        <String, Object?>{
          'p_limit': pageSize,
          if (cursor != null) ...<String, Object?>{
            'p_before_created_at': cursor['created_at'],
            'p_before_id': cursor['id'],
          },
        },
      );
      final int before = rows.length;
      try {
        final Map<String, Object?> page = answer! as Map<String, Object?>;
        for (final Object? item in page['items']! as List<Object?>) {
          final MySubmission row = _row(item! as Map<String, Object?>);
          rows[row.id] = row;
        }
        cursor = page['next_cursor'] as Map<String, Object?>?;
      } on Object {
        throw const SubmissionFailure(
          SubmissionFailureKind.unavailable,
          'unreadable',
        );
      }
      if (rows.length == before) {
        // Nichts Neues: ein Zeiger, der stehen bleibt, liefe ewig.
        break;
      }
    } while (cursor != null && rows.values.last.isReadable);
    return rows.values.toList();
  }

  Future<MySubmission> _detailed(String account, MySubmission row) async {
    String? title;
    String? note;
    String? categoryId;
    try {
      final Map<String, Object?> detail =
          (await _call(account, getFunction, <String, Object?>{
                'p_id': row.id,
              }))!
              as Map<String, Object?>;
      final Object? payload = detail['draft_payload'];
      title = _titleOf(payload);
      categoryId = payload is Map<String, Object?>
          ? storyCategoryOf(_text(payload['category_id']))
          : null;
      note = _text(detail['review_note']);
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.account) {
        rethrow;
      }
    } on Object {
      // Unlesbarer Entwurf: der Eintrag bleibt ohne Titel.
    }
    return MySubmission(
      id: row.id,
      state: row.state,
      createdAt: row.createdAt,
      title: title,
      reviewNote: row.state == SubmissionState.rejected ? note : null,
      categoryId: categoryId,
    );
  }

  static String? _titleOf(Object? payload) {
    if (payload is! Map<String, Object?>) {
      return null;
    }
    final Object? texts = payload['texts'];
    if (texts is! List<Object?>) {
      return null;
    }
    for (final Object? text in texts) {
      if (text is Map<String, Object?>) {
        final String? title = _text(text['title']);
        if (title != null) {
          return title;
        }
      }
    }
    return null;
  }

  /// Die fünf Felder aus P108 sind immer alle da oder keines.
  static MySubmission _row(Map<String, Object?> item) => MySubmission(
    id: item['id']! as String,
    state: SubmissionState.ofName(item['state'])!,
    createdAt: DateTime.parse(item['created_at']! as String).toUtc(),
    title: _text(item['title']),
    reviewNote: _text(item['review_note']),
    categoryId: storyCategoryOf(_text(item['category_id'])),
    place: StoryPlace.fromJson(item),
    isReadable: item.containsKey('latitude'),
    revisedBy: _successorOf(item),
    takenDown: _takedownOf(item),
  );

  Future<SubmissionReceipt> _command(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    final Object? answer = await _call(account, function, params);
    try {
      final Map<String, Object?> map = answer! as Map<String, Object?>;
      final Map<String, Object?> data = map['data']! as Map<String, Object?>;
      return SubmissionReceipt(
        submissionId: data['submission_id']! as String,
        state: SubmissionState.ofName(data['state'])!,
        version: (map['entity_version']! as num).toInt(),
      );
    } on Object {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
  }

  Future<Object?> _call(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      throw SubmissionFailure(switch (error.code) {
        '42501' => SubmissionFailureKind.account,
        '22023' => SubmissionFailureKind.invalid,
        '40001' => SubmissionFailureKind.conflict,
        '23505' => SubmissionFailureKind.superseded,
        '23514' => SubmissionFailureKind.tooShort,
        '54000' => SubmissionFailureKind.limitReached,
        _ => SubmissionFailureKind.unavailable,
      }, '${error.code}');
    } on Exception catch (error) {
      // Netzfehler oder keine Antwort: der Befehl ist vielleicht angekommen. Wer erneut sendet,
      // nimmt dieselbe Kennung, und der Server antwortet aus dem Beleg.
      throw SubmissionFailure(SubmissionFailureKind.unavailable, '$error');
    }
    _ensureAccount(account);
    return answer;
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const SubmissionFailure(
        SubmissionFailureKind.account,
        'account_changed',
      );
    }
  }
}
