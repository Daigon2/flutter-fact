import 'package:fact_app/features/editorial/domain/open_story.dart';

/// Worauf die Redaktion schauen sollte, bevor sie liest. Die Reihenfolge ist
/// die auf der Seite.
enum StoryRemark {
  /// Text oder Stelle fehlt.
  unreadable,

  /// Ändert einen erschienenen Fakt. Das kann der Server noch nicht.
  published,

  /// Zu weit weg von jeder Stadt.
  noCity,

  /// Die eigene Geschichte.
  mine,

  /// Gleich daneben steht schon eine.
  nearby,

  /// Eine Telefonnummer.
  phone,

  /// Eine E-Mail-Adresse.
  mail,

  /// Ein Link im Text.
  link,

  /// Kommt unter eine andere Stadt als gewählt.
  otherCity,

  /// Keine Quelle angegeben.
  noSource,
}

/// Näher als so viele Meter ist es vielleicht dieselbe Geschichte.
const int nearbyWarningMeters = 30;

// Beginnt mit + oder 0, sonst wäre jede Jahreszahl mit Bindestrich eine.
final RegExp _phone = RegExp(r'(?<![\d.,:])(?:\+|0)\d[\d\s/().-]{4,}\d');
final RegExp _mail = RegExp(
  r'[^\s@]+@[^\s@]+\.[a-z]{2,}',
  caseSensitive: false,
);
final RegExp _link = RegExp(
  r'https?://|\bwww\.|\b[a-z0-9][a-z0-9-]*\.(?:de|com|net|org|info|shop|io|at|ch|eu)\b',
  caseSensitive: false,
);

bool _hasPhone(String text) => _phone
    .allMatches(text)
    .any(
      (RegExpMatch m) =>
          m[0]!.replaceAll(RegExp(r'\D'), '').length >= 7 &&
          // 03.10.1990 ist ein Datum.
          !RegExp(r'^\d{1,2}\.\d{1,2}\.\d{2,4}').hasMatch(m[0]!),
    );

/// Was an [story] auffällt.
List<StoryRemark> storyRemarksOf(OpenStory story) {
  final String text = <String>[
    for (final StoryText t in story.texts) ...<String>[t.title, t.body],
  ].join('\n');
  final String all = '$text\n${story.source}';
  final Set<StoryRemark> found = <StoryRemark>{
    if (!story.isReadable) StoryRemark.unreadable,
    if (story.targetFactId != null) StoryRemark.published,
    if (story.isReadable && story.cityForMap == null) StoryRemark.noCity,
    if (story.isMine) StoryRemark.mine,
    if (story.nearby.any(
      (NearbyStory n) => n.distanceMeters < nearbyWarningMeters,
    ))
      StoryRemark.nearby,
    if (_hasPhone(all)) StoryRemark.phone,
    if (_mail.hasMatch(all)) StoryRemark.mail,
    // Die Adresse einer Mail ist kein Link.
    if (_link.hasMatch(text.replaceAll(_mail, ''))) StoryRemark.link,
    if (story.cityForMap case final EditorialCity city
        when city.id != story.city?.id)
      StoryRemark.otherCity,
    if (!story.hasSourceRows) StoryRemark.noSource,
  };
  return <StoryRemark>[
    for (final StoryRemark remark in StoryRemark.values)
      if (found.contains(remark)) remark,
  ];
}
