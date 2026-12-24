import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_field.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sagt unter dem Passwortfeld, dass das Passwort zu lang ist, noch vor dem
/// Senden (P121, E-691). Sieht aus wie der Hinweis unter dem Benutzernamen.
class PasswordTooLongNote extends ConsumerWidget {
  /// Erzeugt den Hinweis.
  const PasswordTooLongNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        ref.watch(appStringsProvider).text(passwordTooLongKey),
        style: FactTypography.bodyText.copyWith(
          fontSize: UsernameField.hintFontSize,
          height: UsernameField.hintLineHeight,
          color: context.factColors.redText,
        ),
      ),
    ),
  );
}
