/// Das Blatt für „Frage für Frage“ (P133).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So weit wächst die Frage höchstens mit. Sie ist schon groß, und bei
/// Schrift 3,0 bliebe auf einem kleinen Handy sonst keine Antwort zu sehen.
const double _titleMaxScale = 1.4;

/// Ein Blatt am unteren Rand, das eine Frage nach der anderen zeigt.
///
/// Es kennt keine Frage und kein Feature. Wer es benutzt, sagt mit [page],
/// welches Blatt gerade dran ist, und tauscht Titel und Inhalt aus. Das Blatt
/// selbst bleibt dabei stehen, nur seine Höhe wandert mit.
///
/// Es füllt den Platz seines Elternteils und legt sich unten an. Der Rest lässt
/// Finger durch, darunter liegt meist eine Karte.
///
/// Die Zurück-Geste gehört ihm: Es führt sie auf [onBack], ohne das auf
/// [onClose]. Ein zweiter `PopScope` in derselben Route liefe zusätzlich.
class StepSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const StepSheet({
    required this.page,
    required this.step,
    required this.stepCount,
    required this.title,
    required this.children,
    required this.onClose,
    this.onBack,
    this.action,
    this.kind = StepSheetKind.question,
    this.mapTop = 0,
    this.above,
    this.onHeight,
    super.key,
  });

  /// Welches Blatt des Ablaufs zu sehen ist. Eine größere Zahl liegt weiter
  /// vorn: Davon hängt ab, von welcher Seite der Inhalt kommt.
  final int page;

  /// Die wievielte Frage das ist, ab 1. `null` heißt: alle sind beantwortet,
  /// etwa in der Übersicht.
  final int? step;

  /// Wie viele Fragen es gibt.
  final int stepCount;

  /// Die Überschrift.
  final String title;

  /// Der Inhalt darunter. Er rollt, wenn er nicht passt.
  final List<Widget> children;

  /// Kreuz, Ziehen nach unten und die Zurück-Geste ohne [onBack].
  final VoidCallback onClose;

  /// Eine Frage zurück. `null` nimmt den Knopf weg.
  final VoidCallback? onBack;

  /// Bleibt unten stehen, meist der rote Knopf. Listenfragen haben keinen.
  final Widget? action;

  /// Wie hoch das Blatt werden darf.
  final StepSheetKind kind;

  /// Bis wohin oben etwas über der Karte liegt, ab der Statusleiste gezählt.
  final double mapTop;

  /// Sitzt auf der Oberkante und fährt mit ihr mit, etwa der Kartennachweis.
  final Widget? above;

  /// Meldet nach jedem Wechsel von [page], wie hoch das Blatt samt Rand unten
  /// wird, und noch einmal, wenn sich das ändert. Es ist die Höhe am Ende der
  /// Fahrt, damit eine Karte dahinter zugleich losfahren kann.
  final ValueChanged<double>? onHeight;

  /// So lange dauern Höhe und Wechsel des Inhalts.
  static const Duration duration = Duration(milliseconds: 300);

  /// Die Fläche des Blatts, für Messungen.
  static const Key surfaceKey = Key('step-sheet-surface');

  /// Wie weit der neue Inhalt nachrückt.
  static const double _slide = 44;

  /// Weiter nach unten gezogen, schließt das Blatt.
  static const double _dragToClose = 90;

  static const double _side = 18;

  /// Kopfzeile samt Rand darüber.
  static const double _headerHeight = 54;

  /// Platz und Maße für den Inhalt des Blatts, in dem [context] steckt.
  static StepSheetRoom roomOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_StepSheetScope>()!.room;

  @override
  ConsumerState<StepSheet> createState() => _StepSheetState();
}

class _StepSheetState extends ConsumerState<StepSheet>
    with SingleTickerProviderStateMixin {
  /// Wie weit das Blatt nach unten gezogen ist.
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  final GlobalKey _page = GlobalKey();
  final GlobalKey _foot = GlobalKey();

  /// Was [StepSheet.onHeight] zuletzt gehört hat.
  ({int page, double height})? _reported;
  bool _isMeasuring = false;

  /// 1 vorwärts, -1 zurück, 0 beim ersten Blatt.
  int _direction = 0;

  /// Läuft, solange ein zweiter schneller Tipp nichts auslösen soll. Er träfe
  /// sonst die nächste Frage, denn die liegt an derselben Stelle.
  Timer? _pause;

  @override
  void didUpdateWidget(StepSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _direction = widget.page > oldWidget.page ? 1 : -1;
      _startPause();
    }
  }

  @override
  void dispose() {
    _pause?.cancel();
    _drag.dispose();
    super.dispose();
  }

  void _startPause() {
    _pause?.cancel();
    _pause = Timer(StepSheet.duration, () => setState(() => _pause = null));
  }

  /// Für Zeilen, die beim Antippen weiterführen. Zwei Tipps können ankommen,
  /// bevor das nächste Bild gezeichnet ist.
  void _once(VoidCallback answer) {
    if (_pause != null) {
      return;
    }
    setState(_startPause);
    answer();
  }

  /// Misst nach dem Bild. [under] ist der Rand unter dem Inhalt.
  void _measureSoon(double under) {
    if (widget.onHeight == null || _isMeasuring) {
      return;
    }
    _isMeasuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isMeasuring = false;
      if (!mounted) {
        return;
      }
      double heightOf(GlobalKey key) =>
          (key.currentContext?.findRenderObject() as RenderBox?)?.size.height ??
          0;
      final double height =
          StepSheet._headerHeight + heightOf(_page) + heightOf(_foot) + under;
      final ({int page, double height})? before = _reported;
      if (before == null ||
          before.page != widget.page ||
          (before.height - height).abs() > 0.5) {
        _reported = (page: widget.page, height: height);
        widget.onHeight?.call(height);
      }
    });
  }

  void _endDrag() {
    if (_drag.value > StepSheet._dragToClose) {
      widget.onClose();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _drag.value = 0;
    } else {
      unawaited(
        _drag
            .animateTo(
              0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            )
            .orCancel
            .onError<TickerCanceled>((_, _) {}),
      );
    }
  }

  /// Die Maße hier. [area] ist die Höhe, die das Blatt samt Karte füllt.
  StepSheetRoom _roomIn(BuildContext context, double area, double under) {
    final MediaQueryData media = MediaQuery.of(context);
    final double visible = area - media.padding.top - under;
    // Ein `Scaffold` kürzt seinen Rumpf um die Tastatur und verschweigt sie
    // danach, deshalb zählt auch, was der Bildschirm selbst sagt.
    final bool isTyping =
        media.viewInsets.bottom > 0 || View.of(context).viewInsets.bottom > 0;
    return StepSheetRoom(
      height: isTyping
          ? math.max(visible, media.size.height - media.viewPadding.vertical)
          : visible,
      mapTop: widget.mapTop,
      textScale: media.textScaler.scale(10) / 10,
      aboveKeyboard: isTyping ? visible : null,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (bool didPop, _) {
      if (!didPop) {
        (widget.onBack ?? widget.onClose)();
      }
    },
    child: LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final MediaQueryData media = MediaQuery.of(context);
        final double under = math.max(
          media.padding.bottom,
          media.viewInsets.bottom,
        );
        final StepSheetRoom room = _roomIn(
          context,
          constraints.maxHeight,
          under,
        );
        _measureSoon(under);
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            // P143: wie jedes Blatt von Material auf einem Tablet.
            constraints: const BoxConstraints(maxWidth: PageColumn.reading),
            child: AnimatedBuilder(
              animation: _drag,
              builder: (BuildContext context, Widget? child) =>
                  Transform.translate(
                    offset: Offset(0, _drag.value),
                    child: child,
                  ),
              child: _StepSheetScope(
                room: room,
                once: _once,
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    _measureSoon(under);
                    return true;
                  },
                  child: widget.above == null
                      ? _surface(context, room, under)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            widget.above!,
                            Flexible(child: _surface(context, room, under)),
                          ],
                        ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _surface(BuildContext context, StepSheetRoom room, double under) {
    final FactColors colors = context.factColors;
    final double maxHeight = room.maxHeight(widget.kind);
    final bool isPaused = _pause != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Der ganze Weg des Fingers zählt, auch der, bis er als Ziehen gilt.
      dragStartBehavior: DragStartBehavior.down,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (DragUpdateDetails details) =>
          _drag.value = math.max(0, _drag.value + details.delta.dy),
      onVerticalDragEnd: (_) => _endDrag(),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight + under),
        child: DecoratedBox(
          key: StepSheet.surfaceKey,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: colors.border),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x33000000),
                offset: Offset(0, -6),
                blurRadius: 26,
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Header(sheet: widget),
                Flexible(
                  child: IgnorePointer(
                    ignoring: isPaused,
                    child: _content(context, room),
                  ),
                ),
                if (widget.action case final Widget action)
                  IgnorePointer(
                    key: _foot,
                    ignoring: isPaused,
                    child: ConstrainedBox(
                      // Bei sehr großer Schrift und wenig Höhe rollt auch der
                      // Fuß, statt überzulaufen.
                      constraints: BoxConstraints(
                        maxHeight: math.max(
                          0,
                          maxHeight - StepSheet._headerHeight - 48,
                        ),
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          StepSheet._side,
                          8,
                          StepSheet._side,
                          // Der rote Knopf hat unten noch seine Kante.
                          18,
                        ),
                        child: SizeChangedLayoutNotifier(child: action),
                      ),
                    ),
                  ),
                SizedBox(height: under),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, StepSheetRoom room) {
    final bool isStill = MediaQuery.disableAnimationsOf(context);
    final Widget page = SingleChildScrollView(
      // Neu je Blatt: jede Frage beginnt oben.
      key: ValueKey<int>(widget.page),
      padding: EdgeInsets.fromLTRB(
        StepSheet._side,
        6,
        StepSheet._side,
        widget.action == null ? 18 : 8,
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: isStill ? 0 : _direction.toDouble(),
          end: 0,
        ),
        duration: StepSheet.duration,
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double away, Widget? child) => Opacity(
          opacity: 1 - away.abs(),
          child: Transform.translate(
            offset: Offset(away * StepSheet._slide, 0),
            child: child,
          ),
        ),
        // Eigene Fläche: Zeilen malten sonst auf die des Blatts und schienen
        // beim Rollen unter dem Knopf durch.
        child: Material(
          type: MaterialType.transparency,
          child: SizeChangedLayoutNotifier(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Semantics(
                  container: true,
                  header: true,
                  liveRegion: true,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: _titleMaxScale,
                    child: WholeWordText(
                      widget.title,
                      style: FactTypography.emphasis.copyWith(
                        fontSize: room.titleSize,
                        height: 1.15,
                        color: context.factColors.ink,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: room.isDense ? 10 : 14),
                ...widget.children,
              ],
            ),
          ),
        ),
      ),
    );
    final Widget measured = KeyedSubtree(key: _page, child: page);
    return isStill
        ? measured
        : AnimatedSize(
            duration: StepSheet.duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: measured,
          );
  }
}

/// Zurück, ein Balken je Frage, Schließen.
class _Header extends ConsumerWidget {
  const _Header({required this.sheet});

  final StepSheet sheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final int? step = sheet.step;
    return SizedBox(
      height: StepSheet._headerHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
        child: Row(
          children: <Widget>[
            if (sheet.onBack case final VoidCallback onBack)
              _HeaderButton(
                icon: Icons.arrow_back,
                label: strings.text('common.back'),
                onTap: onBack,
              )
            else
              // Der Platz bleibt, sonst sprängen die Balken.
              const SizedBox(width: _HeaderButton.size),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                label: step == null || sheet.stepCount == 1
                    ? null
                    : strings.text(
                        'steps.progress',
                        params: <String, String>{
                          'n': '$step',
                          'total': '${sheet.stepCount}',
                        },
                      ),
                child: Row(
                  spacing: 6,
                  children: <Widget>[
                    for (int i = 1; i <= sheet.stepCount; i++)
                      Expanded(
                        child: SizedBox(
                          height: 5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: step == null || i <= step
                                  ? colors.red
                                  : colors.surfaceEdge,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            _HeaderButton(
              icon: Icons.close,
              label: strings.text('common.close'),
              onTap: sheet.onClose,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  /// So viel Platz hat ein Finger, sichtbar sind 40.
  static const double size = 48;

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surface2,
                border: Border.all(color: colors.border),
              ),
              child: Icon(icon, size: 20, color: colors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Zeile in einem [StepSheet], deren Antippen weiterführt.
///
/// Zweimal schnell getippt zählt einmal, auch über den Wechsel hinweg.
class StepChoice extends StatelessWidget {
  /// Erzeugt die Zeile.
  const StepChoice({
    required this.title,
    required this.onTap,
    this.detail,
    this.leading,
    this.isChosen = false,
    super.key,
  });

  /// Worum es geht.
  final String title;

  /// Ein Satz darunter.
  final String? detail;

  /// Ein Sinnbild davor. Es bekommt Farbe und Größe von hier.
  final Widget? leading;

  /// Ob das die bisherige Antwort ist.
  final bool isChosen;

  /// Antwortet und führt weiter. `null` sperrt die Zeile.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final _StepSheetScope scope = context
        .dependOnInheritedWidgetOfExactType<_StepSheetScope>()!;
    final VoidCallback? answer = onTap;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        button: true,
        enabled: answer != null,
        selected: isChosen ? true : null,
        child: Material(
          color: answer == null ? colors.surface : colors.surface2,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            side: BorderSide(
              color: isChosen ? colors.red : colors.border2,
              width: isChosen ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: answer == null ? null : () => scope.once(answer),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: scope.room.rowHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Row(
                  spacing: 12,
                  children: <Widget>[
                    if (leading case final Widget leading)
                      IconTheme.merge(
                        data: IconThemeData(size: 22, color: colors.ink2),
                        child: leading,
                      ),
                    Expanded(child: _texts(colors, answer != null)),
                    if (isChosen)
                      Icon(Icons.check, size: 22, color: colors.redText),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(FactColors colors, bool isOpen) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      WholeWordText(
        title,
        style: FactTypography.heading.copyWith(
          fontSize: 16,
          height: 1.25,
          color: isOpen ? colors.ink : colors.ink3Text,
        ),
      ),
      if (detail case final String detail)
        WholeWordText(
          detail,
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            height: 1.3,
            color: isOpen ? colors.ink2 : colors.ink3Text,
          ),
        ),
    ],
  );
}

/// Was der Inhalt eines [StepSheet] von ihm braucht.
class _StepSheetScope extends InheritedWidget {
  const _StepSheetScope({
    required this.room,
    required this.once,
    required super.child,
  });

  final StepSheetRoom room;

  /// Führt eine Antwort aus und überhört dann kurz alle weiteren.
  final ValueChanged<VoidCallback> once;

  @override
  bool updateShouldNotify(_StepSheetScope old) =>
      old.room.isDense != room.isDense ||
      old.room.isLargeText != room.isLargeText;
}
