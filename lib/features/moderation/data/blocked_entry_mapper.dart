import 'package:fact_app/features/moderation/domain/moderation.dart';

/// Eine Zeile aus `get_my_blocks`, `null`, wenn sie nicht zu lesen ist (P98).
///
/// Ein `username` an einer Geschichte wird übergangen. Der Server schickt dort
/// keinen, und käme doch einer, verriete ihn die App als Verfasser.
BlockedEntry? blockedEntryFrom(Object? row) => switch (row) {
  {'block_id': ''} => null,
  {'block_id': final String blockId, 'scope': 'player'} => BlockedPlayer(
    blockId: blockId,
    username: switch (row) {
      {'username': final String name} when name.trim().isNotEmpty => name,
      _ => null,
    },
  ),
  {'block_id': final String blockId, 'scope': 'stories'} => BlockedStoryAuthor(
    blockId: blockId,
    titles: <String, String>{
      if (row case {'fact_titles': final Map<Object?, Object?> titles})
        for (final MapEntry<Object?, Object?>(:key, :value) in titles.entries)
          if ((key, value) case (final String code, final String title))
            code: title,
    },
  ),
  _ => null,
};
