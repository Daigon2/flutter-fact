/// Der Streifen „Probebetrieb“ unter jeder Seite der Rallye.
library;

import 'dart:math' as math;

import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/rally/rally_trial_plan.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die eigenen Texte des Beispielplans.
TrialWords trialWordsIn(AppStrings strings) => (
  title: strings.text('rally.meet.trial.plan'),
  estimate: strings.text('rally.trial.estimate'),
  question: strings.text('rally.trial.question'),
  words: strings.text('rally.trial.words'),
  note: strings.text('rally.trial.note'),
);

/// [child], im Probebetrieb mit einem Streifen darunter. In der echten App ist
/// er nicht da.
class RallyTrialStrip extends ConsumerStatefulWidget {
  /// Erzeugt den Streifen.
  const RallyTrialStrip({required this.child, this.code, super.key});

  /// Auf- und zuklappen.
  static const Key toggleKey = Key('rally-trial-toggle');

  /// Noch jemanden mitspielen lassen.
  static const Key addKey = Key('rally-trial-add');

  /// Eine Einladung bekommen.
  static const Key inviteKey = Key('rally-trial-invite');

  /// Eine Einladung zu einer Verabredung bekommen.
  static const Key meetingKey = Key('rally-trial-meeting');

  /// Zeit vergehen lassen.
  static const Key laterKey = Key('rally-trial-later');

  /// Einem Team das Netz nehmen und zurückgeben.
  static const Key quietKey = Key('rally-trial-quiet');

  /// Die Seite.
  final Widget child;

  /// Der Code der Runde auf dieser Seite. Ohne Angabe der eigenen.
  final RoundCode? code;

  @override
  ConsumerState<RallyTrialStrip> createState() => _RallyTrialStripState();
}

class _RallyTrialStripState extends ConsumerState<RallyTrialStrip> {
  bool _isOpen = false;
  String? _said;

  Future<void> _add(RallyTrial trial, RoundCode code) async {
    final bool came = await trial.addMate(code);
    _say(came ? null : 'round.trial.nobody');
  }

  Future<void> _beInvited(RallyTrial trial) async {
    final RoundPosition here = ref.read(roundPositionProvider);
    final center = ref.read(creatorMapStartProvider).center;
    final RoundRoute? route = ref
        .read(roundRoutePlannerProvider)
        .value
        ?.call(
          RouteWish(
            start: here is PositionKnown
                ? here.point
                : RoundPoint(center.latitude, center.longitude),
            duration: RoundDuration.sixty,
            teamCount: 1,
          ),
        );
    final RoundCode? code = route == null ? null : await trial.beInvited(route);
    _say(code == null ? 'round.trial.noRoute' : 'round.trial.invited', code);
  }

  Future<void> _beInvitedToMeeting(RallyTrial trial) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final RoundCode? code = await trial.beInvitedToMeeting(
      languageCode: strings.language.code,
      words: trialWordsIn(strings),
    );
    _say(code == null ? 'round.trial.nobody' : 'round.trial.invited', code);
  }

  /// Die Uhr am Handy merkt den Sprung nicht, darum wird neu gelesen.
  Future<void> _skipAhead(RallyTrial trial) async {
    trial.skipAhead();
    await ref.read(currentRoundProvider.notifier).refresh();
  }

  void _say(String? key, [RoundCode? code]) {
    if (mounted) {
      setState(
        () => _said = key == null
            ? null
            : ref
                  .read(appStringsProvider)
                  .text(
                    key,
                    params: <String, String>{'code': code?.value ?? ''},
                  ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final RallyTrial? trial = ref.watch(rallyTrialProvider);
    // Immer derselbe Baum, damit die Seite ihren Zustand behält.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints page) {
              final MediaQueryData media = MediaQuery.of(context);
              // Die Tastatur verdeckt zuerst den Streifen. Zöge die Seite ihn
              // nicht ab, bliebe über der Tastatur eine Lücke (P146).
              final double strip = trial == null
                  ? 0
                  : media.size.height - page.maxHeight;
              return MediaQuery(
                data: media
                    .removePadding(removeBottom: trial != null)
                    .copyWith(
                      viewInsets: media.viewInsets.copyWith(
                        bottom: math.max(0, media.viewInsets.bottom - strip),
                      ),
                    ),
                child: widget.child,
              );
            },
          ),
        ),
        if (trial != null) _strip(trial),
      ],
    );
  }

  Widget _strip(RallyTrial trial) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundSnapshot? round = ref.watch(currentRoundProvider).snapshot;
    // Wer kein eigenes Team hat, leitet über die Verabredung. Im Finale darf
    // jede Person die Zeit vorspulen: Bleibt die Leitung still, blättert sie.
    final bool canTurnTime =
        <RoundSnapshot?>[
          round,
          ref.watch(openAppointmentProvider).snapshot,
        ].any(
          (RoundSnapshot? each) =>
              each != null &&
              each.planned != null &&
              (each.state == RoundState.revealing ||
                  each.state == RoundState.running && each.me.isLead),
        );
    final RoundCode? code =
        widget.code ?? ((round?.isActive ?? false) ? round?.code : null);
    const Color ground = Color(0xFF1F2A44);
    const Color ink = Color(0xFFFFFFFF);
    Widget button(Key key, String label, Future<void> Function() act) =>
        RoundQuietButton(
          key: key,
          label: strings.text(label),
          color: ink,
          borderColor: ink,
          onPressed: () => reportDetached(act(), origin: 'rally.trial.strip'),
        );
    return Material(
      color: ground,
      child: SafeArea(
        top: false,
        // Sonst schrumpfte er mit der Tastatur, und die Karte wüchse mit.
        maintainBottomViewPadding: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height / 2,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextButton(
                  key: RallyTrialStrip.toggleKey,
                  onPressed: () => setState(() => _isOpen = !_isOpen),
                  style: TextButton.styleFrom(
                    foregroundColor: ink,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(
                    '${_isOpen ? '▾' : '▸'} ${strings.text('round.trial.title')}',
                    textAlign: TextAlign.center,
                  ),
                ),
                if (_isOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: <Widget>[
                        Text(
                          strings.text('round.trial.answers'),
                          style: const TextStyle(color: ink, fontSize: 14),
                        ),
                        if (code != null)
                          button(
                            RallyTrialStrip.addKey,
                            'round.trial.addMate',
                            () => _add(trial, code),
                          )
                        else ...<Widget>[
                          button(
                            RallyTrialStrip.inviteKey,
                            'round.trial.invite',
                            () => _beInvited(trial),
                          ),
                          button(
                            RallyTrialStrip.meetingKey,
                            'rally.meet.trial.invite',
                            () => _beInvitedToMeeting(trial),
                          ),
                        ],
                        if (canTurnTime) ...<Widget>[
                          button(
                            RallyTrialStrip.laterKey,
                            'rally.lead.trial.later',
                            () => _skipAhead(trial),
                          ),
                          button(
                            RallyTrialStrip.quietKey,
                            trial.hasQuietTeam
                                ? 'rally.lead.trial.loud'
                                : 'rally.lead.trial.quiet',
                            () async => setState(trial.toggleQuietTeam),
                          ),
                        ],
                        if (_said case final String said)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              said,
                              style: const TextStyle(color: ink, fontSize: 16),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
