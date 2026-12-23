import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_audio_settings.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/data/key_value_audio_mode_store.dart';
import 'package:fact_app/features/settings/data/key_value_audio_settings_store.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../identity/fake_auth_repository.dart';
import '../../../progression/fake_leaderboard_repository.dart';
import '../../../progression/fake_medal_repository.dart';

/// Der Audio-Guide im Profil (P61, E-71), durch die ganze App: Weiche,
/// Routen und Ablage am Gerät sind echt, die Sprachausgabe ist eine Attrappe,
/// die mitschreibt.
void main() {
  setUpAll(loadAppFonts);

  late InMemoryKeyValueStore device;
  late _RecordingSpeech speech;

  const SpeechVoice anna = SpeechVoice(
    name: 'Anna',
    locale: 'de-DE',
    identifier: 'com.apple.voice.de-DE.Anna',
  );
  const SpeechVoice helena = SpeechVoice(
    name: 'Helena',
    locale: 'de-DE',
    identifier: 'com.apple.voice.de-DE.Helena',
  );
  const SpeechVoice daniel = SpeechVoice(
    name: 'Daniel',
    locale: 'en-GB',
    identifier: 'com.apple.voice.en-GB.Daniel',
  );

  setUp(() {
    device = InMemoryKeyValueStore();
    speech = _RecordingSpeech();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    List<SpeechVoice> voices = const <SpeechVoice>[],
    AppLanguage language = AppLanguage.de,
    Size screen = const Size(390, 2400),
  }) async {
    speech.deviceVoices = voices;
    final FakeAuthRepository auth = FakeAuthRepository();
    addTearDown(auth.close);
    tester.view
      ..physicalSize = screen * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          mapSettledProvider.overrideWith(_Settled.new),
          authRepositoryProvider.overrideWithValue(auth),
          leaderboardRepositoryProvider.overrideWithValue(
            FakeLeaderboardRepository(),
          ),
          medalRepositoryProvider.overrideWithValue(FakeMedalRepository()),
          themeChoiceStoreProvider.overrideWithValue(
            KeyValueThemeChoiceStore(device),
          ),
          audioModeStoreProvider.overrideWithValue(
            KeyValueAudioModeStore(device),
          ),
          audioSettingsStoreProvider.overrideWithValue(
            KeyValueAudioSettingsStore(device),
          ),
          speechServiceProvider.overrideWithValue(speech),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    const ProfileRoute().go(tester.element(find.byType(FloatingTabBar)));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
  }

  Future<void> openAudio(WidgetTester tester) async {
    final Finder header = find.text('Audio-Guide');
    await tester.ensureVisible(header);
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileAudioSettings), findsOneWidget);
  }

  Finder switchFor(String label) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
    matching: find.byType(Switch),
  );

  Future<void> tapVisible(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  group('Audio-Modus', () {
    testWidgets('der Schalter zeigt den Stand und schaltet aus', (
      tester,
    ) async {
      device = InMemoryKeyValueStore(<String, Object>{
        KeyValueAudioModeStore.storageKey: true,
        KeyValueAudioSettingsStore.helpKey: true,
      });
      await pumpApp(tester);
      await openAudio(tester);

      final Finder modeSwitch = switchFor('Audio-Modus');
      expect(tester.widget<Switch>(modeSwitch).value, isTrue);

      await tapVisible(tester, modeSwitch);

      expect(tester.widget<Switch>(modeSwitch).value, isFalse);
      expect(device.readBool(KeyValueAudioModeStore.storageKey), isFalse);
      expect(speech.spoken, isEmpty);
    });

    testWidgets('beim ersten Einschalten liest die App die Hilfe vor, '
        'beim zweiten nicht', (tester) async {
      await pumpApp(tester);
      await openAudio(tester);
      final Finder modeSwitch = switchFor('Audio-Modus');

      await tapVisible(tester, modeSwitch);

      expect(device.readBool(KeyValueAudioModeStore.storageKey), isTrue);
      expect(speech.spoken, hasLength(1));
      expect(speech.spoken.single.text, startsWith('Audio-Guide aktiviert.'));
      expect(speech.spoken.single.languageTag, 'de-DE');
      expect(device.readBool(KeyValueAudioSettingsStore.helpKey), isTrue);

      await tapVisible(tester, modeSwitch);
      await tapVisible(tester, modeSwitch);

      expect(speech.spoken, hasLength(1));
    });
  });

  group('Vorlese-Tempo', () {
    testWidgets('Normal ist gewählt, ohne dass je etwas gespeichert wurde', (
      tester,
    ) async {
      // Die Quelle zeigt hier „Langsam“: `<select value={1}>` findet unter
      // „0.85“, „1.0“ und „1.25“ keine Option „1“ (E-161).
      await pumpApp(tester);
      await openAudio(tester);

      expect(_selected(tester, 'Normal'), isTrue);
      expect(_selected(tester, 'Langsam'), isFalse);
    });

    testWidgets('Schnell wird gemerkt und wirkt in der Hilfe', (tester) async {
      await pumpApp(tester);
      await openAudio(tester);

      await tapVisible(tester, find.text('Schnell'));

      expect(_selected(tester, 'Schnell'), isTrue);
      expect(device.readString(KeyValueAudioSettingsStore.tempoKey), '1.25');

      await tapVisible(tester, find.text('Audio-Hilfe anhören'));

      // In der Einheit des Vertrags; halbiert wird erst im Adapter.
      expect(speech.spoken.single.rate, 1.25);
    });

    testWidgets('ein gespeicherter Wert der PWA wird die nächste Stufe', (
      tester,
    ) async {
      device = InMemoryKeyValueStore(<String, Object>{
        KeyValueAudioSettingsStore.tempoKey: '0.85',
      });
      await pumpApp(tester);
      await openAudio(tester);

      expect(_selected(tester, 'Langsam'), isTrue);
    });
  });

  group('Stimme', () {
    testWidgets('ohne Stimmen des Geräts gibt es keine Zeile', (tester) async {
      await pumpApp(tester);
      await openAudio(tester);

      expect(find.text('Stimme'), findsNothing);
      expect(find.byType(DropdownButton<String>), findsNothing);
    });

    testWidgets('mit nur einer Stimme der Sprache auch nicht', (tester) async {
      await pumpApp(tester, voices: const <SpeechVoice>[anna, daniel]);
      await openAudio(tester);

      expect(find.text('Stimme'), findsNothing);
    });

    testWidgets('die Kennungen von Android werden lesbar (P121, E-558)', (
      tester,
    ) async {
      await pumpApp(
        tester,
        voices: const <SpeechVoice>[
          SpeechVoice(name: 'de-de-x-nfh-local', locale: 'de-DE'),
          SpeechVoice(
            name: 'de-de-x-nfh-network',
            locale: 'de-DE',
            requiresNetwork: true,
          ),
          SpeechVoice(name: 'de-at-x-abc-local', locale: 'de-AT'),
        ],
      );
      await openAudio(tester);
      await tapVisible(tester, find.byType(DropdownButton<String>));

      expect(find.textContaining('-x-'), findsNothing);
      expect(find.text('Stimme 1 · österreichisch'), findsWidgets);
      expect(find.text('Stimme 2'), findsWidgets);
      expect(find.text('Stimme 2 · nur online'), findsWidgets);
    });

    testWidgets('ab zwei Stimmen: Standard und die Stimmen der Sprache', (
      tester,
    ) async {
      await pumpApp(tester, voices: const <SpeechVoice>[anna, daniel, helena]);
      await openAudio(tester);

      expect(find.text('Stimme'), findsOneWidget);
      final Finder dropdown = find.byType(DropdownButton<String>);
      await tapVisible(tester, dropdown);

      expect(find.text('Anna'), findsWidgets);
      expect(find.text('Helena'), findsWidgets);
      expect(find.text('Daniel'), findsNothing);

      await tester.tap(find.text('Helena').last);
      await tester.pumpAndSettle();

      expect(device.readString(KeyValueAudioSettingsStore.voiceKey), helena.id);

      await tapVisible(tester, find.text('Audio-Hilfe anhören'));

      expect(speech.spoken.single.voiceId, helena.id);
    });

    testWidgets('eine Stimme, die es nicht mehr gibt, zeigt Standard', (
      tester,
    ) async {
      device = InMemoryKeyValueStore(<String, Object>{
        KeyValueAudioSettingsStore.voiceKey: 'com.apple.voice.de-DE.Weg',
      });
      await pumpApp(tester, voices: const <SpeechVoice>[anna, helena]);
      await openAudio(tester);

      expect(
        tester
            .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
            .value,
        ProfileAudioSettings.standardVoice,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('auf Englisch die englischen Stimmen', (tester) async {
      const SpeechVoice kate = SpeechVoice(name: 'Kate', locale: 'en-GB');
      await pumpApp(
        tester,
        voices: const <SpeechVoice>[anna, daniel, kate],
        language: AppLanguage.en,
      );
      final Finder header = find.text('Audio Guide');
      await tester.ensureVisible(header);
      await tester.tap(header);
      await tester.pumpAndSettle();

      expect(find.text('Voice'), findsOneWidget);
    });
  });

  group('Kopfhörer und Hilfe', () {
    testWidgets('der Kopfhörer-Modus wird gemerkt', (tester) async {
      await pumpApp(tester);
      await openAudio(tester);

      await tapVisible(tester, switchFor('Kopfhörer-Modus (Stereo)'));

      expect(device.readBool(KeyValueAudioSettingsStore.headphonesKey), isTrue);
    });

    testWidgets('der Knopf liest die Hilfe auch bei ausgeschaltetem Modus', (
      tester,
    ) async {
      await pumpApp(tester, language: AppLanguage.en);
      final Finder header = find.text('Audio Guide');
      await tester.ensureVisible(header);
      await tester.tap(header);
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('Replay audio help'));

      expect(speech.spoken.single.text, startsWith('The audio guide is off'));
      expect(speech.spoken.single.languageTag, 'en-GB');
      expect(device.readBool(KeyValueAudioModeStore.storageKey), isNull);
    });
  });

  group('Barrierefreiheit', () {
    for (final ThemeChoice theme in ThemeChoice.values) {
      testWidgets('offen, mit Stimmen, ${theme.name}', (tester) async {
        holdPlatformViews(tester);
        device = InMemoryKeyValueStore(<String, Object>{
          KeyValueThemeChoiceStore.storageKey: theme.storageValue,
        });
        await pumpApp(tester, voices: const <SpeechVoice>[anna, helena]);
        await openAudio(tester);

        await expectMeetsGuidelines(tester);
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('nichts läuft über bei 320 px und doppelter Schrift '
          '(${language.code})', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          voices: const <SpeechVoice>[
            SpeechVoice(name: 'de-de-x-deb-network-sehr-lang', locale: 'de-DE'),
            SpeechVoice(name: 'en-gb-x-gba-network-sehr-lang', locale: 'en-GB'),
            anna,
            daniel,
          ],
          language: language,
          screen: const Size(320, 2400),
        );
        final Finder header = find.text(
          language == AppLanguage.en ? 'Audio Guide' : 'Audio-Guide',
        );
        await tester.ensureVisible(header);
        await tester.tap(header);
        await tester.pumpAndSettle();

        expect(find.byType(DropdownButton<String>), findsOneWidget);
        expect(find.byType(PrimaryButton), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

/// Ob der Wahlchip mit [label] im Audio-Bereich als gewählt angesagt wird.
/// Nur dort: „Normal“ heißt auch eine Stufe der Schriftgröße.
bool _selected(WidgetTester tester, String label) {
  final SemanticsNode node = tester.getSemantics(
    find.descendant(
      of: find.byType(ProfileAudioSettings),
      matching: find.text(label),
    ),
  );
  return isSemantics(isSelected: true).matches(node, <dynamic, dynamic>{});
}

/// Die Karte steht schon, damit das Tutorial ohne Kameraflug beginnen darf.
class _Settled extends MapSettledNotifier {
  @override
  bool build() => true;
}

/// Ein Vortrag, wie er beim Dienst ankam.
typedef _Spoken = ({
  String text,
  String languageTag,
  double rate,
  String? voiceId,
});

/// Eine Sprachausgabe, die mitschreibt und Stimmen meldet.
final class _RecordingSpeech implements SpeechService {
  final List<_Spoken> spoken = <_Spoken>[];
  List<SpeechVoice> deviceVoices = const <SpeechVoice>[];

  @override
  Stream<SpeechState> stateUpdates() => const Stream<SpeechState>.empty();

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) async => spoken.add((
    text: text,
    languageTag: languageTag,
    rate: rate,
    voiceId: voiceId,
  ));

  @override
  Future<List<SpeechVoice>> voices() async => deviceVoices;

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}
