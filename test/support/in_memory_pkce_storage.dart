/// PKCE-Speicher im Arbeitsspeicher für `SupabaseClient` in Tests (P20).
///
/// Stand vorher wortgleich oder gleichwertig in sechs Repository-Tests.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

/// Ablage für den PKCE-Code-Verifier, im Speicher.
///
/// Nötig, weil `supabase_flutter` standardmäßig `AuthFlowType.pkce` fährt und
/// `GoTrueClient.signUp` dann eine Ablage **voraussetzt**: ohne sie bricht der
/// Vendor mit "You need to provide asyncStorage to perform pkce flow" ab, und
/// zwar als `AssertionError`, die unser `catch` in eine
/// `AuthBackendUnavailable` übersetzt. Der Testaufbau bliebe grün und prüfte
/// nichts. Gemessen, nicht vermutet.
///
/// Der Ablauf bleibt damit derselbe wie in der App. Eine Umstellung auf
/// `AuthFlowType.implicit` wäre der bequemere Weg gewesen und hätte etwas
/// anderes geprüft, als die App tut.
class InMemoryPkceStorage extends GotrueAsyncStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}
