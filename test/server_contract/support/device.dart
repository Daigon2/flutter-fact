/// Ein Handy mit der echten Datenschicht der App (P113).
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/city/data/supabase_city_repository.dart';
import 'package:fact_app/features/collection/data/repositories/supabase_collection_repository.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/comments/data/supabase_comment_repository.dart';
import 'package:fact_app/features/comments/data/supabase_comment_review_repository.dart';
import 'package:fact_app/features/creator/data/supabase_submission_repository.dart';
import 'package:fact_app/features/daily/data/supabase_daily_repository.dart';
import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_fact_repository.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_saved_facts_repository.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/data/repositories/supabase_auth_repository.dart';
import 'package:fact_app/features/moderation/data/supabase_moderation_repository.dart';
import 'package:fact_app/features/progression/data/supabase_kiosk_repository.dart';
import 'package:fact_app/features/progression/data/supabase_leaderboard_repository.dart';
import 'package:fact_app/features/progression/data/supabase_medal_repository.dart';
import 'package:fact_app/features/progression/data/supabase_progress_repository.dart';
import 'package:fact_app/features/progression/data/supabase_showcase_repository.dart';
import 'package:fact_app/features/puzzles/data/repositories/supabase_puzzle_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/in_memory_pkce_storage.dart';
import '../../support/recording_diagnostic_sink.dart';
import 'local_stack.dart';

/// Ein Handy: ein eigener Client und dieselben Adapter wie in der App.
///
/// `Supabase.initialize` kennt nur eine Instanz je Prozess. Zwei Konten zur
/// selben Zeit brauchen zwei Clients, deshalb baut jedes Handy seinen eigenen.
class Device {
  /// Ein Handy ohne Konto.
  Device(LocalStack stack)
    : client = SupabaseClient(
        stack.url,
        stack.publishableKey,
        authOptions: AuthClientOptions(
          autoRefreshToken: false,
          pkceAsyncStorage: InMemoryPkceStorage(),
        ),
      );

  /// Der Client, für die Befehle der Redaktion, die die App nicht hat.
  final SupabaseClient client;

  /// Was die Adapter gemeldet haben, etwa unlesbare Felder.
  final RecordingDiagnosticSink diagnostics = RecordingDiagnosticSink();

  /// Wo der Link aus der Passwort-Mail ankommt.
  final PasswordResetLinkInbox resetLinks = PasswordResetLinkInbox();

  late final SupabaseAuthRepository auth = SupabaseAuthRepository(
    SupabaseAuthRemoteDataSource(client, passwordResetLinks: resetLinks.links),
  );
  late final SupabaseCityRepository cities = SupabaseCityRepository(
    client,
    diagnostics: diagnostics,
  );
  late final SupabaseFactRepository facts = SupabaseFactRepository(
    dataSource: SupabaseFactRemoteDataSource(client),
    diagnostics: diagnostics,
  );
  late final SupabaseThenAndNowRepository thenAndNow =
      SupabaseThenAndNowRepository(client);
  late final SupabaseSavedFactsRepository saved = SupabaseSavedFactsRepository(
    client,
  );
  late final SupabaseCollectionRepository collection =
      SupabaseCollectionRepository(client);
  late final SupabaseProgressRepository progress = SupabaseProgressRepository(
    client,
  );
  late final SupabasePuzzleRepository puzzles = SupabasePuzzleRepository(
    client,
  );
  late final SupabaseDailyRepository daily = SupabaseDailyRepository(client);
  late final SupabaseKioskRepository kiosk = SupabaseKioskRepository(client);
  late final SupabaseMedalRepository medals = SupabaseMedalRepository(client);
  late final SupabaseShowcaseRepository showcase = SupabaseShowcaseRepository(
    client,
  );
  late final SupabaseLeaderboardRepository leaderboard =
      SupabaseLeaderboardRepository(client, diagnostics: diagnostics);
  late final SupabaseModerationRepository moderation =
      SupabaseModerationRepository(client, diagnostics: diagnostics);
  late final SupabaseSubmissionRepository submissions =
      SupabaseSubmissionRepository(client);

  late final SupabaseCommentRepository comments = SupabaseCommentRepository(
    client,
    diagnostics: diagnostics,
  );
  late final SupabaseCommentReviewRepository commentReview =
      SupabaseCommentReviewRepository(client, diagnostics: diagnostics);

  /// Das angemeldete Konto.
  String get id => client.auth.currentUser!.id;

  /// Registriert ein Konto und übernimmt den Namen, wie die App es tut.
  Future<void> register({
    required String email,
    required String password,
    required String username,
    CityId? homeCity,
  }) async {
    await auth.signUpWithPassword(
      email: email,
      password: password,
      name: username,
      homeCity: homeCity,
    );
    await auth.claimPendingUsername();
  }

  /// Sammelt [fact], [metersNorth] Meter nördlich davon.
  Future<CollectOutcome> collect(
    Fact fact, {
    double metersNorth = 0,
    double accuracyMeters = 8,
    DateTime? measuredAtUtc,
    String? operationId,
  }) => collection.collect(
    CollectAttempt(
      factId: fact.id.value,
      latitude: fact.coordinates!.latitude + metersNorth / 111320,
      longitude: fact.coordinates!.longitude,
      accuracyMeters: accuracyMeters,
      measuredAtUtc: measuredAtUtc ?? DateTime.now().toUtc(),
      operationId: operationId ?? newOperationId(),
    ),
  );

  /// Ruft einen Befehl der Redaktion auf und liefert dessen `data`.
  Future<Map<String, Object?>> command(
    String function,
    Map<String, Object?> params,
  ) async {
    final Map<String, Object?> answer = await client.rpc<Map<String, Object?>>(
      function,
      params: <String, Object?>{...params, 'p_operation': newOperationId()},
    );
    return answer['data']! as Map<String, Object?>;
  }
}
