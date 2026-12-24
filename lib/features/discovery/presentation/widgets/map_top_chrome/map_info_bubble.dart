part of 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';

/// Welche Blase offen ist, `mapPop.kind` in `screen-map.jsx:2130`.
enum _MapInfoTopic { coins, level }

/// Die Sprechblase unter Münz-Pille oder Level-Ring, `MapInfoPop` in
/// `screen-map.jsx:814-833` (P35).
///
/// ## Woran sie hängt
///
/// Die Quelle setzt sie fest auf `top: 98` (Münzen) und `top: 146` (Level),
/// jeweils 6 Pixel unter dem Element, solange die Schrift nicht mitwächst.
/// Hier hängt sie per [LayerLink] am Element selbst und hält die 6 Pixel
/// ([gap]) auch, wenn die Pille mit der Systemschrift höher wird.
///
/// ## Einblenden
///
/// `@keyframes mapPopIn { from { opacity: 0; transform: scale(0.85)
/// translateY(-4px) } }` über 0,18 s mit `cubic-bezier(.2,.9,.3,1.2)`
/// (`index.html:87`, `screen-map.jsx:823`), Ursprung an der Pfeilspitze. Mit
/// „Bewegung reduzieren“ steht sie sofort.
@visibleForTesting
class MapInfoBubble extends StatefulWidget {
  /// Erzeugt die Blase mit Pfeil [arrowRight] Pixel vom rechten Rand.
  const MapInfoBubble({
    required this.isDark,
    required this.arrowRight,
    required this.child,
    super.key,
  });

  /// Abstand zum Element darüber: `top: 98` unter der Pille, die bei 60
  /// beginnt und 32 hoch ist.
  static const double gap = 6;

  /// `right: 12` der Blase gegen `right: 14` der Spalte.
  static const double rightOverhang = 2;

  /// `width: 'min(280px, calc(100% - 24px))'`.
  static const double maxWidth = 280;

  /// Dauer von `mapPopIn`.
  static const Duration entryDuration = Duration(milliseconds: 180);

  /// `cubic-bezier(.2,.9,.3,1.2)`, schießt leicht über.
  static const Curve entryCurve = Cubic(0.2, 0.9, 0.3, 1.2);

  /// Pfeil unter der Münz-Pille, `arrowRight={40}` (`:5047`).
  static const double coinsArrowRight = 40;

  /// Pfeil unter dem Level-Ring, `arrowRight={23}` (`:5064`).
  static const double levelArrowRight = 23;

  /// Ob die dunkle Fassung gezeichnet wird.
  final bool isDark;

  /// Abstand der Pfeilspitze vom rechten Rand.
  final double arrowRight;

  /// Der Inhalt.
  final Widget child;

  @override
  State<MapInfoBubble> createState() => _MapInfoBubbleState();
}

class _MapInfoBubbleState extends State<MapInfoBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    duration: MapInfoBubble.entryDuration,
    vsync: this,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else {
      // Endet von selbst; ein Abbruch beim Schließen ist der Normalfall.
      unawaited(_entry.forward());
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color background = widget.isDark
        ? const Color(0xFF1C1814)
        : const Color(0xFFFFFDF8);
    final Color ink = widget.isDark
        ? const Color(0xFFFDF5E8)
        : const Color(0xFF1A1208);
    final Color edge = widget.isDark
        ? const Color(0x1AFFFFFF)
        : const Color(0x14000000);
    final Widget body = Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Container(
          width: double.infinity,
          // `padding: '14px 14px 12px'`.
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            border: Border.all(color: edge),
            // `boxShadow: '0 10px 30px rgba(0,0,0,0.22)'`.
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x38000000),
                offset: Offset(0, 10),
                blurRadius: 30,
              ),
            ],
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: widget.child,
          ),
        ),
        // Der Pfeil: ein um 45 Grad gedrehtes Quadrat 14 x 14 mit Rand links
        // und oben, `top: -7`, `right: arrowRight - 7`.
        Positioned(
          top: -7,
          right: widget.arrowRight - 7,
          child: ExcludeSemantics(
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: background,
                  border: Border(
                    left: BorderSide(color: edge),
                    top: BorderSide(color: edge),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _entry,
        child: body,
        builder: (context, child) {
          final double t = MapInfoBubble.entryCurve.transform(_entry.value);
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -4 * (1 - t)),
              child: Transform.scale(
                scale: 0.85 + 0.15 * t,
                alignment: Alignment.topRight,
                origin: Offset(-widget.arrowRight, 0),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Inhalt der Münz-Blase, `screen-map.jsx:5046-5056`.
///
/// Mit dem Knopf „Zum Kiosk“, seit es den Kiosk gibt (P44b, J3, J12), als
/// Gast „Konto erstellen“ (P121). Ohne Ziel ([onAction] `null`) bleibt er weg.
class _MapCoinInfo extends StatelessWidget {
  const _MapCoinInfo({
    required this.text,
    required this.actionLabel,
    this.onAction,
  });

  final String text;

  final String actionLabel;

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final Widget body = Text(
      text,
      // `fontFamily: 'DM Sans', fontSize: 14, lineHeight: 1.45`.
      style: FactTypography.bodyText.copyWith(fontSize: 14, height: 1.45),
    );
    final VoidCallback? open = onAction;
    if (open == null) {
      return body;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        body,
        // `marginTop: 10`.
        const SizedBox(height: 10),
        _MapInfoAction(label: '$actionLabel ›', onPressed: open),
      ],
    );
  }
}

/// Inhalt der Level-Blase, `screen-map.jsx:5057-5081`.
class _MapLevelInfo extends StatelessWidget {
  const _MapLevelInfo({
    required this.xp,
    required this.strings,
    required this.isDark,
    required this.isGuest,
    required this.onCreateAccount,
    required this.onShowAll,
  });

  /// `null` heißt unbekannt (P117): dann steht nur ein Satz dazu.
  final int? xp;
  final AppStrings strings;
  final bool isDark;

  /// Ohne Konto zählt nichts, dann steht statt des Balkens ein Satz (P121).
  final bool isGuest;

  /// `null` heißt: kein Knopf „Konto erstellen“.
  final VoidCallback? onCreateAccount;

  /// `null` heißt: kein Knopf „Alle Level ansehen“.
  final VoidCallback? onShowAll;

  String _name(LevelTier tier) =>
      strings.language == AppLanguage.de ? tier.nameDe : tier.nameEn;

  @override
  Widget build(BuildContext context) {
    final int? xp = this.xp;
    if (xp == null) {
      return _withShowAll(
        Text(
          strings.text('map.levelPop.unknown'),
          style: FactTypography.bodyText.copyWith(fontSize: 14, height: 1.45),
        ),
      );
    }
    final LevelInfo info = levelForXp(xp);
    final LevelTier tier = levelTierFor(info.level);
    final int? left = storiesToNextLevel(xp);
    final String progress = left == null
        ? strings.text('level.maxed')
        : strings.text(
            left == 1 ? 'map.levelPop.toNext.one' : 'map.levelPop.toNext.other',
            params: <String, String>{
              'n': '$left',
              'name': _name(levelTierFor(info.level + 1)),
            },
          );
    return _withShowAll(
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            spacing: 8,
            children: <Widget>[
              ExcludeSemantics(
                child: Text(tier.icon, style: const TextStyle(fontSize: 22)),
              ),
              Flexible(
                child: Text(
                  strings.text(
                    'map.levelPop.title',
                    params: <String, String>{
                      'n': '${info.level}',
                      'name': _name(tier),
                    },
                  ),
                  style: FactTypography.emphasis.copyWith(fontSize: 16),
                ),
              ),
            ],
          ),
          // `margin: '10px 0 8px'`.
          const SizedBox(height: 10),
          if (!isGuest) ...<Widget>[
            MapInfoProgressBar(percent: info.percent, isDark: isDark),
            const SizedBox(height: 8),
          ],
          Text(
            isGuest ? strings.text('level.guestNote') : progress,
            style: FactTypography.bodyText.copyWith(fontSize: 14, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _withShowAll(Widget body) {
    final VoidCallback? showAll = onShowAll;
    final VoidCallback? createAccount = onCreateAccount;
    if (showAll == null && createAccount == null) {
      return body;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        body,
        if (createAccount != null) ...<Widget>[
          const SizedBox(height: 10),
          _MapInfoAction(
            label: '${strings.text('auth.createAccount')} ›',
            onPressed: createAccount,
          ),
        ],
        if (showAll != null) ...<Widget>[
          const SizedBox(height: 10),
          _MapInfoAction(
            label: '${strings.text('map.levelPop.all')} ›',
            onPressed: showAll,
          ),
        ],
      ],
    );
  }
}

/// Der Fortschrittsbalken der Level-Blase: 6 hoch, rund, Verlauf
/// `#E8380D` nach `#F5C518` (`screen-map.jsx:5069-5071`).
@visibleForTesting
class MapInfoProgressBar extends StatelessWidget {
  /// Erzeugt den Balken.
  const MapInfoProgressBar({
    required this.percent,
    required this.isDark,
    super.key,
  });

  /// Fortschritt in Prozent, 0 bis 100.
  final double percent;

  /// Ob die dunkle Fassung gezeichnet wird.
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      child: SizedBox(
        height: 6,
        child: ColoredBox(
          color: isDark ? const Color(0x1AFFFFFF) : const Color(0x14000000),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (percent / 100).clamp(0.0, 1.0),
              heightFactor: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  gradient: LinearGradient(
                    colors: <Color>[Color(0xFFE8380D), Color(0xFFF5C518)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Der rote Knopf in der Blase: `minHeight: 40`, `padding: '8px 14px'`,
/// rund, `#E8380D`, Nunito 900/14 weiß (`screen-map.jsx:5075-5078`).
class _MapInfoAction extends StatelessWidget {
  const _MapInfoAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFFE8380D),
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
          // Eine Zeile, damit der Knopf so breit wie seine Beschriftung ist
          // und die Schrift in den 40 Pixeln mittig steht.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 14,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
