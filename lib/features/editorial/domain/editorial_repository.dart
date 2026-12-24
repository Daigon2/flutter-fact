import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';

/// Höchstlänge des Satzes an die Person, in Codepunkten.
const int reviewNoteMaxLength = 4000;

/// So viele Bytes nimmt der Server je Textfeld.
const int storyFieldMaxBytes = 16384;

/// Wie viel wartet.
final class EditorialWaiting {
  /// Erzeugt den Stand.
  const EditorialWaiting({required this.count, required this.oldest});

  /// Wie viele Geschichten.
  final int count;

  /// Seit wann die älteste wartet.
  final DateTime? oldest;
}

/// Neue oder geänderte Felder in einer Sprache. `null` lässt ein Feld, wie es
/// ist.
final class StoryTextFix {
  /// Erzeugt sie.
  const StoryTextFix({
    required this.languageCode,
    this.title,
    this.body,
    this.source,
    this.place,
  });

  /// Die Sprache.
  final String languageCode;

  /// Der Titel.
  final String? title;

  /// Der Text.
  final String? body;

  /// Was als Quelle dasteht.
  final String? source;

  /// Der Name der Stelle.
  final String? place;
}

/// Eine Freigabe mit allem, was die Redaktion dazugetan hat.
final class StoryApproval {
  /// Erzeugt sie.
  const StoryApproval({
    required this.storyId,
    required this.version,
    required this.quality,
    this.cityId,
    this.categoryId,
    this.addedSource,
    this.fixes = const <StoryTextFix>[],
    this.translation,
  });

  /// Welche Einreichung.
  final String storyId;

  /// Ihr Stand.
  final int version;

  /// Wie gern Rundgang und Jagd vorbeikommen, 1 bis 3.
  final int quality;

  /// Eine andere Stadt.
  final String? cityId;

  /// Eine andere Kategorie.
  final String? categoryId;

  /// Die Quelle, wenn die Person keine genannt hat.
  final String? addedSource;

  /// Änderungen an dem, was die Person geschrieben hat.
  final List<StoryTextFix> fixes;

  /// Die Sprache, die sie nicht geschrieben hat.
  final StoryTextFix? translation;
}

/// Der Server-Vertrag der Redaktionsseite (P141).
///
/// Alle Methoden werfen [EditorialFailure]. Ob jemand darf, entscheidet der
/// Server bei jedem Aufruf neu.
abstract interface class EditorialRepository {
  /// Wie viel wartet, `null` ohne Rolle.
  Future<EditorialWaiting?> waiting(String account);

  /// Alle offenen Geschichten, die älteste zuerst.
  Future<List<OpenStory>> openStories(String account);

  /// Gibt eine zurück. [note] liest die Person wörtlich.
  Future<void> giveBack(
    String account, {
    required String storyId,
    required int version,
    required String note,
    required String operation,
  });

  /// Setzt eine auf die Karte.
  Future<void> approve(
    String account,
    StoryApproval approval, {
    required String operation,
  });
}

/// Der Standard ohne Adapter. Er stellt keine Anfrage.
const EditorialRepository unavailableEditorialRepository =
    _UnavailableEditorialRepository();

class _UnavailableEditorialRepository implements EditorialRepository {
  const _UnavailableEditorialRepository();

  static const EditorialFailure _failure = EditorialFailure(
    EditorialFailureKind.notAvailableYet,
    code: 'editorial_repository_not_configured',
  );

  @override
  Future<EditorialWaiting?> waiting(String account) async => null;

  @override
  Future<List<OpenStory>> openStories(String account) async => throw _failure;

  @override
  Future<void> giveBack(
    String account, {
    required String storyId,
    required int version,
    required String note,
    required String operation,
  }) async => throw _failure;

  @override
  Future<void> approve(
    String account,
    StoryApproval approval, {
    required String operation,
  }) async => throw _failure;
}
