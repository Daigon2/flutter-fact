/// Der Bereich Audio-Guide im Profil, `screen-profil.jsx:2047-2153`, P61
/// (E-71).
///
/// Die Werte gehören `settings`; diese Seite liest und schaltet sie über deren
/// `application/` (Regel 10), wie Design und Figur in P60.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_setting_row.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Modus, Tempo, Stimme, Kopfhörer und Hilfe.
class ProfileAudioSettings extends ConsumerWidget {
  /// Erzeugt den Bereich.
  const ProfileAudioSettings({super.key});

  /// Der Wert der Auswahlliste für „Standard“. Eine leere Kennung kann keine
  /// Gerätestimme haben, `SpeechVoice.fromPlatform` verwirft leere Namen.
  static const String standardVoice = '';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Widget divider = Divider(height: 1, color: colors.border);
    final List<SpeechVoice> voices =
        ref.watch(speechVoiceOptionsProvider).value ?? const <SpeechVoice>[];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        border: Border.fromBorderSide(BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ProfileSettingRow(
            icon: BookSymbols.speaker,
            label: strings.text('audio.settings.mode'),
            trailing: _switch(
              context,
              label: strings.text('audio.settings.mode'),
              value: ref.watch(audioModeProvider),
              onChanged: (bool on) => reportDetached(
                ref.read(audioModeProvider.notifier).set(on: on),
                origin: 'profile.audio.mode',
              ),
            ),
          ),
          divider,
          ProfileSettingRow(
            icon: BookSymbols.speedometer,
            label: strings.text('audio.settings.rate'),
            trailing: ProfileChoice<SpeechTempo>(
              options: <SpeechTempo, String>{
                SpeechTempo.slow: strings.text('audio.settings.rate.slow'),
                SpeechTempo.normal: strings.text('audio.settings.rate.normal'),
                SpeechTempo.fast: strings.text('audio.settings.rate.fast'),
              },
              selected: ref.watch(speechTempoProvider),
              onSelected: (SpeechTempo tempo) => reportDetached(
                ref.read(speechTempoProvider.notifier).select(tempo),
                origin: 'profile.audio.rate',
              ),
            ),
          ),
          // Erst ab zwei Stimmen, wie die Quelle (`voices.length > 1`): ohne
          // Stimme gibt es nichts zu zeigen, mit einer nichts zu wählen.
          if (voices.length > 1) ...<Widget>[
            divider,
            ProfileSettingRow(
              icon: BookSymbols.microphone,
              label: strings.text('audio.settings.voice'),
              trailing: _voiceChoice(context, ref, strings, voices),
            ),
          ],
          divider,
          ProfileSettingRow(
            icon: AppSymbols.headphones,
            label: strings.text('audio.settings.headphones'),
            trailing: _switch(
              context,
              label: strings.text('audio.settings.headphones'),
              value: ref.watch(headphoneModeProvider),
              onChanged: (bool on) => reportDetached(
                ref.read(headphoneModeProvider.notifier).set(on: on),
                origin: 'profile.audio.headphones',
              ),
            ),
          ),
          divider,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: PrimaryButton(
              label: strings.text('audio.settings.help'),
              onPressed: () => reportDetached(
                ref.read(audioModeProvider.notifier).announceHelp(),
                origin: 'profile.audio.help',
              ),
              padding: const EdgeInsets.all(14),
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  /// Ein Schalter mit Namen für den Screenreader, wie `DailyMapSwitch`.
  Widget _switch(
    BuildContext context, {
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => MergeSemantics(
    child: Semantics(
      label: label,
      child: Switch(
        value: value,
        activeTrackColor: context.factColors.red,
        onChanged: onChanged,
      ),
    ),
  );

  /// „Stimme 2 · britisch · nur online“, wo das Gerät keinen Namen nennt.
  static String _voiceName(AppStrings strings, NamedSpeechVoice voice) {
    final String accent = 'audio.voice.accent.${voice.region}';
    return <String>[
      voice.name ??
          strings.text(
            'audio.voice.numbered',
            params: <String, String>{'n': '${voice.number}'},
          ),
      if (voice.name == null && strings.hasText(accent)) strings.text(accent),
      if (voice.voice.requiresNetwork) strings.text('audio.voice.online'),
    ].join(' · ');
  }

  /// Die Stimmen der Sprache, `screen-profil.jsx:2096-2115`.
  ///
  /// **Eine gespeicherte Stimme, die es nicht mehr gibt, zeigt „Standard“.**
  /// So liest die App dann auch vor (`chosenSpeechVoice` fällt zurück), und
  /// eine Auswahlliste mit einem Wert ohne Eintrag wäre in Flutter ein
  /// Absturz und in der Quelle eine falsche Anzeige.
  Widget _voiceChoice(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    List<SpeechVoice> voices,
  ) {
    final FactColors colors = context.factColors;
    final String? chosen = ref.watch(speechVoiceChoiceProvider);
    final String value =
        voices.any((SpeechVoice voice) => voice.id == chosen) && chosen != null
        ? chosen
        : standardVoice;
    final TextStyle style = FactTypography.emphasis.copyWith(
      fontSize: 14,
      color: colors.ink,
    );
    DropdownMenuItem<String> item(String id, String label) =>
        DropdownMenuItem<String>(
          value: id,
          child: ClampedText(label, style: style),
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Semantics(
        label: strings.text('audio.settings.voice'),
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          // Bei großer Schrift bricht ein langer Name um (P121, E-620).
          itemHeight: MediaQuery.textScalerOf(context).scale(10) > 14
              ? null
              : kMinInteractiveDimension,
          style: style,
          dropdownColor: colors.surface2,
          iconEnabledColor: colors.ink2,
          underline: const SizedBox.shrink(),
          items: <DropdownMenuItem<String>>[
            item(standardVoice, strings.text('kiosk.standard')),
            for (final NamedSpeechVoice voice in namedSpeechVoices(voices))
              item(voice.voice.id, _voiceName(strings, voice)),
          ],
          onChanged: (String? id) => reportDetached(
            ref
                .read(speechVoiceChoiceProvider.notifier)
                .select(id == null || id == standardVoice ? null : id),
            origin: 'profile.audio.voice',
          ),
        ),
      ),
    );
  }
}
