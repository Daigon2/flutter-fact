import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';

/// Die Glas-Leiste für sich, ohne Router (P32, `docs/rebuild/p32-tabs.md`).
///
/// Die Leiste bekommt den aktiven Tab von außen. Ein kleiner Halter spielt
/// hier die Rolle von `AppShell`: er setzt den angetippten Tab als aktiv und
/// zählt mit, was angetippt wurde, damit auch ein erneuter Tipp sichtbar ist.
void main() {
  setUpAll(loadAppFonts);

  late List<ShellTab> taps;

  Future<void> pumpBar(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    double width = 390,
    double textScale = 1,
    bool reducedMotion = false,
    Brightness brightness = Brightness.light,
    Set<ShellTab> marked = const <ShellTab>{},
  }) async {
    taps = <ShellTab>[];
    tester.view
      ..physicalSize = Size(width, 844) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (reducedMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.dark
              ? FactTheme.dark()
              : FactTheme.light(),
          home: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: _Holder(
              onTap: (tab) => taps.add(tab),
              marked: marked,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ein Punkt am Reiter mit Neuem, auch für den Screenreader, und '
      'nichts verrutscht (P129d)', (tester) async {
    await pumpBar(tester);
    expect(find.byKey(FloatingTabBar.dotKey), findsNothing);
    final Rect before = tester.getRect(find.byType(FloatingTabBar));
    await pumpBar(tester, marked: <ShellTab>{ShellTab.collection});
    expect(find.byKey(FloatingTabBar.dotKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w is AnchorTarget && w.anchorId == ShellTab.collection.anchorId,
        ),
        matching: find.byKey(FloatingTabBar.dotKey),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Reisebuch, neue Kommentare'), findsOneWidget);
    expect(tester.getRect(find.byType(FloatingTabBar)), before);
  });

  Finder lens() => find.byKey(FloatingTabBar.lensKey);

  Rect tabRect(WidgetTester tester, ShellTab tab) => tester.getRect(
    find.byWidgetPredicate(
      (w) => w is AnchorTarget && w.anchorId == tab.anchorId,
    ),
  );

  Finder label(String text) => find.descendant(
    of: find.byType(FloatingTabBar),
    matching: find.text(text),
  );

  group('Linse', () {
    testWidgets('liegt beim Start genau unter dem aktiven Tab', (tester) async {
      await pumpBar(tester);

      expect(lens(), findsOneWidget);
      expect(
        tester.getRect(lens()).center.dx,
        moreOrLessEquals(tabRect(tester, ShellTab.map).center.dx, epsilon: 0.5),
      );
      // Eine Spalte breit, `(100% - 12px) / 4` (chrome.jsx:126).
      expect(
        tester.getSize(lens()).width,
        moreOrLessEquals(tabRect(tester, ShellTab.map).width, epsilon: 0.5),
      );
    });

    testWidgets('gleitet zum gewählten Tab und steht danach unter ihm', (
      tester,
    ) async {
      await pumpBar(tester);
      final start = tester.getRect(lens()).center.dx;
      final target = tabRect(tester, ShellTab.challenges).center.dx;

      await tester.tap(label('Spielen'));
      await tester.pump();
      await tester.pump(FloatingTabBar.lensDuration ~/ 4);

      // Unterwegs: weder am Start noch am Ziel.
      final midway = tester.getRect(lens()).center.dx;
      expect(midway, greaterThan(start + 1));
      expect(midway, lessThan(target + 30));
      expect((midway - target).abs(), greaterThan(1));

      await tester.pumpAndSettle();
      expect(
        tester.getRect(lens()).center.dx,
        moreOrLessEquals(target, epsilon: 0.5),
      );
    });

    testWidgets('folgt jedem der vier Tabs', (tester) async {
      await pumpBar(tester);

      for (final tab in FloatingTabBar.defaultTabs.reversed) {
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is AnchorTarget && w.anchorId == tab.anchorId,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getRect(lens()).center.dx,
          moreOrLessEquals(tabRect(tester, tab).center.dx, epsilon: 0.5),
          reason: tab.name,
        );
      }
    });

    testWidgets('springt bei reduzierter Bewegung ohne Gleiten', (
      tester,
    ) async {
      await pumpBar(tester, reducedMotion: true);

      await tester.tap(label('Profil'));
      // Ein einziges Bild: die Linse steht schon am Ziel (chrome.jsx:90).
      await tester.pump();

      expect(
        tester.getRect(lens()).center.dx,
        moreOrLessEquals(
          tabRect(tester, ShellTab.profile).center.dx,
          epsilon: 0.5,
        ),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Beschriftung', () {
    testWidgets('Deutsch: Karte, Reisebuch, Spielen, Profil', (tester) async {
      await pumpBar(tester);
      for (final text in <String>['Karte', 'Reisebuch', 'Spielen', 'Profil']) {
        expect(label(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('Englisch: Map, Travel Book, Play, Profile', (tester) async {
      await pumpBar(tester, language: AppLanguage.en);
      for (final text in <String>['Map', 'Travel book', 'Play', 'Profile']) {
        expect(label(text), findsOneWidget, reason: text);
      }
      expect(label('Reisebuch'), findsNothing);
    });

    testWidgets('aktiv Nunito 900 in Stempelrot, inaktiv 700 mit 70 Prozent', (
      tester,
    ) async {
      await pumpBar(tester);

      TextStyle styleOf(String text) => tester.widget<Text>(label(text)).style!;

      expect(styleOf('Karte').fontWeight, FontWeight.w900);
      expect(styleOf('Karte').fontSize, 11);
      expect(styleOf('Karte').fontFamily, 'Nunito');
      // P57 (J45): Rot als Schrift ist `redText`, `red` misst 3,8 : 1.
      expect(styleOf('Karte').color, FactColors.light.redText);
      for (final text in <String>['Reisebuch', 'Spielen', 'Profil']) {
        expect(styleOf(text).fontWeight, FontWeight.w700, reason: text);
        // `rgba(0,0,0,0.70)`, chrome.jsx:78.
        expect(styleOf(text).color, const Color(0xB3000000), reason: text);
      }
    });

    testWidgets('die Leiste trägt den Namen der Hauptnavigation', (
      tester,
    ) async {
      await pumpBar(tester);
      expect(find.bySemanticsLabel('Hauptnavigation'), findsOneWidget);
    });

    testWidgets('bei Schrift 2.0 auf 320 Pixeln bricht nichts über', (
      tester,
    ) async {
      await pumpBar(tester, language: AppLanguage.en, width: 320, textScale: 2);

      expect(tester.takeException(), isNull);
      // Nicht abgeschnitten (G4, chrome.jsx:169-171): jede Beschriftung
      // steht vollständig da und darf umbrechen.
      for (final text in <String>['Map', 'Travel book', 'Play', 'Profile']) {
        final Text widget = tester.widget<Text>(label(text));
        expect(widget.overflow, isNot(TextOverflow.ellipsis), reason: text);
        expect(widget.softWrap, isNot(false), reason: text);
        final Rect r = tester.getRect(label(text));
        final Rect bar = tester.getRect(find.byType(FloatingTabBar));
        expect(
          bar.contains(r.topLeft) && bar.contains(r.bottomRight),
          isTrue,
          reason: text,
        );
      }
      // Die Linse wächst mit der höheren Leiste mit.
      final Rect tab = tabRect(tester, ShellTab.map);
      expect(
        tester.getRect(lens()).height,
        moreOrLessEquals(tab.height, epsilon: 0.5),
      );
    });

    for (final AppLanguage language in AppLanguage.values) {
      for (final double width in <double>[320, 360, 390]) {
        for (final double scale in <double>[1.3, 2, 2.3]) {
          testWidgets('E-341: kein Wort bricht in der Mitte, ${language.code}, '
              '$width breit, Schrift $scale', (tester) async {
            await pumpBar(
              tester,
              language: language,
              width: width,
              textScale: scale,
            );
            // Der aktive Tab ist fetter und damit breiter, also jeder einmal.
            for (final ShellTab active in FloatingTabBar.defaultTabs) {
              await tester.tap(
                find.byWidgetPredicate(
                  (w) => w is AnchorTarget && w.anchorId == active.anchorId,
                ),
              );
              await tester.pumpAndSettle();
              final List<double> sizes = <double>[];
              for (final Element e
                  in find
                      .descendant(
                        of: find.byType(FloatingTabBar),
                        matching: find.byType(RichText),
                      )
                      .evaluate()) {
                final RenderParagraph text = e.renderObject! as RenderParagraph;
                expect(
                  text.getMinIntrinsicWidth(double.infinity),
                  lessThanOrEqualTo(text.size.width),
                  reason: '${text.text.toPlainText()}, aktiv ${active.name}',
                );
                sizes.add(text.textScaler.scale(11));
              }
              expect(sizes, hasLength(4));
              // Alle vier gleich groß, und größer als ohne Vergrößerung.
              expect(sizes.toSet(), hasLength(1));
              expect(sizes.first, greaterThan(11 * 1.2));
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('wo alles passt, gilt die Schriftgröße des Geräts', (
      tester,
    ) async {
      for (final double scale in <double>[1, 1.3]) {
        await pumpBar(tester, textScale: scale);
        final RenderParagraph text = tester.renderObject(label('Reisebuch'));
        expect(text.textScaler.scale(11), moreOrLessEquals(11 * scale));
      }
    });

    testWidgets('auch dunkel lesbar: inaktiv 78 Prozent Weiß', (tester) async {
      await pumpBar(tester, brightness: Brightness.dark);
      expect(
        tester.widget<Text>(label('Profil')).style!.color,
        const Color(0xC7FFFFFF),
      );
    });
  });

  group('Tipp', () {
    testWidgets('meldet auch den schon aktiven Tab', (tester) async {
      await pumpBar(tester);

      await tester.tap(label('Karte'));
      await tester.tap(label('Reisebuch'));
      await tester.pumpAndSettle();
      await tester.tap(label('Reisebuch'));

      expect(taps, <ShellTab>[
        ShellTab.map,
        ShellTab.collection,
        ShellTab.collection,
      ]);
    });

    testWidgets('jeder Tab ist mindestens 48 Pixel hoch', (tester) async {
      await pumpBar(tester);
      for (final tab in FloatingTabBar.defaultTabs) {
        expect(
          tabRect(tester, tab).height,
          greaterThanOrEqualTo(48),
          reason: tab.name,
        );
      }
    });
  });
}

class _Holder extends StatefulWidget {
  const _Holder({required this.onTap, this.marked = const <ShellTab>{}});

  final Set<ShellTab> marked;

  final ValueChanged<ShellTab> onTap;

  @override
  State<_Holder> createState() => _HolderState();
}

class _HolderState extends State<_Holder> {
  ShellTab _current = ShellTab.map;

  @override
  Widget build(BuildContext context) => FloatingTabBar(
    current: _current,
    marked: widget.marked,
    onSelected: (tab) {
      widget.onTap(tab);
      setState(() => _current = tab);
    },
  );
}
