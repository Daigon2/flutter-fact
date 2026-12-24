import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/features/profile/domain/imprint_details.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Impressum in der App, `/profile/imprint` (P83).
///
/// Die PWA blendet ihren Eintrag aus, bis eine Seite fertig ist
/// (`FACT_IMPRESSUM_READY`, `screen-profil.jsx:2162`), und hat damit gar
/// keins (E-249). Hier steht es in der App selbst und nicht als Link: die
/// Adressen auf der Website sind offen (J81), und ein Impressum muss
/// erreichbar sein, auch ohne Netz.
///
/// Inhalt nach dem Entwurf `docs/legal/impressum.de.md`. Was dort noch
/// `[PRÜFEN]` ist (Telefon, Umsatzsteuer, Geschäftsbezeichnung), fehlt hier
/// bewusst. Die Anschrift steht in [imprintStreetAndCity].
///
/// Alles lässt sich markieren und kopieren ([SelectionArea]), ohne dass jede
/// Zeile eine eigene Tippfläche wird.
class ImprintPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const ImprintPage({required this.onClose, super.key});

  /// „‹ Profil“ oben links. Die Route entscheidet, wohin es zurückgeht.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String address =
        '$imprintStreetAndCity\n${strings.text('imprint.country')}';
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: strings.text('profil.imprint'),
              backLabel: '‹ ${strings.text('tab.profil')}',
              onClose: onClose,
            ),
            Expanded(
              child: SelectionArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: <Widget>[
                    _Section(
                      heading: strings.text('imprint.operator'),
                      body: '$imprintOperatorName\n$address',
                    ),
                    _Section(
                      heading: strings.text('imprint.contact'),
                      body: strings.text(
                        'imprint.email',
                        params: const <String, String>{
                          'address': supportEmailAddress,
                        },
                      ),
                    ),
                    _Section(
                      heading: strings.text('imprint.responsible'),
                      body: '$imprintOperatorName, $address',
                    ),
                    _Section(
                      heading: strings.text('imprint.dispute'),
                      body: strings.text('imprint.disputeBody'),
                    ),
                    _Section(
                      heading: strings.text('imprint.mapData'),
                      body: strings.text('imprint.mapDataBody'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine Überschrift mit ihrem Text.
class _Section extends StatelessWidget {
  const _Section({required this.heading, required this.body});

  final String heading;
  final String body;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: WholeWordText(
              heading,
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 6),
          WholeWordText(
            body,
            style: FactTypography.bodyText.copyWith(
              fontSize: 15,
              color: colors.ink2,
            ),
          ),
        ],
      ),
    );
  }
}
