part of 'in_memory_rally_server.dart';

/// Unterwegs leiten (R17). Reihenfolge der Prüfungen: Leitung, Zustand, Inhalt,
/// Grenzen.
extension on InMemoryRallyServer {
  RoundOutcome _lead(
    _Round round,
    _Planned planned,
    _Member member,
    LeadAction action,
  ) {
    _requireLead(member);
    switch (action) {
      case AppointLead(member: final MemberId id):
        _requireActive(round);
        return _appoint(round, id);
      case DismissLead(member: final MemberId id):
        _requireActive(round);
        final _Member target = _presentMember(round, id);
        _protectHost(target);
        return _change(round, target.isLead, () => target.isLead = false);
      case EraseRound():
        _requireClosed(round);
        _erase(round);
        return const Applied();
      case StartReveal():
        return _startReveal(round);
      case AdjustPoints() || SetExcluded():
        final bool isRevealing = round.state == RoundState.revealing;
        if (round.state == RoundState.finished ||
            isRevealing && !_revealOf(round, languages.first).canCorrect) {
          throw const ResultIsFinal();
        }
        if (!isRevealing) {
          _requireState(round, RoundState.running);
        }
      case SendMessage() || ExtendTime() || CloseStation():
        _requireState(round, RoundState.running);
    }
    switch (action) {
      case SendMessage(:final LeadPhrase? phrase, :final String? text):
        final String? words = text == null
            ? null
            : _checkedText(text, PlanRules.maxMessage);
        if (planned.news.whereType<LeadMessage>().length >=
            PlanRules.maxMessages) {
          throw const EntryLimit();
        }
        _announce(
          round,
          (int no) => LeadMessage(
            no: no,
            at: now,
            by: member.id,
            phrase: phrase,
            text: words,
          ),
        );
      case ExtendTime(:final int number):
        if (number <= planned.extensions) {
          return const Superseded();
        }
        if (round.limit == null ||
            number != planned.extensions + 1 ||
            number > PlanRules.maxExtensions) {
          throw RoundRequestRejected('extension $number');
        }
        planned.extensions = number;
        round.limit = round.limit! + PlanRules.extension;
        _announce(
          round,
          (int no) => TimeExtended(
            no: no,
            at: now,
            by: member.id,
            endsAt: round.endsAt!,
          ),
        );
      case CloseStation(:final int station):
        if (station < 1 || station > round.stations.length) {
          throw RoundRequestRejected('station $station');
        }
        if (!planned.closed.add(station)) {
          return const Superseded();
        }
        for (final _Team team in round.teams) {
          team.runOf(station)!.shut();
        }
        _announce(
          round,
          (int no) => StationWasClosed(
            no: no,
            at: now,
            by: member.id,
            station: station,
            // Der Ort heißt in jeder Sprache anders, siehe [_newsFor].
            place: '',
          ),
        );
        _endIfDone(round);
      case AdjustPoints(:final int team, :final PointsAdjustment adjustment):
        final _Team target = _teamNumber(round, team);
        final int points = adjustment.points;
        if (points == 0 || points.abs() > PlanRules.maxAdjustment) {
          throw RoundRequestRejected('adjustment $points');
        }
        final PointsAdjustment entry = PointsAdjustment(
          points,
          _checkedText(adjustment.reason, PlanRules.maxReason),
        );
        if (planned.news.whereType<PointsAdjusted>().length >=
            PlanRules.maxAdjustments) {
          throw const EntryLimit();
        }
        target.adjustments.add(entry);
        _announce(
          round,
          (int no) => PointsAdjusted(
            no: no,
            at: now,
            by: member.id,
            team: team,
            adjustment: entry,
          ),
        );
      case SetExcluded(:final int team, :final bool isExcluded):
        final _Team target = _teamNumber(round, team);
        if (target.isExcluded == isExcluded) {
          return const Superseded();
        }
        target.isExcluded = isExcluded;
        _announce(
          round,
          (int no) => ScoringChanged(
            no: no,
            at: now,
            by: member.id,
            team: team,
            isExcluded: isExcluded,
          ),
        );
      case AppointLead() || DismissLead() || EraseRound() || StartReveal():
    }
    return const Applied();
  }

  void _announce(_Round round, RoundNews Function(int no) news) {
    final List<RoundNews> all = round.planned!.news;
    all.add(news(all.length + 1));
    round.version++;
  }

  _Team _teamNumber(_Round round, int no) =>
      round.team(no) ?? (throw RoundRequestRejected('team $no'));

  /// Wie ein Name, nur länger: dieselbe Form, dieselbe Wortliste.
  String _checkedText(String text, int maxLength) {
    if (RoundName.problemOf(text, maxLength: maxLength) != null ||
        !_names.allows(text)) {
      throw const TextNotAllowed();
    }
    return RoundName.clean(text);
  }

  RoundOutcome _appoint(_Round round, MemberId id) {
    final _Member target = _presentMember(round, id);
    if (target.isLead) {
      return const Superseded();
    }
    if (target.person!._isGuest) {
      throw const LeadNeedsAccount();
    }
    if (round.leads.length >= PlanRules.maxLeads) {
      throw const LeadLimit();
    }
    return _change(round, true, () => target.isLead = true);
  }

  void _protectHost(_Member target) {
    if (target.isHost) {
      throw const RoundRequestRejected('the first lead stays');
    }
  }

  /// Wer noch Coins abrufen könnte, bekommt sie jetzt: Danach weiß niemand mehr
  /// etwas von dieser Runde.
  void _erase(_Round round) {
    for (final _Member member in round.members) {
      if (member.person != null && _rewardOf(round, member) is RewardWaiting) {
        _pay(round, member);
      }
    }
    _rounds.remove(round);
  }

  RoundOutcome _readNews(_Round round, _Member member, int upTo) {
    final List<RoundNews> news = round.planned!.news;
    if (upTo < 1 || upTo > news.length) {
      throw RoundRequestRejected('news $upTo');
    }
    return _change(round, upTo > member.newsRead, () {
      member.newsRead = upTo;
      member.team?.hasRead(upTo);
    });
  }

  // Zeigen ------------------------------------------------------------------

  /// Was [me] noch nicht gelesen hat und angeht. Von sich selbst muss niemand
  /// lesen.
  List<RoundNews> _newsFor(_Round round, _Member me, String languageCode) {
    final bool isRevealing = round.state == RoundState.revealing;
    if (round.state != RoundState.running && !isRevealing) {
      return const <RoundNews>[];
    }
    bool concerns(int team) => me.isLead || me.team?.no == team;
    return List<RoundNews>.unmodifiable(<RoundNews>[
      for (final RoundNews news in round.planned!.news)
        if (news.no > me.newsRead && news.by != me.id)
          if (news case StationWasClosed(:final int station) when !isRevealing)
            StationWasClosed(
              no: news.no,
              at: news.at,
              by: news.by,
              station: station,
              place: round.stations[station - 1].placeIn(languageCode),
            )
          else if (switch (news) {
            PointsAdjusted(:final int team) ||
            ScoringChanged(:final int team) => concerns(team),
            // Mehr Zeit oder „beeilt euch“ hilft im Finale niemandem mehr.
            _ => !isRevealing,
          })
            news,
    ]);
  }

  LeadSight? _sightOf(_Round round, _Member me, String languageCode) {
    if (!me.isLead ||
        round.state != RoundState.running &&
            round.state != RoundState.revealing) {
      return null;
    }
    final _Planned planned = round.planned!;
    final LeadMessage? last = planned.news.whereType<LeadMessage>().lastOrNull;
    return LeadSight(
      audience: planned.audience,
      extensions: planned.extensions,
      message: last == null
          ? null
          : SentMessage(last, <int>{
              for (final _Team team in round.teams)
                // Die eigene bekommt niemand gezeigt, siehe [_newsFor].
                if (team.newsRead >= last.no ||
                    round.present.any(
                      (_Member m) => m.id == last.by && m.team == team,
                    ))
                  team.no,
            }),
      stations: List<LeadStation>.unmodifiable(<LeadStation>[
        for (final (int i, RoundStop stop) in round.stations.indexed)
          LeadStation(
            no: i + 1,
            place: stop.placeIn(languageCode),
            point: stop.point,
            isClosed: planned.closed.contains(i + 1),
          ),
      ]),
      teams: List<LeadTeam>.unmodifiable(<LeadTeam>[
        for (final _Team team in round.teams)
          LeadTeam(
            no: team.no,
            open: List<int>.unmodifiable(<int>[
              for (final _Run run in team.runs)
                if (!run.state.isSettled) run.no,
            ]),
            lastSeen: round.present
                .where((_Member m) => m.team == team)
                .map((_Member m) => m.lastSeen)
                .fold<DateTime?>(
                  null,
                  (DateTime? a, DateTime b) =>
                      a == null || b.isAfter(a) ? b : a,
                ),
            isExcluded: team.isExcluded,
            adjustments: List<PointsAdjustment>.unmodifiable(team.adjustments),
          ),
      ]),
    );
  }
}
