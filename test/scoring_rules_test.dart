import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_mate/services/scoring_rules.dart';

void main() {
  test('종합 점수는 생활패턴 70% + 생활습관 30%, 소수점 1자리', () {
    expect(ScoringRules.total(90, 80), 87.0);
    expect(ScoringRules.total(73.3, 61.1), 69.6);
    expect(ScoringRules.total(100, 100), 100.0);
  });

  test('AI 점수는 40~100 안으로 자른다', () {
    expect(ScoringRules.clamp(12), 40.0);
    expect(ScoringRules.clamp(130), 100.0);
    expect(ScoringRules.clamp(77.5), 77.5);
  });
}
