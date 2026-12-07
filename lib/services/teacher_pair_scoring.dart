import 'dart:async';
import 'dart:convert';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/teacher_models.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/gemini_client.dart';
import 'package:dorm_mate/services/scoring_rules.dart';

/// 선생님 일괄 매칭에서 학생 쌍의 궁합 점수를 Gemini에게 받아 온다.
/// 점수는 항상 AI가 매기며, 끝내 점수를 받지 못한 쌍이 있으면 예외를 던진다 (앱이 대신 계산하지 않음).
abstract final class TeacherPairScoring {
  /// AI 요청 한 번에 넣을 쌍의 수. 무료 키는 분당 요청 수 제한(429)이 있어 너무 작게 나누지 않되,
  /// 150쌍은 AI가 붐빌 때 60초 안에 답을 다 쓰지 못해 시간 초과가 나서 줄였다
  /// (시연 학생 60명 ≈ 880쌍 → 12번 요청)
  static const aiPairsPerRequest = 75;

  /// AI 요청 한 번의 최대 대기 시간 (429 재시도 대기와 모델 여러 개를 시도하는 시간 포함)
  static const aiRequestTimeout = Duration(seconds: 180);

  /// 응답이 실패하거나 일부 쌍이 빠졌을 때 다시 요청하는 횟수 (첫 요청 포함)
  static const aiMaxAttempts = 3;

  /// 동시에 보낼 AI 요청 수 (무료 키 분당 한도 때문에 하나씩 보낸다)
  static const aiConcurrency = 1;

  /// 요청 하나에서 시도할 AI 모델 수 (모델이 많아 하나씩 다 시도하면 너무 오래 걸림)
  static const aiMaxModels = 3;

  /// 두 학번의 순서와 상관없이 같은 쌍 키
  static String pairKey(String a, String b) =>
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  /// 쌍 목록을 aiPairsPerRequest개씩 묶어 AI에 채점을 요청한다.
  /// 묶음마다 실패하거나 빠진 쌍이 있으면 빠진 쌍만 다시 요청한다(최대 aiMaxAttempts번).
  /// 그래도 점수를 못 받은 쌍이 있으면 예외를 던진다.
  static Future<Map<String, PairScore>> scorePairs(
    List<List<TeacherStudent>> pairs, {
    void Function(int done, int total)? onProgress,
  }) async {
    final result = <String, PairScore>{};
    if (pairs.isEmpty) return result;

    final batches = <List<List<TeacherStudent>>>[
      for (var i = 0; i < pairs.length; i += aiPairsPerRequest)
        pairs.sublist(i, (i + aiPairsPerRequest).clamp(0, pairs.length)),
    ];
    var done = 0;
    onProgress?.call(done, batches.length);

    Future<void> scoreBatch(List<List<TeacherStudent>> batch) async {
      var missing = batch;
      Object? lastError;
      for (
        var attempt = 1;
        attempt <= aiMaxAttempts && missing.isNotEmpty;
        attempt++
      ) {
        try {
          result.addAll(
            await _requestScores(missing).timeout(aiRequestTimeout),
          );
        } on AiRateLimitException {
          // 사용량 초과는 바로 다시 요청해도 또 거절되므로 재시도하지 않고 안내한다
          rethrow;
        } catch (e) {
          lastError = e;
        }
        missing = missing
            .where((p) => !result.containsKey(pairKey(p[0].id, p[1].id)))
            .toList();
      }
      if (missing.isNotEmpty) {
        final reason = lastError == null
            ? 'AI가 ${missing.length}개 쌍의 점수를 주지 않았어요.'
            : lastError is TimeoutException
            ? 'AI 응답이 늦어요.'
            : friendlyError(lastError);
        throw Exception('AI 분석에 실패했어요. $reason');
      }
      done++;
      onProgress?.call(done, batches.length);
    }

    // 무료 API 사용량 제한을 고려해 aiConcurrency개씩 나눠서 동시에 요청
    for (var i = 0; i < batches.length; i += aiConcurrency) {
      await Future.wait(
        batches.skip(i).take(aiConcurrency).map(scoreBatch),
        eagerError: true,
      );
    }
    return result;
  }

  /// AI 요청 한 번: 주어진 쌍들의 점수를 받아온다 (받은 만큼만 돌려줌)
  static Future<Map<String, PairScore>> _requestScores(
    List<List<TeacherStudent>> pairs,
  ) {
    final studentsById = <String, TeacherStudent>{
      for (final p in pairs) ...{p[0].id: p[0], p[1].id: p[1]},
    };
    final pairIds = [
      for (final p in pairs) [p[0].id, p[1].id],
    ];
    // 쌍마다 두 학생의 중요도 순위 가중치를 평균해서 함께 보낸다 (habitItems 순서)
    final pairsWithWeights = [
      for (final p in pairs)
        [
          p[0].id,
          p[1].id,
          AiMatchingService.pairWeights(
            p[0].priorities,
            p[1].priorities,
          ).map((w) => w == w.roundToDouble() ? w.toInt() : w).toList(),
        ],
    ];
    final itemOrder = habitItems.join(', ');
    final rankWeightText = [
      for (var i = 0; i < AiMatchingService.rankWeights.length; i++)
        '${i + 1}순위 ${AiMatchingService.rankWeights[i]}%',
    ].join(', ');

    final prompt =
        '''
기숙사 룸메이트 배정 평가관으로서 '평가할 쌍'의 각 쌍이 한 방을 쓸 때의 생활 만족도를 평가하라.
학생 정보의 모든 항목을 빠짐없이 비교해야 한다. pattern_score는 생활패턴 점수, habit_score는 생활습관 점수다.

${ScoringRules.criteria}
- 가중치는 쌍마다 주어진 weights이며 [$itemOrder] 순서, 합은 100이다. 각 학생의 priorities(중요도 순서)를 $rankWeightText로 바꾼 뒤 두 학생의 값을 평균한 것이다

[score] pattern_score × ${ScoringRules.patternRatio} + habit_score × ${ScoringRules.habitRatio} (소수점 1자리)
[reason] 가장 잘 맞는 점과 가장 주의할 점을 담은 한국어 1~2문장

학생 정보: ${jsonEncode(studentsById.values.map((s) => s.toAiJson()).toList())}

평가할 쌍 [id1, id2, weights] (총 ${pairIds.length}개, 하나도 빠짐없이 출력): ${jsonEncode(pairsWithWeights)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"a":"id1","b":"id2","pattern_score":90.0,"habit_score":80.0,"score":87.0,"reason":"1~2문장"}]
''';

    final wanted = {for (final p in pairIds) pairKey(p[0], p[1])};
    return GeminiClient.generateJson(
      prompt,
      (json) {
        final scores = <String, PairScore>{};
        for (final item in json as List<dynamic>) {
          final a = item['a']?.toString();
          final b = item['b']?.toString();
          if (a == null || b == null) continue;
          final key = pairKey(a, b);
          if (!wanted.contains(key)) continue;

          final pattern = item['pattern_score'];
          final habit = item['habit_score'];
          if (pattern is! num || habit is! num) continue;
          final p = ScoringRules.clamp(pattern);
          final h = ScoringRules.clamp(habit);
          // 총점은 AI가 매긴 두 점수로 앱이 다시 계산한다 (AI의 덧셈 실수 방지)
          final t = ScoringRules.total(p, h);
          scores[key] = PairScore(t, p, h, item['reason']?.toString() ?? '');
        }
        if (scores.isEmpty) {
          throw Exception('AI 응답에서 점수를 읽지 못했어요.');
        }
        return scores;
      },
      timeout: const Duration(seconds: 60),
      maxModels: aiMaxModels,
    );
  }
}

/// AI가 매긴 한 쌍의 점수 (총점은 생활패턴 70% + 생활습관 30%로 앱이 다시 맞춘 값)
class PairScore {
  final double score;
  final double pattern;
  final double habit;
  final String reason;

  const PairScore(this.score, this.pattern, this.habit, this.reason);
}
