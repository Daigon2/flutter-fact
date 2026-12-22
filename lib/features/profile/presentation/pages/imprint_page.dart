import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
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
/// bewusst; die Anschrift steht als sichtbarer Platzhalter
/// ([imprintPostalAddress]).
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
    final String operatorAndAddress =
        '$imprintOperatorName\n$imprintPostalAddress';
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(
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
                      body: operatorAndAddress,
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
                      body: '$imprintOperatorName, $imprintPostalAddress',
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

/// Zurück und Titel, im Aufbau wie die Kopfzeile des Kiosks.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.backLabel,
    required this.onClose,
  });

  final String title;
  final String backLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          spacing: 10,
          children: <Widget>[
            Semantics(
              button: true,
              excludeSemantics: true,
              label: backLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(999),
                        ),
                        border: Border.all(color: colors.border2),
                      ),
                      child: Text(
                        backLabel,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 13,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 20,
                    color: colors.ink,
                  ),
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
            child: Text(
              heading,
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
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
