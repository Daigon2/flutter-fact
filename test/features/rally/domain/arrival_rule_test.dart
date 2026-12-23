import 'package:fact_app/features/rally/domain/arrival_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool at(double distance, double accuracy) =>
      hasArrived(distanceMeters: distance, accuracyMeters: accuracy);

  test('T4: 60 m gelten immer, 100 m ab 40 m Ungenauigkeit, mehr nie', () {
    expect(at(60, 0), isTrue);
    expect(at(60.1, 0), isFalse);
    expect(at(100, 0), isFalse);
    expect(at(60, 40), isTrue);
    expect(at(100, 40), isTrue);
    expect(at(100.1, 40), isFalse);
    expect(at(60, 90), isTrue);
    expect(at(100, 90), isTrue);
    expect(at(100.1, 90), isFalse);
  });

  test('eine unsinnige Ungenauigkeit hilft nicht und schadet nicht', () {
    expect(at(60, -5), isTrue);
    expect(at(60.1, -5), isFalse);
    expect(at(double.nan, 10), isFalse);
  });
}
