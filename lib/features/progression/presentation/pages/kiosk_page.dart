import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Kiosk, `ProfKiosk` in `screen-profil.jsx:471-844` und die Kopfzeile
/// `:1585-1600` (P44b).
///
/// Katalog, Preis, Besitz und Kauf kommen vom Server (`kioskCatalogProvider`,
/// `kioskPurchaseProvider`), Namen und Farben aus [kioskLooks]. Abweichungen
/// von der Quelle, alle mit Grund in `docs/rebuild/p44-kiosk.md`:
///
/// * Ein Gast sieht alles, kaufen geht nur mit Konto (Runde 2). Die PWA
///   bucht auch für Gäste, aber nur im Gerät.
/// * Seit P44c steht die 3D-Figur mit der Kleidung über der Abteilung
///   „Avatar“ und in der Anprobe ([figureBuilder]). Sie schaut nach vorn und
///   lässt sich nicht drehen; die PWA dreht sie per Wischen.
/// * Unter jeder Abteilung steht die Erklärung der PWA, aber nur, wo die
///   Wirkung wirklich zu sehen ist; sonst ein ehrlicher Satz (J60, P44c).
class KioskPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const KioskPage({
    required this.onClose,
    required this.onSignIn,
    this.figure = '👦',
    this.coinsPerStory = 50,
    this.cityNames = const <String, String>{},
    this.figureBuilder,
    super.key,
  });

  /// Zurück, woher der Nutzer kam.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Die gewählte Figur als Symbol, aus `settings`.
  final String figure;

  /// Die 3D-Figur mit den Teilen je Platz (P44c), von `KioskRoute`
  /// hereingereicht. `null` im Test: dann Symbol und Farben.
  final KioskFigureBuilder? figureBuilder;

  /// Münzen je gesammelter Geschichte, für „Sammle noch N Geschichten“.
  final int coinsPerStory;

  /// Namen der Städte nach Kennung, für Stadt-Teile.
  final Map<String, String> cityNames;

  /// Schlüssel der Zeile eines Teils.
  static Key rowKey(String itemKey) => ValueKey<String>('kiosk-row-$itemKey');

  /// Schlüssel des Knopfs einer Zeile.
  static Key rowButtonKey(String slot, String? itemKey) =>
      ValueKey<String>('kiosk-btn-$slot-${itemKey ?? 'standard'}');

  /// Schlüssel des Reiters einer Abteilung.
  static Key tabKey(String category) => ValueKey<String>('kiosk-tab-$category');

  /// Schlüssel des Hauptknopfs im Kaufblatt.
  static const Key sheetActionKey = ValueKey<String>('kiosk-sheet-action');

  /// Schlüssel der Bühne mit der Figur, für Tests (P123).
  static const Key figureStageKey = Key('kiosk-figure-stage');

  /// Schlüssel der Zeile unter den Reitern, für Tests (P44c).
  static const Key categorySubKey = ValueKey<String>('kiosk-category-sub');

  @override
  ConsumerState<KioskPage> createState() => _KioskPageState();
}

class _KioskPageState extends ConsumerState<KioskPage> {
  String _category = kioskCategories.first.key;
  String? _openSlot;
  bool _equipFailed = false;

  @override
  void initState() {
    super.initState();
    // Wer hier ist, braucht den Hinweis auf der Karte nicht mehr (P131e).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(kioskNudgeProvider.notifier).dismiss();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? account = ref.watch(progressionAccountProvider);
    final AsyncValue<KioskCatalog> catalog = ref.watch(
      kioskCatalogProvider(account),
    );
    final KioskEquipment equipment = account == null
        ? KioskEquipment.none
        : ref.watch(kioskEquipmentProvider(account)).value ??
              KioskEquipment.none;
    final KioskPurchaseState purchase = account == null
        ? KioskPurchaseState.idle
        : ref.watch(kioskPurchaseProvider(account));
    // Bei großer Schrift nähme der Kopf fest oben fast den halben Schirm.
    // Dann rollt er mit (E-618).
    final bool headerScrolls = _isLarge(context);
    final Widget header = _Header(
      strings: strings,
      colors: colors,
      coins: account == null
          ? null
          : ref.watch(knownProgressProvider)?.coinBalance,
      onClose: widget.onClose,
    );
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!headerScrolls) header,
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  headerScrolls ? 0 : 12,
                  16,
                  32,
                ),
                children: <Widget>[
                  if (headerScrolls) ...<Widget>[
                    header,
                    const SizedBox(height: 12),
                  ],
                  WholeWordText(
                    strings.text('kiosk.intro'),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      height: 1.45,
                      color: colors.ink3Text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (account == null) ...<Widget>[
                    _Notice(
                      text: strings.text('kiosk.guestHint'),
                      colors: colors,
                      action: _PillButton(
                        label: strings.text('auth.signIn'),
                        filled: true,
                        onTap: widget.onSignIn,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (purchase.done case final KioskPurchase done)
                    _Status(
                      text:
                          '✓ ${strings.text('kiosk.bought', params: <String, String>{'name': _nameOf(strings, done.itemKey, '')})}',
                      colors: colors,
                    ),
                  if (_equipFailed)
                    _Status(
                      text: ref.watch(failedTextProvider('kiosk.equipFailed')),
                      colors: colors,
                    ),
                  ...switch (catalog) {
                    AsyncData<KioskCatalog>(value: final KioskCatalog c) =>
                      _catalog(context, strings, colors, c, equipment, account),
                    AsyncError<KioskCatalog>() => <Widget>[
                      _Notice(
                        text: ref.watch(failedTextProvider('kiosk.loadFailed')),
                        colors: colors,
                        action: _PillButton(
                          label: strings.text('kiosk.retry'),
                          onTap: () => ref
                              .read(loadRecoveryProvider)
                              .retryNow(also: kioskCatalogProvider(account)),
                        ),
                      ),
                    ],
                    _ => <Widget>[
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ],
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _catalog(
    BuildContext context,
    AppStrings strings,
    FactColors colors,
    KioskCatalog catalog,
    KioskEquipment equipment,
    String? account,
  ) {
    final List<KioskCategory> categories = <KioskCategory>[
      for (final KioskCategory c in kioskCategories)
        if (c.slots.any((String s) => catalog.inSlot(s).isNotEmpty)) c,
    ];
    if (categories.isEmpty) {
      return const <Widget>[];
    }
    final KioskCategory category = categories.firstWhere(
      (KioskCategory c) => c.key == _category,
      orElse: () => categories.first,
    );
    final List<String> slots = <String>[
      for (final String s in category.slots)
        if (catalog.inSlot(s).isNotEmpty) s,
    ];
    final int level = catalog.level ?? 1;
    return <Widget>[
      // Reiter, `role="tablist"`, `:726-741`.
      // Ohne Abschneiden am Seitenrand laufen die Reiter bis an die Kante des
      // Bildschirms, wie mit `margin: 0 -16px` in der Quelle.
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          spacing: 6,
          children: <Widget>[
            for (final KioskCategory c in categories)
              _PillButton(
                key: KioskPage.tabKey(c.key),
                label: strings.text(c.titleKey),
                filled: c.key == category.key,
                selected: c.key == category.key,
                onTap: () => setState(() {
                  _category = c.key;
                  _openSlot = null;
                }),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      WholeWordText(
        // P44d: jede Abteilung wirkt sichtbar, also steht überall die
        // Erklärung der PWA (J60 erledigt).
        strings.text(category.subKey),
        key: KioskPage.categorySubKey,
        style: FactTypography.bodyText.copyWith(
          fontSize: 14,
          height: 1.45,
          color: colors.ink3Text,
        ),
      ),
      const SizedBox(height: 10),
      if (category.showsFigure) ...<Widget>[
        _FigureStage(
          figure: widget.figure,
          figure3d: widget.figureBuilder?.call(equipment.itemsBySlot),
          colors: colors,
          worn: <Color>[
            for (final String slot in category.slots)
              if (kioskLookOf(equipment.itemsBySlot[slot] ?? '')?.color
                  case final Color c)
                c,
          ],
        ),
        const SizedBox(height: 12),
      ],
      for (final String slot in slots)
        _slotSection(
          context,
          strings,
          colors,
          slot: slot,
          items: catalog.inSlot(slot),
          collapsible: slots.length > 1,
          equipment: equipment,
          level: level,
          catalog: catalog,
          account: account,
        ),
    ];
  }

  Widget _slotSection(
    BuildContext context,
    AppStrings strings,
    FactColors colors, {
    required String slot,
    required List<KioskItem> items,
    required bool collapsible,
    required KioskEquipment equipment,
    required int level,
    required KioskCatalog catalog,
    required String? account,
  }) {
    final bool open = !collapsible || _openSlot == slot;
    final String? wornKey = equipment.itemsBySlot[slot];
    final bool hasStandard = !kioskSlotsWithoutStandard.contains(slot);
    final List<Widget> rows = <Widget>[
      if (hasStandard)
        _ItemRow(
          strings: strings,
          colors: colors,
          slot: slot,
          item: null,
          worn: wornKey == null,
          lockLevel: null,
          cityNames: widget.cityNames,
          onAction: account == null || wornKey == null
              ? null
              : () => unawaited(_equip(account, slot, null)),
        ),
      for (final KioskItem item in items)
        _ItemRow(
          key: KioskPage.rowKey(item.key),
          strings: strings,
          colors: colors,
          slot: slot,
          item: item,
          worn: wornKey == item.key,
          lockLevel: kioskLevelLockOf(item, level: level),
          cityNames: widget.cityNames,
          onAction: item.owned && account != null
              ? (wornKey == item.key
                    ? null
                    : () => unawaited(_equip(account, slot, item)))
              : () => unawaited(_openSheet(context, item, catalog, account)),
        ),
    ];
    final String wornName = wornKey == null
        ? strings.text('kiosk.standard')
        : _nameOf(strings, wornKey, '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(color: colors.border),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (collapsible)
                Semantics(
                  container: true,
                  button: true,
                  expanded: open,
                  child: InkWell(
                    onTap: () => setState(() => _openSlot = open ? null : slot),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          spacing: 10,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  WholeWordText(
                                    strings.text('kiosk.slot.$slot'),
                                    style: FactTypography.emphasis.copyWith(
                                      fontSize: 16,
                                      color: colors.ink,
                                    ),
                                  ),
                                  Text(
                                    hasStandard
                                        ? strings.text(
                                            'kiosk.slotWearing',
                                            params: <String, String>{
                                              'name': wornName,
                                            },
                                          )
                                        : strings.plural(
                                            'kiosk.slotItems',
                                            items.length,
                                          ),
                                    // Bei großer Schrift ganz, mit Umbruch.
                                    maxLines: _isLarge(context) ? null : 1,
                                    overflow: _isLarge(context)
                                        ? null
                                        : TextOverflow.ellipsis,
                                    style: FactTypography.bodyText.copyWith(
                                      fontSize: 13,
                                      color: colors.ink3Text,
                                    ),
                                  ),
                                  if (hasStandard && _isLarge(context))
                                    Text(
                                      strings.plural(
                                        'kiosk.slotItems',
                                        items.length,
                                      ),
                                      style: FactTypography.mono.copyWith(
                                        fontSize: 12,
                                        color: colors.ink3Text,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (hasStandard && !_isLarge(context))
                              Text(
                                strings.plural('kiosk.slotItems', items.length),
                                style: FactTypography.mono.copyWith(
                                  fontSize: 12,
                                  color: colors.ink3Text,
                                ),
                              ),
                            ExcludeSemantics(
                              child: Icon(
                                open
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (open)
                for (int i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0 || collapsible)
                    Divider(height: 1, color: colors.border),
                  rows[i],
                ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _equip(String account, String slot, KioskItem? item) async {
    ref.read(kioskPurchaseProvider(account).notifier).dismiss();
    final KioskFailure? failure = await ref
        .read(kioskEquipmentProvider(account).notifier)
        .equip(slot, item);
    if (mounted) {
      setState(() => _equipFailed = failure != null);
    }
  }

  Future<void> _openSheet(
    BuildContext context,
    KioskItem item,
    KioskCatalog catalog,
    String? account,
  ) {
    if (account != null) {
      ref.read(kioskPurchaseProvider(account).notifier).dismiss();
    }
    setState(() => _equipFailed = false);
    return showModalBottomSheet<void>(
      context: context,
      // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.factColors.surface2,
      barrierColor: const Color(0x8C000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => _BuySheet(
        itemKey: item.key,
        fallback: item,
        account: account,
        figure: widget.figure,
        figureBuilder: widget.figureBuilder,
        coinsPerStory: widget.coinsPerStory,
        cityNames: widget.cityNames,
        onSignIn: widget.onSignIn,
      ),
    );
  }
}

/// Baut die 3D-Figur mit den Teilen je Platz (Schlüssel des Teils), P44c.
///
/// Die Figur gehört dem Karten-Host, und `progression` darf ihn nicht sehen
/// (Regel 18); `KioskRoute` reicht sie deshalb herein.
typedef KioskFigureBuilder = Widget Function(Map<String, String> itemsBySlot);

/// Die 3D-Anprobe: was das Konto trägt, und [item] auf seinem Platz. Nur für
/// Teile an der Figur und nur, wenn eine Figur hereingereicht ist.
Widget? _tryOnFigure(WidgetRef ref, KioskItem item, KioskFigureBuilder? build) {
  if (build == null || !kioskFigureSlots.contains(item.slot)) {
    return null;
  }
  final Map<String, String> worn = ref.watch(equippedItemKeysProvider);
  return build(<String, String>{...worn, item.slot: item.key});
}

/// Name eines Teils in der Sprache des Nutzers.
String _nameOf(AppStrings strings, String key, String label) =>
    kioskItemName(strings, key, label: label);

/// Ob nebeneinander nicht mehr genug Platz ist.
bool _isLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;

String _levelName(AppStrings strings, int level) {
  final LevelTier tier = levelTierFor(level.clamp(1, levelTiers.length));
  return strings.language == AppLanguage.de ? tier.nameDe : tier.nameEn;
}

/// Kopfzeile mit Zurück, Titel und Kontostand, `screen-profil.jsx:1585-1600`.
///
/// Bei großer Schrift bricht sie um, statt den Titel zu zerlegen.
class _Header extends StatelessWidget {
  const _Header({
    required this.strings,
    required this.colors,
    required this.coins,
    required this.onClose,
  });

  final AppStrings strings;
  final FactColors colors;
  final int? coins;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Widget back = _PillButton(
      // „Zurück“ und nicht „Profil“ (P121, E-563): in den Kiosk führen auch
      // die Coin-Blase der Karte, „Dein Weg“ und das Reisebuch.
      label: '‹ ${strings.text('common.back')}',
      onTap: onClose,
    );
    final Widget title = Semantics(
      container: true,
      header: true,
      child: WholeWordText(
        strings.text('kiosk.title'),
        style: FactTypography.emphasis.copyWith(
          fontSize: 20,
          color: colors.ink,
        ),
      ),
    );
    final Widget? balance = switch (coins) {
      null => null,
      final int n => Semantics(
        container: true,
        label: strings.plural('kiosk.coinAria', n),
        excludeSemantics: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.coinSoft,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            border: Border.all(color: colors.coin),
          ),
          child: Text(
            '🪙 ${strings.number(n)}',
            style: FactTypography.emphasis.copyWith(
              fontSize: 14,
              color: colors.goldText,
            ),
          ),
        ),
      ),
    };
    if (_isLarge(context)) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[back, title, ?balance],
        ),
      );
    }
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
            back,
            Expanded(child: title),
            ?balance,
          ],
        ),
      ),
    );
  }
}

/// Ein Hinweis in einem Kasten, wahlweise mit Knopf.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.colors, this.action});

  final String text;
  final FactColors colors;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.border2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: <Widget>[
            WholeWordText(
              text,
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                height: 1.45,
                color: colors.ink2,
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Eine Statuszeile, die Bildschirmleser vorlesen.
class _Status extends StatelessWidget {
  const _Status({required this.text, required this.colors});

  final String text;
  final FactColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: WholeWordText(
          text,
          style: FactTypography.heading.copyWith(
            fontSize: 15,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}

/// Knopf in Pillenform: rot gefüllt oder mit Rand.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.selected,
    this.semanticLabel,
    super.key,
  });

  final String label;

  /// Was ein Vorleser sagt, wenn [label] allein nicht reicht.
  final String? semanticLabel;
  final VoidCallback? onTap;
  final bool filled;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: selected,
      enabled: onTap != null,
      excludeSemantics: true,
      label: semanticLabel ?? label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: filled ? colors.redFill : null,
                borderRadius: const BorderRadius.all(Radius.circular(999)),
                border: filled ? null : Border.all(color: colors.border2),
              ),
              child: WholeWordText(
                label,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 13,
                  color: filled ? const Color(0xFFFFFFFF) : colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Zeile mit Vorschau, Name, Unterzeile und Knopf,
/// `screen-profil.jsx:614-716`. [item] ist `null` für „Standard“.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.strings,
    required this.colors,
    required this.slot,
    required this.item,
    required this.worn,
    required this.lockLevel,
    required this.cityNames,
    required this.onAction,
    super.key,
  });

  final AppStrings strings;
  final FactColors colors;
  final String slot;
  final KioskItem? item;
  final bool worn;
  final int? lockLevel;
  final Map<String, String> cityNames;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final KioskItem? item = this.item;
    final KioskLook? look = item == null ? null : kioskLookOf(item.key);
    final bool owned = item == null || item.owned;
    final String name = item == null
        ? strings.text('kiosk.standard')
        : _nameOf(strings, item.key, item.label);
    final String price = strings.text(
      'kiosk.price',
      params: <String, String>{'n': strings.number(item?.price ?? 0)},
    );
    // Ein Sticker gehört auf den Band seiner Stadt (`:653-658`).
    final String? stickerCity = slot == 'sticker' ? look?.city : null;
    final Map<String, String> onVolume = <String, String>{
      'city': cityNames[stickerCity] ?? stickerCity ?? '',
    };
    final String sub;
    if (item == null) {
      sub = strings.text('kiosk.standardSub');
    } else if (lockLevel case final int n) {
      sub =
          '🔒 ${strings.text('kiosk.levelLock', params: <String, String>{'n': '$n', 'name': _levelName(strings, n)})} · 🪙 ${strings.number(item.price)}';
    } else if (owned) {
      sub = stickerCity == null
          ? strings.text('kiosk.owned')
          : strings.text('kiosk.stickerOn', params: onVolume);
    } else if (item.requiredCity case final String city) {
      sub =
          '🪙 $price · ${strings.text('kiosk.cityFrom', params: <String, String>{'n': '${item.requiredStories ?? 0}', 'city': cityNames[city] ?? city})}';
    } else if (stickerCity != null) {
      sub =
          '🪙 $price · ${strings.text('kiosk.stickerCity', params: onVolume)}';
    } else {
      sub = '🪙 $price';
    }
    final String buttonLabel;
    final bool filled;
    if (lockLevel != null) {
      buttonLabel = strings.text('kiosk.look');
      filled = false;
    } else if (worn) {
      buttonLabel = '✓ ${strings.text('kiosk.equipped')}';
      filled = false;
    } else if (owned) {
      buttonLabel = strings.text('kiosk.equip');
      filled = false;
    } else {
      buttonLabel = strings.text('kiosk.buy');
      filled = true;
    }
    final bool goal = look?.tier == KioskTier.goal;
    final bool isLarge = _isLarge(context);
    final Widget swatch = Opacity(
      opacity: lockLevel != null ? 0.55 : 1,
      child: _Swatch(slot: slot, look: look, colors: colors),
    );
    // Als ein Halt, getrennt vom Knopf und von den anderen Zeilen.
    final Widget texts = Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KeepWordsWhole(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  if (goal)
                    TextSpan(
                      text: '★ ',
                      style: TextStyle(color: colors.goldText),
                    ),
                  TextSpan(
                    text: slot == 'title' && item != null ? '„$name“' : name,
                  ),
                  if (look != null)
                    TextSpan(
                      text: '  ${strings.text('kiosk.tier.${look.tier.name}')}',
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 11,
                        color: goal ? colors.goldText : colors.ink3Text,
                      ),
                    ),
                ],
              ),
              style: FactTypography.emphasis.copyWith(
                fontSize: 15,
                height: 1.3,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          WholeWordText(
            sub,
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              height: 1.4,
              color: colors.ink3Text,
            ),
          ),
        ],
      ),
    );
    final Widget button = worn
        ? Semantics(
            key: KioskPage.rowButtonKey(slot, item?.key),
            container: true,
            label: '$buttonLabel, $name',
            selected: true,
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: const BorderRadius.all(Radius.circular(10)),
              ),
              child: WholeWordText(
                buttonLabel,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 13,
                  color: colors.bg,
                ),
              ),
            ),
          )
        : _PillButton(
            key: KioskPage.rowButtonKey(slot, item?.key),
            label: buttonLabel,
            // „Kaufen“ allein sagt nicht, was.
            semanticLabel: '$buttonLabel, $name',
            filled: filled,
            onTap: onAction,
          );
    // Ein großes Ziel trägt einen goldenen Rand links, `inset 0 0 0 2px`
    // in der Quelle (`:702`). Deren Goldverlauf als Grund ließe die leise
    // Schrift unter 4,5 : 1 fallen, gemessen im hellen und dunklen Theme.
    return Container(
      decoration: goal
          ? BoxDecoration(
              border: Border(left: BorderSide(color: colors.gold, width: 4)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: isLarge
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: <Widget>[swatch, texts, button],
            )
          : Row(
              spacing: 12,
              children: <Widget>[
                swatch,
                Expanded(child: texts),
                button,
              ],
            ),
    );
  }
}

/// Die kleine Vorschau einer Zeile, `screen-profil.jsx:550-594`.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.slot, required this.look, required this.colors});

  final String slot;
  final KioskLook? look;
  final FactColors colors;

  @override
  Widget build(BuildContext context) {
    final KioskLook? look = this.look;
    final Color? from = look?.from;
    final Color? to = look?.to;
    final bool gradient = from != null && to != null;
    final String? glyph = look == null
        ? kioskSlotGlyph(slot)
        : look.glyph ??
              (look.color == null && !gradient ? kioskSlotGlyph(slot) : null);
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: slot == 'cover' ? 42 : 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: slot == 'cover' || slot == 'title'
              ? BoxShape.rectangle
              : BoxShape.circle,
          borderRadius: slot == 'cover' || slot == 'title'
              ? const BorderRadius.all(Radius.circular(6))
              : null,
          color: glyph != null ? colors.surface3 : look?.color,
          gradient: gradient && glyph == null
              ? LinearGradient(colors: <Color>[from, to])
              : null,
          border: Border.all(
            color: look == null ? colors.border2 : const Color(0x33000000),
            width: look == null ? 2 : 1,
          ),
        ),
        child: glyph == null
            ? null
            : Text(
                glyph,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 18),
              ),
      ),
    );
  }
}

/// Die Figur mit den Farben dessen, was sie trägt.
///
/// Die Quelle zeigt hier die 3D-Figur mit `setOutfit` (`:267-384`). Seit
/// P44c auch hier, wenn `figureBuilder` gesetzt ist ([figure3d]); ohne ihn
/// (Tests) Symbol und Farben.
class _FigureStage extends StatelessWidget {
  const _FigureStage({
    required this.figure,
    required this.colors,
    required this.worn,
    this.figure3d,
  });

  final String figure;
  final Widget? figure3d;
  final FactColors colors;
  final List<Color> worn;

  @override
  Widget build(BuildContext context) {
    final Widget? figure3d = this.figure3d;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: _Stage(
          key: KioskPage.figureStageKey,
          height: 290,
          colors: colors,
          // P44c: die 3D-Figur im Seitenverhältnis des Kartenmarkers (72 zu
          // 100), sonst steht sie gestaucht.
          child: figure3d != null
              ? SizedBox(width: 197, height: 274, child: figure3d)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: <Widget>[
                    Text(
                      figure,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 64),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 6,
                      children: <Widget>[
                        for (final Color c in worn)
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Die Bühne der Figur, `screen-profil.jsx:357-370`: ein warmer Schein und ein
/// roter Schatten unter den Füßen, damit sie nicht im Leeren steht. Im Kiosk
/// 290 Pixel hoch, im Kaufblatt 220 (P123, vorher 150).
class _Stage extends StatelessWidget {
  const _Stage({
    required this.height,
    required this.colors,
    required this.child,
    super.key,
  });

  final double height;
  final FactColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final bool isSmall = height < 290;
        // `radial-gradient(ellipse 70% 60% at 50% 38%, …)`. Flutter misst den
        // Radius an der kürzeren Seite und kennt nur Kreise.
        final double rx = 0.7 * width;
        final double ry = 0.6 * height;
        const Alignment light = Alignment(0, -0.24);
        final Size shadow = Size(width * 0.58, isSmall ? 26 : 38);
        const Alignment shadowLight = Alignment(0, -0.2);
        final ({double x, double y}) shadowRadii =
            cssFarthestCornerEllipseRadii(center: shadowLight, box: shadow);
        return Container(
          height: height,
          width: width,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(22)),
            border: Border.all(color: colors.border2),
            gradient: RadialGradient(
              center: light,
              radius: rx / math.min(width, height),
              colors: const <Color>[
                Color(0xF2FFECBE),
                Color(0x2EF5C518),
                Color(0x14E8380D),
              ],
              stops: const <double>[0, 0.6, 1],
              transform: EllipticalGradientScale(
                center: light,
                scaleY: ry / rx,
              ),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned(
                bottom: isSmall ? 10 : 18,
                width: shadow.width,
                height: shadow.height,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const OvalBorder(),
                    gradient: RadialGradient(
                      center: shadowLight,
                      radius: shadowRadii.x / shadow.shortestSide,
                      transform: EllipticalGradientScale(
                        center: shadowLight,
                        scaleY: shadowRadii.y / shadowRadii.x,
                      ),
                      colors: const <Color>[
                        Color(0x4DE8380D),
                        Color(0x1AE8380D),
                        Color(0x00E8380D),
                      ],
                      stops: const <double>[0, 0.6, 0.72],
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        );
      },
    ),
  );
}

/// Das Kaufblatt mit Anprobe, `screen-profil.jsx:791-841` und
/// `ProfKioskTryOn` `:386-469`.
///
/// Es liest das Teil über [itemKey] aus dem aktuellen Katalog: nach 40001
/// liest der Katalog neu, und das Blatt zeigt den neuen Preis, ohne dass
/// jemand es schließen muss.
class _BuySheet extends ConsumerWidget {
  const _BuySheet({
    required this.itemKey,
    required this.fallback,
    required this.account,
    required this.figure,
    required this.figureBuilder,
    required this.coinsPerStory,
    required this.cityNames,
    required this.onSignIn,
  });

  final String itemKey;
  final KioskItem fallback;
  final String? account;
  final String figure;
  final KioskFigureBuilder? figureBuilder;
  final int coinsPerStory;
  final Map<String, String> cityNames;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? account = this.account;
    final KioskCatalog? catalog = ref
        .watch(kioskCatalogProvider(account))
        .value;
    final KioskItem item =
        catalog?.items.where((KioskItem i) => i.key == itemKey).firstOrNull ??
        fallback;
    final KioskPurchaseState purchase = account == null
        ? KioskPurchaseState.idle
        : ref.watch(kioskPurchaseProvider(account));
    if (account != null) {
      ref.listen<KioskPurchaseState>(kioskPurchaseProvider(account), (
        KioskPurchaseState? before,
        KioskPurchaseState after,
      ) {
        if (after.done?.itemKey == itemKey && before?.done == null) {
          context.pop();
        }
      });
    }
    final KioskLook? look = kioskLookOf(item.key);
    final String name = _nameOf(strings, item.key, item.label);
    final int level = catalog?.level ?? 1;
    final int? lock = kioskLevelLockOf(item, level: level);
    // Ist der Münzstand unbekannt, fehlt auch nichts Bestimmtes: der Knopf
    // bleibt, und der Server entscheidet (P117, E-330).
    final int? coins = ref.watch(knownProgressProvider)?.coinBalance;
    final int missing = account == null || item.owned || coins == null
        ? 0
        : (item.price - coins).clamp(0, item.price);
    final KioskFailure? failure = purchase.failure;

    final String status;
    if (lock != null) {
      status =
          '🔒 ${strings.text('kiosk.levelLockLong', params: <String, String>{'n': '$lock', 'name': _levelName(strings, lock)})}';
    } else if (account == null || failure is KioskNeedsAccount) {
      status = strings.text('kiosk.guestHint');
    } else if (failure != null) {
      status = _failureText(strings, failure, item);
    } else if (missing > 0) {
      status = _missingText(strings, missing);
    } else if (coins == null) {
      status = strings.text('kiosk.balanceUnknown');
    } else {
      status = strings.plural('kiosk.coinLine', coins);
    }

    final String? action;
    VoidCallback? onAction;
    if (lock != null || item.owned) {
      action = null;
    } else if (account == null || failure is KioskNeedsAccount) {
      action = strings.text('auth.signIn');
      onAction = () {
        context.pop();
        onSignIn();
      };
    } else if (missing > 0 && failure == null) {
      action = null;
    } else {
      action = failure is KioskUnreachable
          ? strings.text('kiosk.retry')
          : strings.text('kiosk.buy');
      onAction = purchase.busy
          ? null
          : () => unawaited(
              ref.read(kioskPurchaseProvider(account).notifier).buy(item),
            );
    }
    final bool closeOnly = action == null;
    final Widget close = OutlinedButton(
      onPressed: () => context.pop(),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: colors.ink,
        backgroundColor: colors.surface3,
        side: BorderSide(color: colors.border2),
        textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
      ),
      child: Text(strings.text(closeOnly ? 'common.close' : 'common.cancel')),
    );
    final Widget? go = switch (action) {
      null => null,
      final String label => FilledButton(
        key: KioskPage.sheetActionKey,
        onPressed: onAction,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: colors.redFill,
          foregroundColor: const Color(0xFFFFFFFF),
          textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
        ),
        child: purchase.busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFFFFFFF),
                ),
              )
            : Text(label),
      ),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            strings.text('kiosk.tryOn').toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              letterSpacing: 1,
              color: colors.ink3Text,
            ),
          ),
          const SizedBox(height: 8),
          _TryOn(
            item: item,
            look: look,
            figure: figure,
            name: name,
            figure3d: _tryOnFigure(ref, item, figureBuilder),
            effect: ref.watch(kioskEffectPreviewProvider)(item.key),
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 14,
            children: <Widget>[
              _Swatch(slot: item.slot, look: look, colors: colors),
              Expanded(
                child: Text(
                  lock != null || closeOnly
                      ? '$name · 🪙 ${strings.number(item.price)}'
                      : strings.text(
                          'kiosk.confirm',
                          params: <String, String>{
                            'name': name,
                            'price': strings.number(item.price),
                          },
                        ),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 19,
                    height: 1.3,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Text(
              status,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.5,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_isLarge(context))
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: <Widget>[?go, close],
            )
          else
            Row(
              spacing: 10,
              children: <Widget>[
                Expanded(child: close),
                if (go != null) Expanded(child: go),
              ],
            ),
        ],
      ),
    );
  }

  /// Was fehlt, und wie viele Geschichten das sind. Genau ein Coin steht in
  /// der Einzahl (E-350); dann fehlt auch genau eine Geschichte.
  String _missingText(AppStrings strings, int missing) => missing == 1
      ? strings.text('kiosk.missingOne')
      : strings.plural(
          'kiosk.missing',
          (missing / coinsPerStory).ceil(),
          params: <String, String>{'coins': strings.number(missing)},
        );

  String _failureText(
    AppStrings strings,
    KioskFailure failure,
    KioskItem item,
  ) => switch (failure) {
    KioskPriceChanged(:final int? price) => strings.text(
      'kiosk.priceChanged',
      params: <String, String>{'n': '${price ?? item.price}'},
    ),
    KioskNotEnoughCoins(:final int? balance) => _missingText(
      strings,
      (item.price - (balance ?? 0)).clamp(1, item.price),
    ),
    KioskLevelRequired(:final int? level) => strings.text(
      'kiosk.levelLockLong',
      params: <String, String>{
        'n': '${level ?? item.minLevel ?? 1}',
        'name': _levelName(strings, level ?? item.minLevel ?? 1),
      },
    ),
    KioskCityStoriesRequired(:final int? missing) => strings.plural(
      'kiosk.cityLock',
      missing ?? item.requiredStories ?? 1,
      params: <String, String>{
        'city': cityNames[item.requiredCity] ?? item.requiredCity ?? '',
      },
    ),
    KioskUnreachable() => strings.text('kiosk.buyUnreachable'),
    KioskNeedsAccount() => strings.text('kiosk.guestHint'),
    KioskEquipConflict() ||
    KioskRejected() ||
    KioskAccountChanged() => strings.text('kiosk.buyRejected'),
  };
}

/// Die Anprobe: das Teil an der Figur, so weit die Darstellung reicht.
class _TryOn extends StatelessWidget {
  const _TryOn({
    required this.item,
    required this.look,
    required this.figure,
    required this.name,
    this.figure3d,
    this.effect,
  });

  final Widget? figure3d;

  /// Spur oder Funkeln, wie die Karte sie zeichnet (E-639).
  final Widget? effect;

  final KioskItem item;
  final KioskLook? look;
  final String figure;
  final String name;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget? figure3d = this.figure3d;
    // P44c: die 3D-Figur mit dem Teil, wenn eine da ist, auf derselben Bühne
    // wie im Kiosk, nur kleiner (`size={[180, 220]}`, P123).
    if (figure3d != null && kioskFigureSlots.contains(item.slot)) {
      return Center(
        child: SizedBox(
          width: 180,
          child: _Stage(
            height: 220,
            colors: colors,
            child: SizedBox(width: 151, height: 210, child: figure3d),
          ),
        ),
      );
    }
    final KioskLook? look = this.look;
    final Color? from = look?.from;
    final Color? to = look?.to;
    final Widget inner = switch (item.slot) {
      'cover' when from != null && to != null => Container(
        width: 96,
        height: 132,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(4),
            right: Radius.circular(10),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[from, to],
          ),
        ),
      ),
      'frame' when from != null && to != null => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          gradient: LinearGradient(colors: <Color>[from, to]),
        ),
        child: Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFF1B2230),
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
          child: Text(
            figure,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 32),
          ),
        ),
      ),
      'title' => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: <Widget>[
          Text(
            figure,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 48),
          ),
          Flexible(
            child: Text(
              name,
              style: FactTypography.emphasis.copyWith(
                fontSize: 16,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
      'trail' || 'sparkle' =>
        effect ??
            Text(
              look?.glyph ?? kioskSlotGlyph(item.slot),
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: 56, color: look?.color),
            ),
      _ => Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Text(
            figure,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 88),
          ),
          Positioned(
            right: -10,
            bottom: 0,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: look?.color ?? colors.surface3,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFFFFF), width: 3),
              ),
              child: Text(
                kioskSlotGlyph(item.slot),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
        ],
      ),
    };
    return ExcludeSemantics(
      excluding: item.slot != 'title',
      child: Container(
        height: 170,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface3,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(color: colors.border2),
        ),
        child: inner,
      ),
    );
  }
}
