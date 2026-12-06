import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_mate/services/max_weight_matching.dart';

/// 완전 그래프에서 가능한 모든 짝짓기를 다 해 보고 가장 큰 점수 합 (짝 수가 최대인 것 중에서)
double _bruteForceBest(List<List<double>> w) {
  double best(List<int> left) {
    if (left.length < 2) return 0;
    final first = left.first;
    final rest = left.sublist(1);
    var result = double.negativeInfinity;
    // 홀수면 첫 번째 학생이 남는 경우도 본다
    if (left.length.isOdd) result = best(rest);
    for (var k = 0; k < rest.length; k++) {
      final other = rest[k];
      final remain = [...rest]..removeAt(k);
      result = max(result, w[first][other] + best(remain));
    }
    return result;
  }

  return best([for (var i = 0; i < w.length; i++) i]);
}

double _total(List<List<double>> w, Map<String, dynamic> result) {
  var sum = 0.0;
  for (final p in result['pairs'] as List<List<int>>) {
    sum += w[p[0]][p[1]];
  }
  return sum;
}

List<List<double>> _randomScores(Random rng, int n) {
  final w = List.generate(n, (_) => List<double>.filled(n, 0));
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      // AI 점수처럼 40.0~100.0, 소수 첫째 자리
      w[i][j] = w[j][i] = (400 + rng.nextInt(601)) / 10;
    }
  }
  return w;
}

void main() {
  test('작은 예: 욕심쟁이(가장 높은 쌍부터) 방식보다 합이 크다', () {
    // 0-1이 가장 높지만, 0-2 + 1-3이 합이 더 크다
    final w = [
      [0.0, 100.0, 90.0, 40.0],
      [100.0, 0.0, 40.0, 90.0],
      [90.0, 40.0, 0.0, 40.0],
      [40.0, 90.0, 40.0, 0.0],
    ];
    final result = bestPairingOfCompleteGraph(w);
    expect(_total(w, result), 180);
    expect(result['leftover'], isNull);
  });

  test('0명·1명·홀수 인원', () {
    expect(bestPairingOfCompleteGraph([])['pairs'], isEmpty);
    expect(
      bestPairingOfCompleteGraph([
        [0.0],
      ])['leftover'],
      0,
    );
    final w = _randomScores(Random(1), 5);
    final result = bestPairingOfCompleteGraph(w);
    expect((result['pairs'] as List).length, 2);
    expect(result['leftover'], isNotNull);
  });

  test('무작위 그룹 300개에서 모든 경우를 다 해 본 결과와 같다', () {
    final rng = Random(20261);
    for (var round = 0; round < 300; round++) {
      final n = 2 + rng.nextInt(9); // 2~10명
      final w = _randomScores(rng, n);
      final result = bestPairingOfCompleteGraph(w);

      // 모든 학생이 한 번씩만 쓰이고, 짝 수가 최대
      final used = <int>{};
      for (final p in result['pairs'] as List<List<int>>) {
        expect(used.add(p[0]) && used.add(p[1]), isTrue);
      }
      expect(used.length, n - n % 2);

      expect(
        _total(w, result),
        closeTo(_bruteForceBest(w), 1e-6),
        reason: 'n=$n round=$round',
      );
    }
  });
}
