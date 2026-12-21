import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/url_launcher_link_opener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

/// Der Adapter auf `url_launcher` (P72), ohne Plattformkanal: die
/// Startfunktion ist eingesetzt.
void main() {
  group('UrlLauncherLinkOpener', () {
    test(
      'öffnet die Adresse im externen Browser und meldet den Erfolg',
      () async {
        final List<(Uri, LaunchMode)> calls = <(Uri, LaunchMode)>[];
        final opener = UrlLauncherLinkOpener(
          launch: (Uri uri, LaunchMode mode) async {
            calls.add((uri, mode));
            return true;
          },
        );

        expect(await opener.open(privacyPolicyUri), isTrue);
        expect(calls, <(Uri, LaunchMode)>[
          (privacyPolicyUri, LaunchMode.externalApplication),
        ]);
      },
    );

    test('meldet false, wenn kein Programm die Adresse nimmt', () async {
      final opener = UrlLauncherLinkOpener(launch: (_, _) async => false);

      expect(await opener.open(privacyPolicyUri), isFalse);
    });

    test(
      'meldet false statt zu werfen, wenn die Plattform scheitert',
      () async {
        final opener = UrlLauncherLinkOpener(
          launch: (_, _) async => throw PlatformException(code: 'NO_ACTIVITY'),
        );

        expect(await opener.open(privacyPolicyUri), isFalse);
      },
    );

    test('meldet false, wenn es keinen Plattformkanal gibt', () async {
      final opener = UrlLauncherLinkOpener(
        launch: (_, _) async => throw MissingPluginException(),
      );

      expect(await opener.open(privacyPolicyUri), isFalse);
    });
  });

  test('ohne Adapter öffnet nichts und meldet das', () async {
    expect(await unavailableLinkOpener.open(privacyPolicyUri), isFalse);
  });

  test('die Datenschutzerklärung ist dieselbe Seite wie in der PWA', () {
    // `screen-profil.jsx:2157`, über https und ohne Abfrageteil.
    expect(
      privacyPolicyUri.toString(),
      'https://fact-cityguide.netlify.app/privacy.html',
    );
    expect(privacyPolicyAddress, 'fact-cityguide.netlify.app/privacy.html');
  });
}
