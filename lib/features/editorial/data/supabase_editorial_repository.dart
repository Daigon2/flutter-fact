import 'package:fact_app/features/creator/domain/story_draft.dart'
    show creatorCategoryIds, storyCategoryOf;
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter der Redaktionsseite (P141).
///
/// Lesen über `list_open_submissions` (Migration `20261223115000`),
/// zurückgeben über `transition_submission`, freigeben über
/// `approve_new_fact_submission`. Der Server prüft die Rolle bei jedem Aufruf.
class SupabaseEditorialRepository implements EditorialRepository {
  /// Erzeugt den Adapter. Ohne Antwort nach [_timeout] gilt der Server als nicht
  /// erreichbar.
  SupabaseEditorialRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// So viele holt die App je Seite, die Obergrenze des Servers.
  static const int pageSize = 50;

  /// Mehr Seiten holt sie nicht. Bei 500 offenen hilft keine Liste mehr.
  static const int maxPages = 10;

  /// Was im Protokoll des Servers steht. Nur die Redaktion liest es.
  static const String approvalReason = 'Freigegeben in der App';

  static const String _listFunction = 'list_open_submissions';

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<EditorialWaiting?> waiting(String account) async {
    try {
      final Map<String, Object?> page = await _page(account, null, 1);
      return EditorialWaiting(
        count: switch (page['waiting']) {
          final int count => count,
          _ => 0,
        },
        oldest: switch (page['items']) {
          [{'submitted_at': final String at}, ...] => _timeOf(at),
          _ => null,
        },
      );
    } on EditorialFailure catch (failure) {
      return switch (failure.kind) {
        EditorialFailureKind.notAllowed ||
        EditorialFailureKind.notAvailableYet => null,
        _ => throw failure,
      };
    }
  }

  @override
  Future<List<OpenStory>> openStories(String account) async {
    final Map<String, OpenStory> stories = <String, OpenStory>{};
    Map<String, Object?>? cursor;
    for (int page = 0; page < maxPages; page++) {
      final Map<String, Object?> answer = await _page(
        account,
        cursor,
        pageSize,
      );
      final int before = stories.length;
      if (answer['items'] case final List<Object?> items) {
        for (final Object? item in items) {
          if (_storyFrom(item) case final OpenStory story) {
            stories[story.id] = story;
          }
        }
      }
      final Object? next = answer['next_cursor'];
      if (next is! Map<String, Object?> || stories.length == before) {
        break;
      }
      cursor = next;
    }
    return stories.values.toList();
  }

  @override
  Future<void> giveBack(
    String account, {
    required String storyId,
    required int version,
    required String note,
    required String operation,
  }) => _call(account, 'transition_submission', <String, Object?>{
    'p_id': storyId,
    'p_action': 'reject',
    'p_note': note.trim(),
    'p_expected_version': version,
    'p_operation': operation,
  });

  @override
  Future<void> approve(
    String account,
    StoryApproval approval, {
    required String operation,
  }) {
    final Map<String, Object?> corrections = <String, Object?>{
      'city_id': ?approval.cityId,
      'category_id': ?approval.categoryId,
      if (approval.addedSource case final String source)
        'sources': <Object?>[
          <String, Object?>{'position': 1, 'citation': source},
        ],
      if (approval.fixes.isNotEmpty)
        'texts': approval.fixes.map(_textOf).toList(),
    };
    return _call(account, 'approve_new_fact_submission', <String, Object?>{
      'p_id': approval.storyId,
      'p_expected_version': approval.version,
      'p_quality_score': approval.quality,
      'p_translations': switch (approval.translation) {
        final StoryTextFix text => <Object?>[_textOf(text)],
        null => null,
      },
      'p_corrections': corrections.isEmpty ? null : corrections,
      'p_reason': approvalReason,
      'p_operation': operation,
    });
  }

  static Map<String, Object?> _textOf(StoryTextFix text) => <String, Object?>{
    'language_code': text.languageCode,
    'title': ?text.title,
    'body': ?text.body,
    'source_display': ?text.source,
    'place': ?text.place,
  };

  /// Der Zeiger geht so zurück, wie er kam: gerundet ließe er Geschichten aus.
  Future<Map<String, Object?>> _page(
    String account,
    Map<String, Object?>? cursor,
    int limit,
  ) async {
    final Object? answer =
        await _call(account, _listFunction, <String, Object?>{
          'p_after_submitted_at': cursor?['submitted_at'],
          'p_after_id': cursor?['id'],
          'p_limit': limit,
        });
    return answer is Map<String, Object?>
        ? answer
        : throw const EditorialFailure(
            EditorialFailureKind.unexpected,
            code: 'unreadable',
          );
  }

  /// `null`, wenn Kennung oder Stand fehlen: darüber ließe sich nichts
  /// entscheiden. Alles andere darf krumm sein.
  static OpenStory? _storyFrom(Object? item) {
    if (item is! Map<String, Object?>) {
      return null;
    }
    final DateTime? submittedAt = _timeOf(item['submitted_at']);
    if (item case {
      'id': final String id,
      'version': final int version,
    } when submittedAt != null) {
      final String? rawCategory = _text(item['category_id']);
      final String? category = storyCategoryOf(rawCategory);
      final List<String> citations = <String>[
        for (final Map<String, Object?> source in _rows(item['sources']))
          ?_text(source['citation']),
      ];
      return OpenStory(
        id: id,
        version: version,
        submittedAt: submittedAt,
        texts: <StoryText>[
          for (final Map<String, Object?> text in _rows(item['texts']))
            if ((
                  _text(text['language_code']),
                  _text(text['title']),
                  _text(text['body']),
                )
                case (
                  final String language,
                  final String? title,
                  final String body,
                ))
              StoryText(languageCode: language, title: title ?? '', body: body),
        ],
        source: citations.join('; '),
        hasSourceRows: citations.isNotEmpty,
        categoryId: creatorCategoryIds.contains(category) ? category : null,
        submittedCategoryId: rawCategory,
        latitude: _number(item['latitude']),
        longitude: _number(item['longitude']),
        placeName: _text(item['place_name']),
        isMine: item['is_mine'] == true,
        targetFactId: switch (item['target_fact_id']) {
          final int fact => fact,
          _ => null,
        },
        showsAuthorName: item['show_author_name'] == true,
        authorName: _text(item['author_name']),
        city: _cityFrom(item['city']),
        nearestCity: _cityFrom(item['nearest_city']),
        nearby: <NearbyStory>[
          for (final Map<String, Object?> near in _rows(
            item['nearest_stories'],
          ))
            if (near case {
              'fact_id': final int factId,
              'distance_m': final int distance,
            })
              NearbyStory(
                factId: factId,
                title: _text(near['title']),
                distanceMeters: distance,
              ),
        ],
        earlier: switch (item['revises']) {
          final Map<String, Object?> before => EarlierVersion(
            title: _text(before['title']),
            reason: _text(before['reason']),
          ),
          _ => null,
        },
      );
    }
    return null;
  }

  static EditorialCity? _cityFrom(Object? raw) => switch (raw) {
    {'id': final String id} => EditorialCity(
      id: id,
      name: _text(raw['name']),
      distanceMeters: switch (raw['distance_m']) {
        final int meters => meters,
        _ => null,
      },
      isWithinReach: raw['within_reach'] == true,
    ),
    _ => null,
  };

  static Iterable<Map<String, Object?>> _rows(Object? raw) =>
      raw is List<Object?>
      ? raw.whereType<Map<String, Object?>>()
      : const <Map<String, Object?>>[];

  static String? _text(Object? raw) =>
      raw is String && raw.trim().isNotEmpty ? raw.trim() : null;

  static double? _number(Object? raw) => raw is num ? raw.toDouble() : null;

  static DateTime? _timeOf(Object? raw) =>
      raw is String ? DateTime.tryParse(raw)?.toUtc() : null;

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
      throw EditorialFailure(_kindOf(error), code: error.code);
    } on Exception catch (error) {
      throw EditorialFailure(
        EditorialFailureKind.offline,
        code: '${error.runtimeType}',
      );
    }
    _ensureAccount(account);
    return answer;
  }

  static EditorialFailureKind _kindOf(PostgrestException error) =>
      switch (error.code) {
        // Derselbe Code für „keine Rolle“ und „gibt es nicht mehr“.
        '42501' when error.message.contains('submission not accessible') =>
          EditorialFailureKind.gone,
        '42501' => EditorialFailureKind.notAllowed,
        '40001' => EditorialFailureKind.gone,
        '22023' when error.message.contains('too far away') =>
          EditorialFailureKind.tooFar,
        '22023' || '0A000' => EditorialFailureKind.refused,
        '23514' => EditorialFailureKind.incomplete,
        'PGRST202' || '42883' => EditorialFailureKind.notAvailableYet,
        _ => EditorialFailureKind.unexpected,
      };

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const EditorialFailure(
        EditorialFailureKind.notAllowed,
        code: 'account_changed',
      );
    }
  }
}
