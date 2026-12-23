/// Kommentar und Herz, wie die App sie kennt (P129a).
///
/// Der Vertrag steht in `docs/rebuild/nv1-kommentare-und-guide.md`, Abschnitt 4
/// und 5.
library;

import 'package:fact_app/features/comments/domain/comment_failure.dart';

/// Wo ein Kommentar steht. Die Übergänge kennt nur der Server.
enum CommentState {
  /// Wartet auf die Prüfung, nur die Person selbst sieht ihn.
  pending,

  /// Für alle zu lesen.
  visible,

  /// Von der Moderation abgelehnt, war nie zu sehen.
  rejected,

  /// Von der Moderation entfernt, war schon zu sehen.
  removed,

  /// Von der Person selbst gelöscht.
  deleted;

  /// Ein Zustand, den diese App nicht kennt, gilt als [pending]: sie behauptet
  /// dann nichts Falsches und zeigt „Wird noch geprüft“.
  static CommentState ofName(Object? name) =>
      values.where((CommentState s) => s.name == name).firstOrNull ?? pending;
}

/// Warum die Moderation einen Kommentar abgelehnt oder entfernt hat, in der
/// Reihenfolge des Servers.
enum CommentReason {
  /// Beleidigend.
  offensive('offensive'),

  /// Sexueller Inhalt.
  sexual('sexual'),

  /// Gewalt.
  violence('violence'),

  /// Werbung.
  spam('spam'),

  /// Private Angaben über andere.
  personalData('personal_data'),

  /// Gibt sich als jemand anderes aus.
  impersonation('impersonation'),

  /// Hat nichts mit dem Ort zu tun.
  offTopic('off_topic'),

  /// Inzwischen überholt. Mild: das Vertrauen bleibt.
  outdated('outdated'),

  /// Verrät ein Rätsel. Mild: das Vertrauen bleibt.
  spoiler('spoiler'),

  /// Etwas anderes, verlangt eine Notiz.
  other('other');

  const CommentReason(this.wireName);

  /// Der Wert im Vertrag.
  final String wireName;

  /// Der Grund zu [name], `null` bei einem unbekannten.
  static CommentReason? ofName(Object? name) =>
      values.where((CommentReason r) => r.wireName == name).firstOrNull;
}

/// Ein Kommentar unter einer Geschichte.
final class Comment {
  /// Erzeugt den Kommentar.
  const Comment({
    required this.id,
    required this.text,
    required this.languageCode,
    required this.state,
    required this.shownAt,
    required this.isMine,
    this.username,
    this.isAuthor = false,
    this.reason,
    this.note,
  });

  /// Die Kennung.
  final String id;

  /// Der Text.
  final String text;

  /// Die Sprache der App beim Schreiben.
  final String languageCode;

  /// Der Zustand.
  final CommentState state;

  /// Wann er sichtbar wurde, bei einem eigenen wartenden: wann er geschrieben
  /// wurde.
  final DateTime shownAt;

  /// Ob er vom angemeldeten Konto ist.
  final bool isMine;

  /// Der Benutzername, `null`, wenn er ausgeblendet ist.
  final String? username;

  /// Ob ihn die Verfasserin der Geschichte schrieb und ihr Name dort steht.
  final bool isAuthor;

  /// Warum er abgelehnt oder entfernt wurde, soweit diese App den Grund kennt.
  final CommentReason? reason;

  /// Die Notiz der Moderation an die Person.
  final String? note;
}

/// Ob das Konto hier schreiben darf.
final class CommentPermission {
  /// Schreiben geht.
  const CommentPermission.granted() : refusal = null, until = null;

  /// Schreiben geht nicht, aus dem Grund [refusal].
  const CommentPermission.refused(
    CommentFailureKind this.refusal, {
    this.until,
  });

  /// Warum nicht, `null`, wenn es geht.
  final CommentFailureKind? refusal;

  /// Ab wann es wieder geht, soweit der Grund ein Ende hat.
  final DateTime? until;
}

/// Eine Seite Kommentare zu einer Geschichte.
final class CommentPage {
  /// Erzeugt die Seite.
  const CommentPage({
    required this.commentsEnabled,
    required this.likesEnabled,
    required this.serverTime,
    required this.commentCount,
    required this.likeCount,
    required this.isLiked,
    required this.permission,
    required this.coinsPossible,
    required this.mine,
    required this.items,
    required this.nextCursor,
  });

  /// Ob der Server Kommentare zeigt.
  final bool commentsEnabled;

  /// Ob der Server Herzen zeigt.
  final bool likesEnabled;

  /// Die Uhr des Servers. „vor 2 Stunden“ rechnet nur damit.
  final DateTime serverTime;

  /// Wie viele dieselbe Person öffnen kann.
  final int commentCount;

  /// Alle Herzen, auch die von Blockierten.
  final int likeCount;

  /// Ob das Konto ein Herz gegeben hat.
  final bool isLiked;

  /// Ob das Konto schreiben darf.
  final CommentPermission permission;

  /// Ob ein Kommentar jetzt Coins brächte. Fehlt das Feld, verspricht die App
  /// keine.
  final bool coinsPossible;

  /// Eigene, die nur die Person selbst sieht. Nur auf der ersten Seite.
  final List<Comment> mine;

  /// Sichtbare, neueste zuerst.
  final List<Comment> items;

  /// Zeiger auf die nächste Seite, `null` am Ende.
  final String? nextCursor;
}

/// Was beim Schreiben hinausgeht.
final class CommentDraft {
  /// Erzeugt den Entwurf.
  const CommentDraft({
    required this.factId,
    required this.text,
    required this.languageCode,
    required this.operationId,
  });

  /// Zu welcher Geschichte.
  final int factId;

  /// Der aufgeräumte Text.
  final String text;

  /// Die Sprache der App.
  final String languageCode;

  /// Dieselbe Kennung bei jeder Wiederholung.
  final String operationId;
}

/// Was der Server nach dem Schreiben sagt. Den Text wiederholt er nie (E-446).
final class PostedComment {
  /// Erzeugt die Antwort.
  const PostedComment({
    required this.id,
    required this.state,
    required this.creditedCoins,
    required this.coinBalance,
  });

  /// Die Kennung.
  final String id;

  /// Wartend oder gleich sichtbar.
  final CommentState state;

  /// Gerade gutgeschriebene Coins.
  final int creditedCoins;

  /// Der neue Stand, `null`, wenn der Server keinen nennt.
  final int? coinBalance;
}

/// Der Stand eines Herzens nach dem Setzen.
typedef LikeState = ({bool isLiked, int likeCount});

/// Ein eigener Kommentar unter „Meine Kommentare“.
final class MyComment {
  /// Erzeugt den Eintrag.
  const MyComment({
    required this.id,
    required this.factId,
    required this.titles,
    required this.text,
    required this.state,
    required this.createdAt,
    this.reason,
    this.note,
  });

  /// Die Kennung.
  final String id;

  /// Zu welcher Geschichte.
  final int factId;

  /// Der Titel der Geschichte je Sprache. Leer, wenn sie nicht mehr zu sehen
  /// ist.
  final Map<String, String> titles;

  /// Der Text.
  final String text;

  /// Der Zustand.
  final CommentState state;

  /// Wann er geschrieben wurde.
  final DateTime createdAt;

  /// Warum er abgelehnt oder entfernt wurde.
  final CommentReason? reason;

  /// Die Notiz der Moderation.
  final String? note;

  /// Der Titel für [languageCode], sonst Deutsch, Englisch oder irgendeiner.
  String? titleIn(String languageCode) =>
      titles[languageCode] ??
      titles['de'] ??
      titles['en'] ??
      titles.values.firstOrNull;
}

/// Eine Seite eigener Kommentare.
typedef MyCommentsPage = ({List<MyComment> items, String? nextCursor});

/// Wie viele neue eine Geschichte hat. „Meine Geschichten“ kennt nur die
/// Einreichung, nicht den Fakt, der daraus wurde; deshalb nennt der Server
/// beide.
typedef StoryNews = ({int count, String? submissionId});

/// Neue Kommentare unter den eigenen Geschichten.
final class CommentNews {
  /// Erzeugt den Stand.
  const CommentNews({required this.stories, required this.serverTime});

  /// Die Geschichten mit neuen, nach ihrer Kennung.
  final Map<int, StoryNews> stories;

  /// Die Uhr des Servers.
  final DateTime serverTime;
}
