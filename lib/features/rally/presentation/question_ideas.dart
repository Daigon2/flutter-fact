/// Womit eine eigene Frage anfangen kann, passend zum Anlass (R15).
///
/// Jede ist so geschrieben, dass sie ohne Änderung funktioniert. Die
/// Schätzfrage steht vorn, denn an ihr hängt das Finale.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';

/// Ein Vorschlag und wie man darauf antwortet.
typedef QuestionIdea = ({String text, AnswerKind kind});

const Map<PlanOccasion, List<(String, AnswerKind)>> _ideas =
    <PlanOccasion, List<(String, AnswerKind)>>{
      PlanOccasion.birthday: <(String, AnswerKind)>[
        ('birthday.bike', AnswerKind.estimate),
        ('birthday.year', AnswerKind.number),
        ('birthday.lost', AnswerKind.choice),
        ('birthday.pet', AnswerKind.text),
      ],
      PlanOccasion.company: <(String, AnswerKind)>[
        ('company.coffee', AnswerKind.estimate),
        ('company.sign', AnswerKind.choice),
        ('company.longest', AnswerKind.text),
      ],
      PlanOccasion.bachelorParty: <(String, AnswerKind)>[
        ('bachelorParty.messages', AnswerKind.estimate),
        ('bachelorParty.met', AnswerKind.text),
        ('bachelorParty.first', AnswerKind.choice),
      ],
      PlanOccasion.kids: <(String, AnswerKind)>[
        ('kids.steps', AnswerKind.estimate),
        ('kids.windows', AnswerKind.number),
        ('kids.animal', AnswerKind.text),
      ],
      PlanOccasion.justSo: <(String, AnswerKind)>[
        ('justSo.stairs', AnswerKind.estimate),
        ('justSo.before', AnswerKind.choice),
        ('justSo.door', AnswerKind.text),
      ],
    };

/// Die Vorschläge zu [occasion]. [first] steht vorn, wenn schon klar ist, wie
/// geantwortet werden soll.
List<QuestionIdea> ideasFor(
  PlanOccasion? occasion,
  AppStrings strings, {
  AnswerKind? first,
}) {
  final List<QuestionIdea> all = <QuestionIdea>[
    for (final (String key, AnswerKind kind)
        in _ideas[occasion ?? PlanOccasion.justSo]!)
      (text: strings.text('rally.own.idea.$key'), kind: kind),
  ];
  return <QuestionIdea>[
    ...all.where((QuestionIdea idea) => idea.kind == first),
    ...all.where((QuestionIdea idea) => idea.kind != first),
  ];
}
