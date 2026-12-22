import 'dart:async';

import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:flutter_test/flutter_test.dart';

/// P74: der Briefkasten zwischen `supabase_flutter` und der Anmeldung.
///
/// `supabase_flutter` fragt bei jedem eingehenden Link, ob es ihn eintauschen
/// soll. [PasswordResetLinkInbox.offer] nimmt den Rücksprung aus der Mail an,
/// sagt „nein“ und legt ihn ab; eingetauscht wird in der Datenquelle, damit ein
/// Fehlschlag dort ankommt und nicht nur im Protokoll des Vendors.
void main() {
  group('isPasswordResetLink', () {
    test('erkennt den Rücksprung mit Code', () {
      expect(
        isPasswordResetLink(
          Uri.parse('com.factguide.app://passwort-neu?code=abc'),
        ),
        isTrue,
      );
    });

    test('erkennt den Rücksprung mit Fehler im Fragment', () {
      expect(
        isPasswordResetLink(
          Uri.parse(
            'com.factguide.app://passwort-neu#error=access_denied'
            '&error_code=otp_expired',
          ),
        ),
        isTrue,
      );
    });

    test('ein anderer Pfad desselben Schemas ist es nicht', () {
      expect(
        isPasswordResetLink(Uri.parse('com.factguide.app://login?code=abc')),
        isFalse,
      );
    });

    test('ein anderes Schema ist es nicht', () {
      expect(
        isPasswordResetLink(Uri.parse('de.factapp.fact://passwort-neu?code=a')),
        isFalse,
      );
      expect(
        isPasswordResetLink(Uri.parse('https://passwort-neu/?code=a')),
        isFalse,
      );
    });
  });

  group('PasswordResetLinkInbox', () {
    final Uri link = Uri.parse('com.factguide.app://passwort-neu?code=abc');

    test('sagt supabase_flutter immer nein', () {
      final PasswordResetLinkInbox inbox = PasswordResetLinkInbox();
      expect(inbox.offer(link), isFalse);
      expect(inbox.offer(Uri.parse('com.factguide.app://x?code=1')), isFalse);
    });

    test('hebt einen Link auf, der vor dem ersten Hörer kommt', () async {
      // Kaltstart: der Link kommt während `Supabase.initialize`, der Router
      // und damit der Hörer erst danach.
      final PasswordResetLinkInbox inbox = PasswordResetLinkInbox()
        ..offer(link);

      expect(await inbox.links.first, link);
    });

    test('stellt spätere Links sofort zu', () async {
      final PasswordResetLinkInbox inbox = PasswordResetLinkInbox();
      final List<Uri> seen = <Uri>[];
      final StreamSubscription<Uri> subscription = inbox.links.listen(seen.add);
      addTearDown(subscription.cancel);

      inbox.offer(link);
      await pumpEventQueue();

      expect(seen, <Uri>[link]);
    });

    test('ein Link wird nur einmal zugestellt', () async {
      final PasswordResetLinkInbox inbox = PasswordResetLinkInbox()
        ..offer(link);
      expect(await inbox.links.first, link);

      // Ein neuer Hörer, etwa nach dem Neuaufbau eines Providers, bekommt den
      // schon eingelösten Link nicht noch einmal.
      final List<Uri> seen = <Uri>[];
      final StreamSubscription<Uri> subscription = inbox.links.listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(seen, isEmpty);
    });

    test('fremde Links landen nicht im Briefkasten', () async {
      final PasswordResetLinkInbox inbox = PasswordResetLinkInbox()
        ..offer(Uri.parse('com.factguide.app://login?code=1'));
      final List<Uri> seen = <Uri>[];
      final StreamSubscription<Uri> subscription = inbox.links.listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(seen, isEmpty);
    });
  });
}
