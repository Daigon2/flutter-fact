import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/comments/domain/comment_device_stores.dart';

/// [CommentDraftStore] im Gerätespeicher (P129b).
///
/// Der Entwurf eines Kontos liegt unter seinem eigenen Schlüssel, und das
/// Abmelden löscht ihn (`accountScopedKeys`). Der des Gastes gehört dem Gerät
/// und bleibt.
final class KeyValueCommentDraftStore implements CommentDraftStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueCommentDraftStore(this._store);

  /// Der Schlüssel des Gastes.
  static const String guestKey = 'fact_comment_drafts';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String account) => '$guestKey.$account';

  final KeyValueStore _store;

  static String _key(String? account) =>
      account == null ? guestKey : storageKeyFor(account);

  @override
  List<StoredCommentDraft> read(String? account) {
    try {
      final Object? decoded = jsonDecode(
        _store.readString(_key(account)) ?? '[]',
      );
      return <StoredCommentDraft>[
        if (decoded is List<Object?>)
          for (final Object? entry in decoded)
            if (entry case {
              'fact': final int factId,
              'text': final String text,
            })
              StoredCommentDraft(
                factId: factId,
                text: text,
                sent: switch (entry['sent']) {
                  {
                    'text': final String text,
                    'language': final String languageCode,
                    'operation': final String operationId,
                  } =>
                    (
                      text: text,
                      languageCode: languageCode,
                      operationId: operationId,
                    ),
                  _ => null,
                },
              ),
      ];
    } on FormatException {
      return const <StoredCommentDraft>[];
    }
  }

  @override
  Future<void> write(String? account, List<StoredCommentDraft> drafts) =>
      drafts.isEmpty
      ? _store.remove(_key(account))
      : _store.writeString(
          _key(account),
          jsonEncode(<Map<String, Object?>>[
            for (final StoredCommentDraft draft in drafts)
              <String, Object?>{
                'fact': draft.factId,
                'text': draft.text,
                if (draft.sent case final SentComment sent)
                  'sent': <String, String>{
                    'text': sent.text,
                    'language': sent.languageCode,
                    'operation': sent.operationId,
                  },
              },
          ]),
        );
}

/// [GuestLikeStore] im Gerätespeicher (P129c).
final class KeyValueGuestLikeStore implements GuestLikeStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueGuestLikeStore(this._store);

  /// Der einzige Schlüssel. Er gehört dem Gast, nicht einem Konto.
  static const String storageKey = 'fact_guest_likes';

  final KeyValueStore _store;

  @override
  List<int> read() {
    try {
      final Object? decoded = jsonDecode(_store.readString(storageKey) ?? '[]');
      return <int>[if (decoded is List<Object?>) ...decoded.whereType<int>()];
    } on FormatException {
      return const <int>[];
    }
  }

  @override
  Future<void> write(List<int> factIds) => factIds.isEmpty
      ? _store.remove(storageKey)
      : _store.writeString(storageKey, jsonEncode(factIds));
}
