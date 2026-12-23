/// Warum etwas mit einem Kommentar oder Herzen nicht ging (P129).
library;

/// Der Grund. [wireName] ist der Name, den der Server in `message` nennt, und
/// derselbe steht in `can_comment.reason`.
enum CommentFailureKind {
  /// Ohne Konto geht es nicht.
  accountRequired('registered account required'),

  /// Der Server hat Kommentare abgeschaltet.
  disabled('comments disabled'),

  /// Dem Konto fehlt ein Benutzername.
  usernameRequired('username required'),

  /// Die Geschichte ist für dieses Konto nicht zu lesen.
  factUnavailable('published fact required'),

  /// Die Geschichte ist archiviert.
  factArchived('fact archived'),

  /// Das Konto hat die Geschichte nicht gesammelt.
  notCollected('fact not collected'),

  /// Leer oder zu lang.
  badLength('comment text must be 1 to 500 characters'),

  /// Eine Sprache, die der Server nicht kennt.
  badLanguage('comment language must be an app language'),

  /// Ein Link im Text.
  link('links not allowed'),

  /// Derselbe Text in den letzten 24 Stunden.
  repeated('comment repeats a recent one'),

  /// Drei Kommentare an dieser Geschichte.
  factLimit('comment limit per fact'),

  /// Zehn Kommentare in 24 Stunden.
  dayLimit('comment limit per day'),

  /// Schreibpause nach drei ernsten Ablehnungen.
  paused('comments paused'),

  /// Zu viele neue Herzen in 24 Stunden.
  likeLimit('like limit per day'),

  /// Fremd, unbekannt oder ohne Rolle. Der Server sagt nicht, was davon.
  notAllowed(''),

  /// Der Zustand passt nicht mehr, jemand war schneller.
  conflict(''),

  /// Der Grund oder die Notiz fehlt.
  invalid(''),

  /// Kein Netz, oder der Server ist gestört. Es ist nichts angekommen.
  offline(''),

  /// Die Antwort fehlt. Vielleicht ist es angekommen.
  unclear(''),

  /// Die Funktionen fehlen auf dem Server.
  notAvailableYet('');

  const CommentFailureKind(this.wireName);

  /// Der Name im Vertrag, leer ohne.
  final String wireName;

  /// Der Grund zu [name], `null` bei einem unbekannten.
  static CommentFailureKind? ofName(Object? name) =>
      name is String && name != ''
      ? values.where((CommentFailureKind k) => k.wireName == name).firstOrNull
      : null;
}

/// Ein Aufruf ging nicht.
final class CommentFailure implements Exception {
  /// Erzeugt den Fehler.
  const CommentFailure(this.kind, {this.until, this.code = ''});

  /// Warum.
  final CommentFailureKind kind;

  /// Ab wann es wieder geht, bei [CommentFailureKind.dayLimit] und
  /// [CommentFailureKind.paused].
  final DateTime? until;

  /// Ein kurzer Code für das Protokoll, nie der Text der Person.
  final String code;

  @override
  String toString() => 'CommentFailure(${kind.name} $code)';
}
