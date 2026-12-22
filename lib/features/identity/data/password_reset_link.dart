import 'dart:async';

/// Der Rücksprung aus der Passwort-Mail in die App, P74 (D5, J71).
///
/// Schema ist die App-Kennung `com.factguide.app` (P81), Host `passwort-neu`.
/// Dieselbe Adresse muss im Supabase-Projekt unter Authentication, URL
/// Configuration, Redirect URLs **wörtlich** stehen, sonst schickt GoTrue den
/// Link auf die Site URL (eine Webseite ohne Code-Verifier, der Tausch
/// scheitert dort). Den Eintrag in Produktion macht Dairen
/// (`docs/handover/dairen-todo.md`, Must 5); lokal steht er in
/// `supabase/config.toml`.
///
/// Wer Schema oder Host ändert, ändert ihn auch in
/// `android/app/src/main/AndroidManifest.xml` und `ios/Runner/Info.plist`;
/// `test/app/app_id_config_test.dart` prüft beides gegen diese Konstante.
const String passwordResetRedirectUrl = 'com.factguide.app://passwort-neu';

/// Ob [uri] der Rücksprung aus der Passwort-Mail ist.
///
/// Verglichen werden nur Schema und Host. Was im Link steht (Code, Fehler,
/// womöglich ein untergeschobenes Token), prüft die Datenquelle beim Einlösen.
bool isPasswordResetLink(Uri uri) {
  final Uri expected = Uri.parse(passwordResetRedirectUrl);
  return uri.scheme == expected.scheme && uri.host == expected.host;
}

/// Nimmt eingehende Links von `supabase_flutter` entgegen und hebt die
/// Rücksprünge aus der Passwort-Mail auf, bis die Anmeldung sie einlöst.
///
/// ## Warum ein Briefkasten und nicht der eingebaute Weg
///
/// `supabase_flutter` liest eingehende Links über `app_links` selbst und
/// tauscht sie ein. Scheitert das (Link abgelaufen, auf einem anderen Gerät
/// geöffnet), landet die Ausnahme als Fehlerereignis auf
/// `onAuthStateChange`, ununterscheidbar von einer gescheiterten
/// Token-Erneuerung ohne Netz (`supabase_auth.dart:302-318` in
/// `supabase_flutter 2.17.2`). Der Nutzer sähe nichts.
///
/// Die einzige öffentliche Stelle, an der das SDK den Link herausgibt, ist
/// `FlutterAuthClientOptions.detectSessionInUriPredicate`. [offer] wird dort
/// eingesetzt: es legt den Rücksprung ab und antwortet **immer** `false`,
/// damit das SDK selbst nichts eintauscht. Eingelöst wird in
/// `SupabaseAuthRemoteDataSource`, wo ein Fehlschlag als `AuthFailure`
/// ankommt. Kein neues Paket, kein eigener Zugriff auf `app_links`.
///
/// ## Warum gepuffert
///
/// Beim Kaltstart aus der Mail kommt der Link schon während
/// `Supabase.initialize`, lange bevor der Router und damit ein Hörer existiert.
/// Bis zum ersten Hörer bleibt er hier liegen; danach geht jeder Link sofort
/// durch. Jeder Link wird genau einmal zugestellt: ein Code lässt sich ohnehin
/// nur einmal eintauschen.
class PasswordResetLinkInbox {
  final List<Uri> _waiting = <Uri>[];
  final StreamController<Uri> _arrivals = StreamController<Uri>.broadcast();

  /// Für `detectSessionInUriPredicate`: legt einen Rücksprung ab und sagt dem
  /// SDK immer, dass es den Link **nicht** selbst eintauschen soll.
  ///
  /// Andere Links des Schemas gibt es nicht; sie werden verworfen, statt dem
  /// SDK überlassen. So kann kein anderer Pfad eine Sitzung setzen.
  bool offer(Uri uri) {
    if (isPasswordResetLink(uri)) {
      if (_arrivals.hasListener) {
        _arrivals.add(uri);
      } else {
        _waiting.add(uri);
      }
    }
    return false;
  }

  /// Die Rücksprünge, zuerst die aufgehobenen, dann jeder neue.
  Stream<Uri> get links => Stream<Uri>.multi((MultiStreamController<Uri> out) {
    final List<Uri> backlog = List<Uri>.of(_waiting);
    _waiting.clear();
    backlog.forEach(out.add);
    final StreamSubscription<Uri> subscription = _arrivals.stream.listen(
      out.add,
    );
    out.onCancel = subscription.cancel;
  });
}
