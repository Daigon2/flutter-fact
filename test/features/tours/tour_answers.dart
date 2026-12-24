import 'package:fact_app/features/tours/application/tour_planning.dart';

/// Geht die drei Fragen bis zur Übersicht durch.
extension AnswerTourQuestions on TourPlanningNotifier {
  /// Lust und Zeit bleiben, wie sie sind, es beginnt am eigenen Standort.
  void answerAll() {
    next();
    chooseOwn();
    next();
  }
}
