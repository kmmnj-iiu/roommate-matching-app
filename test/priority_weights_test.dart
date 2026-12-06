import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';

void main() {
  test('순위별 가중치는 30/25/20/12/8/5, 합 100', () {
    expect(AiMatchingService.rankWeights, [30, 25, 20, 12, 8, 5]);
    expect(AiMatchingService.rankWeights.reduce((a, b) => a + b), 100);
  });

  test('학생이 정한 순서대로 가중치를 준다', () {
    final order = habitItems.reversed.toList();
    final w = AiMatchingService.priorityWeights(order);
    expect(w[order[0]], 30);
    expect(w[order[5]], 5);
    expect(w.values.reduce((a, b) => a + b), 100);
  });

  test('빠진 항목은 기본 순서로 뒤를 채우고, 모르는 항목은 무시한다', () {
    final w = AiMatchingService.priorityWeights(['음주 빈도', '없는 항목']);
    expect(w.length, habitItems.length);
    expect(w['음주 빈도'], 30);
    // 나머지는 habitItems 순서대로 2순위부터
    expect(w[habitItems[0]], 25);
    expect(w.values.reduce((a, b) => a + b), 100);
  });

  test('두 학생 가중치는 평균이고 합 100', () {
    final a = habitItems;
    final b = habitItems.reversed.toList();
    final pair = AiMatchingService.pairWeights(a, b);
    expect(pair.length, habitItems.length);
    expect(pair.first, (30 + 5) / 2);
    expect(pair.reduce((x, y) => x + y), closeTo(100, 1e-9));
  });

  test('프롬프트 문자열은 정수면 소수점 없이', () {
    final text = AiMatchingService.weightsText(
      AiMatchingService.priorityWeights(habitItems),
    );
    expect(text, startsWith('${habitItems[0]} 30%, ${habitItems[1]} 25%'));
  });
}
