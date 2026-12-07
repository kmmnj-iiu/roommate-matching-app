// Flutter 테스트 도구(test, expect)를 가져온다
import 'package:flutter_test/flutter_test.dart';

// 테스트할 점수 규칙을 가져온다
import 'package:dorm_mate/services/scoring_rules.dart';

// 테스트 실행 시작점
void main() {
  // 종합 점수 계산식이 70/30, 소수점 1자리인지 확인
  test('종합 점수는 생활패턴 70% + 생활습관 30%, 소수점 1자리', () {
    // 90*0.7 + 80*0.3 = 87.0
    expect(ScoringRules.total(90, 80), 87.0);
    // 73.3*0.7 + 61.1*0.3 = 69.64 → 69.6
    expect(ScoringRules.total(73.3, 61.1), 69.6);
    // 둘 다 만점이면 종합도 만점
    expect(ScoringRules.total(100, 100), 100.0);
  });

  // AI 점수를 40~100 범위로 자르는지 확인
  test('AI 점수는 40~100 안으로 자른다', () {
    // 40보다 작으면 40
    expect(ScoringRules.clamp(12), 40.0);
    // 100보다 크면 100
    expect(ScoringRules.clamp(130), 100.0);
    // 범위 안이면 그대로
    expect(ScoringRules.clamp(77.5), 77.5);
  });
}
