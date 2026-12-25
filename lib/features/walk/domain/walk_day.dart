/// Die Liste des Tages: woran jemand heute vorbeigekommen ist (P147).
///
/// Sie gehört zum Tag und nicht zum Spaziergang. Wer zweimal losgeht, hat eine
/// Liste, und dieselbe Geschichte meldet sich am selben Tag nicht noch einmal.
library;

import 'package:fact_app/features/walk/domain/walk_city_clock.dart';

/// Ab dieser Stunde darf FACT an die Liste erinnern. Vorschlag „gegen 20 Uhr“:
/// Der Ausflug ist meist vorbei, und bis Mitternacht bleibt genug Zeit.
const int walkEveningHour = 20;

/// So weit vor dem Anfang des Tages darf ein Ereignis liegen: eine Stunde für
/// eine zurückgestellte Uhr und eine für alles, was verspätet ankommt. Liegt es
/// noch weiter davor, ging die Uhr vorher falsch.
const Duration walkLongestDelay = Duration(hours: 2);

/// Eine Geschichte, an der jemand heute vorbeigekommen ist.
final class WalkDayEntry {
  /// Erzeugt den Eintrag.
  const WalkDayEntry({
    required this.storyId,
    required this.noticedAt,
    required this.hasVibrated,
    this.isRead = false,
    this.isCollected = false,
  });

  static WalkDayEntry? _tryFrom(Object? payload) {
    if (payload case <Object?, Object?>{
      'story': final int storyId,
      'at': final String at,
      'vibrated': final bool hasVibrated,
      'read': final bool isRead,
      'collected': final bool isCollected,
    }) {
      final DateTime? noticedAt = DateTime.tryParse(at);
      return noticedAt == null
          ? null
          : WalkDayEntry(
              storyId: storyId,
              noticedAt: noticedAt,
              hasVibrated: hasVibrated,
              isRead: isRead,
              isCollected: isCollected,
            );
    }
    return null;
  }

  /// Die Nummer des Fakts.
  final int storyId;

  /// Wann er sich gemeldet hat.
  final DateTime noticedAt;

  /// Ob das Handy dabei vibriert hat oder still gesammelt wurde.
  final bool hasVibrated;

  /// Ob die Geschichte geöffnet wurde.
  final bool isRead;

  /// Ob sie eingesammelt ist.
  final bool isCollected;

  WalkDayEntry _with({bool? isRead, bool? isCollected}) => WalkDayEntry(
    storyId: storyId,
    noticedAt: noticedAt,
    hasVibrated: hasVibrated,
    isRead: isRead ?? this.isRead,
    isCollected: isCollected ?? this.isCollected,
  );

  Map<String, Object?> _toPayload() => <String, Object?>{
    'story': storyId,
    'at': noticedAt.toUtc().toIso8601String(),
    'vibrated': hasVibrated,
    'read': isRead,
    'collected': isCollected,
  };
}

/// Ein Tag in der Stadt. Unveränderlich.
final class WalkDay {
  const WalkDay._({
    required this.startsAt,
    required this.endsAt,
    required this.eveningAt,
    this.entries = const <WalkDayEntry>[],
    this.isQuiet = false,
    this.wasReminded = false,
  });

  /// Der Tag, zu dem [at] nach [clock] gehört, noch ohne Einträge.
  factory WalkDay.startingAt(DateTime at, WalkCityClock clock) => WalkDay._(
    startsAt: clock.midnightBefore(at),
    endsAt: clock.midnightAfter(at),
    eveningAt: clock.hourOfDay(at, walkEveningHour),
  );

  /// Liest einen gespeicherten Tag, `null` bei jeder kaputten Form.
  static WalkDay? tryFromPayload(Object? payload) {
    if (payload case <Object?, Object?>{
      'startsAt': final String startsAt,
      'endsAt': final String endsAt,
      'eveningAt': final String eveningAt,
      'entries': final List<Object?> stored,
      'quiet': final bool isQuiet,
      'reminded': final bool wasReminded,
    }) {
      final DateTime? start = DateTime.tryParse(startsAt);
      final DateTime? end = DateTime.tryParse(endsAt);
      final DateTime? evening = DateTime.tryParse(eveningAt);
      final List<WalkDayEntry> entries = stored
          .map(WalkDayEntry._tryFrom)
          .nonNulls
          .toList();
      if (start != null &&
          end != null &&
          evening != null &&
          entries.length == stored.length) {
        return WalkDay._(
          startsAt: start,
          endsAt: end,
          eveningAt: evening,
          entries: List<WalkDayEntry>.unmodifiable(entries),
          isQuiet: isQuiet,
          wasReminded: wasReminded,
        );
      }
    }
    return null;
  }

  /// Die Mitternacht davor.
  final DateTime startsAt;

  /// Mitternacht in der Stadt. Bis dahin lässt sich alles einsammeln.
  final DateTime endsAt;

  /// Ab wann die Erinnerung kommen darf.
  final DateTime eveningAt;

  /// Die Geschichten, die älteste zuerst.
  final List<WalkDayEntry> entries;

  /// „Ruhe für heute“: keine Vibration und keine Erinnerung, die Liste sammelt
  /// weiter.
  final bool isQuiet;

  /// Ob die Erinnerung heute schon kam.
  final bool wasReminded;

  /// Ob der Tag um [at] nicht mehr gilt: weil er vorbei ist oder weil er nur
  /// durch eine falsche Uhr begonnen hat.
  bool isOverAt(DateTime at) =>
      !at.isBefore(endsAt) || at.isBefore(startsAt.subtract(walkLongestDelay));

  /// Ob [storyId] heute schon dran war.
  bool contains(int storyId) =>
      entries.any((WalkDayEntry entry) => entry.storyId == storyId);

  /// Ob um [at] die eine leise Erinnerung fällig ist (J356): abends, einmal
  /// und nur, wenn noch etwas einzusammeln ist.
  bool isReminderDueAt(DateTime at) =>
      !at.isBefore(eveningAt) &&
      !isOverAt(at) &&
      !isQuiet &&
      !wasReminded &&
      entries.any((WalkDayEntry entry) => !entry.isCollected);

  /// Der Tag, nachdem sich [storyIds] gemeldet haben.
  WalkDay withNoticed(
    Iterable<int> storyIds, {
    required DateTime at,
    required bool vibrated,
  }) => _with(
    entries: <WalkDayEntry>[
      ...entries,
      for (final int id in storyIds)
        if (!contains(id))
          WalkDayEntry(storyId: id, noticedAt: at, hasVibrated: vibrated),
    ],
  );

  /// Der Tag, nachdem [storyId] geöffnet wurde.
  WalkDay withRead(int storyId) =>
      _changing(storyId, (WalkDayEntry entry) => entry._with(isRead: true));

  /// Der Tag, nachdem [storyId] eingesammelt wurde.
  WalkDay withCollected(int storyId) => _changing(
    storyId,
    (WalkDayEntry entry) => entry._with(isCollected: true),
  );

  /// Der Tag mit oder ohne „Ruhe für heute“.
  WalkDay withQuiet(bool isQuiet) => _with(isQuiet: isQuiet);

  /// Der Tag, nachdem die Erinnerung kam.
  WalkDay afterReminder() => _with(wasReminded: true);

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
    'eveningAt': eveningAt.toUtc().toIso8601String(),
    'entries': <Object?>[
      for (final WalkDayEntry entry in entries) entry._toPayload(),
    ],
    'quiet': isQuiet,
    'reminded': wasReminded,
  };

  WalkDay _changing(int storyId, WalkDayEntry Function(WalkDayEntry) change) =>
      _with(
        entries: <WalkDayEntry>[
          for (final WalkDayEntry entry in entries)
            entry.storyId == storyId ? change(entry) : entry,
        ],
      );

  WalkDay _with({
    List<WalkDayEntry>? entries,
    bool? isQuiet,
    bool? wasReminded,
  }) => WalkDay._(
    startsAt: startsAt,
    endsAt: endsAt,
    eveningAt: eveningAt,
    entries: entries == null
        ? this.entries
        : List<WalkDayEntry>.unmodifiable(entries),
    isQuiet: isQuiet ?? this.isQuiet,
    wasReminded: wasReminded ?? this.wasReminded,
  );
}
