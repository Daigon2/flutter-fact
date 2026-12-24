/// Bis wohin diese Person die Neuigkeiten der Leitung weggetippt hat (R17).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was hier gelesen ist, auch wenn der Server es noch nicht weiß.
typedef ReadNewsUpTo = ({RoundId round, int no});

/// Der Lesestand dieses Handys. Ohne Netz gilt er sofort und geht hinaus, sobald
/// wieder ein Stand kommt. Endet die App vorher, steht die Neuigkeit noch einmal
/// da. Das ist besser, als sie zu verlieren.
final NotifierProvider<NewsReadingNotifier, ReadNewsUpTo?> newsReadingProvider =
    NotifierProvider<NewsReadingNotifier, ReadNewsUpTo?>(
      NewsReadingNotifier.new,
    );

/// Was in [round] noch niemand auf diesem Handy gelesen hat.
List<RoundNews> unreadNews(RoundSnapshot round, ReadNewsUpTo? read) =>
    <RoundNews>[
      for (final RoundNews news in round.planned?.news ?? const <RoundNews>[])
        if (read?.round != round.id || news.no > read!.no) news,
    ];

/// Hält [newsReadingProvider].
class NewsReadingNotifier extends Notifier<ReadNewsUpTo?> {
  bool _isWaiting = false;
  bool _isSending = false;

  @override
  ReadNewsUpTo? build() {
    // Ein anderes Konto liest für sich.
    ref.watch(rallyRoundsProvider);
    _isWaiting = _isSending = false;
    void retry(RoundSync sync) {
      if (_isWaiting && sync == RoundSync.live) {
        reportDetached(_send(), origin: 'rally.news.retry');
      }
    }

    ref
      ..listen(currentRoundProvider, (_, CurrentRound next) => retry(next.sync))
      ..listen(
        openAppointmentProvider,
        (_, OpenAppointment next) => retry(next.sync),
      );
    return null;
  }

  /// Die Person hat in [round] alles bis [no] gelesen.
  void read(RoundId round, int no) {
    state = (round: round, no: no);
    _isWaiting = true;
    reportDetached(_send(), origin: 'rally.news.read');
  }

  Future<void> _send() async {
    final ReadNewsUpTo? read = state;
    if (read == null || _isSending) {
      return;
    }
    _isSending = true;
    try {
      await ref
          .read(rallyRoundsProvider)
          .act(read.round, ReadNews(read.no), newOperationId());
      _isWaiting = _isWaiting && ref.mounted && state != read;
    } on RallyFailure catch (failure) {
      // Ohne Netz später noch einmal. Alles andere heißt, dass es die Runde
      // oder die Neuigkeit für dieses Handy nicht mehr gibt.
      if (failure is! RallyOffline && failure is! RallyUnavailable) {
        _isWaiting = false;
      }
    } finally {
      _isSending = false;
    }
  }
}
