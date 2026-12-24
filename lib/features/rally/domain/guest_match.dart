/// Wer auf der Gästeliste gemeint ist, wenn jemand seinen Namen tippt
/// (`nv1-rallye-faelle.md` 2.4).
library;

import 'package:fact_app/features/rally/domain/value_objects/name_folding.dart';

/// Ein Treffer: die Stelle in der Liste und ob der Name genau stimmt.
typedef GuestMatch = ({int index, bool isExact});

/// Darunter ist ein anderer Buchstabe ein anderer Name: „Tim“ und „Tom“.
const int _typoFrom = 4;

/// Sucht [typed] in [names]. Der erste Weg, der zu genau einem Eintrag führt:
/// gleich, ein Tippfehler, der Vorname. Sonst `null`.
GuestMatch? matchGuest(List<String> names, String typed) {
  final String name = foldedName(typed);
  if (name.isEmpty) {
    return null;
  }
  final List<String> list = names.map(foldedName).toList();
  final int same = list.indexOf(name);
  if (same >= 0) {
    return (index: same, isExact: true);
  }
  int? only(bool Function(String entry) fits) {
    final List<int> hits = <int>[
      for (final (int i, String entry) in list.indexed)
        if (fits(entry)) i,
    ];
    return hits.length == 1 ? hits.single : null;
  }

  final int? near =
      (name.length < _typoFrom
          ? null
          : only((String entry) => isOneTypo(entry, name))) ??
      only((String entry) => entry.split(' ').first == name);
  return near == null ? null : (index: near, isExact: false);
}
