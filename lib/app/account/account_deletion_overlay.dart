import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Zeigt über der ganzen App, wo das Löschen des Kontos steht, P14.
///
/// Keine Route: nach dem Löschen führt die Weiche auf den Startbildschirm und
/// nähme einen Dialog des Profils mit. Solange es läuft, ist die App gesperrt,
/// damit niemand in ein Konto hineinsammelt, das gerade verschwindet.
class AccountDeletionOverlay extends ConsumerWidget {
  /// Erzeugt die Ebene über [child].
  const AccountDeletionOverlay({required this.child, super.key});

  /// Die App.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AccountDeletionStatus status = ref.watch(accountDeletionProvider);
    final bool open = status != AccountDeletionStatus.idle;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        // Immer an erster Stelle, damit die App ihren Zustand behält.
        ExcludeFocus(excluding: open, child: child),
        if (open) ...<Widget>[
          const Positioned.fill(
            child: ModalBarrier(dismissible: false, color: Colors.black54),
          ),
          Positioned.fill(
            child: SafeArea(
              child: _Card(
                status: status,
                strings: ref.watch(appStringsProvider),
                onClose: ref.read(accountDeletionProvider.notifier).acknowledge,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.status,
    required this.strings,
    required this.onClose,
  });

  final AccountDeletionStatus status;
  final AppStrings strings;
  final VoidCallback onClose;

  /// Überschrift und Text. Ohne Text heißt: es läuft noch.
  (String, String?) get _keys => switch (status) {
    AccountDeletionStatus.idle ||
    AccountDeletionStatus.running => ('profil.deleteRunning', null),
    AccountDeletionStatus.deleted => (
      'profil.deleteDoneTitle',
      'profil.deleteDoneBody',
    ),
    AccountDeletionStatus.closed => (
      'profil.deleteClosedTitle',
      'profil.deleteClosedBody',
    ),
    AccountDeletionStatus.leftoversOnDevice => (
      'profil.deleteClosedTitle',
      'profil.deleteLeftoversBody',
    ),
    AccountDeletionStatus.notDeleted => (
      'profil.deleteStillThereTitle',
      'profil.deleteFailed',
    ),
    AccountDeletionStatus.offline => (
      'profil.deleteStillThereTitle',
      'profil.deleteOffline',
    ),
    AccountDeletionStatus.hasRole => (
      'profil.deleteStillThereTitle',
      'profil.deleteHasRole',
    ),
    AccountDeletionStatus.unknown => (
      'profil.deleteUnknownTitle',
      'profil.deleteUnknownBody',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final (String title, String? body) = _keys;
    return Dialog(
      backgroundColor: colors.surface2,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: colors.border2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                liveRegion: true,
                header: true,
                child: Text(
                  strings.text(title),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 20,
                    color: colors.ink,
                  ),
                ),
              ),
              if (body == null) ...<Widget>[
                const SizedBox(height: 18),
                LinearProgressIndicator(
                  color: colors.red,
                  backgroundColor: colors.border,
                ),
              ] else ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  strings.text(body),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 15,
                    height: 1.5,
                    color: colors.ink2,
                  ),
                ),
                const SizedBox(height: 22),
                PrimaryButton(
                  label: strings.text('common.close'),
                  onPressed: onClose,
                  padding: const EdgeInsets.all(12),
                  fontSize: 15,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
