// TimeoutException을 쓰기 위해 가져온다
import 'dart:async';
// JSON 변환을 위해 가져온다
import 'dart:convert';

// 생활습관 항목 순서를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 선생님용 학생 모델을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';
// 순위 가중치 계산을 가져온다
import 'package:dorm_mate/services/ai_matching_service.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// Gemini 요청 도구를 가져온다
import 'package:dorm_mate/services/gemini_client.dart';
// 공통 채점 기준을 가져온다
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
      // 작은 학번을 앞에 두고 '|'로 잇는다
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  /// 쌍 목록을 aiPairsPerRequest개씩 묶어 AI에 채점을 요청한다.
  /// 묶음마다 실패하거나 빠진 쌍이 있으면 빠진 쌍만 다시 요청한다(최대 aiMaxAttempts번).
  /// 그래도 점수를 못 받은 쌍이 있으면 예외를 던진다.
  static Future<Map<String, PairScore>> scorePairs(
    // 채점할 쌍들 ([학생A, 학생B] 목록)
    List<List<TeacherStudent>> pairs, {
    // 진행 상황 알림 (끝난 묶음 수, 전체 묶음 수)
    void Function(int done, int total)? onProgress,
  }) async {
    // 쌍 키 → 점수
    final result = <String, PairScore>{};
    // 쌍이 없으면 바로 끝
    if (pairs.isEmpty) return result;

    // 쌍을 75개씩 묶는다
    final batches = <List<List<TeacherStudent>>>[
      // 0, 75, 150, ... 위치마다
      for (var i = 0; i < pairs.length; i += aiPairsPerRequest)
        // 최대 75개 (끝을 넘지 않게)
        pairs.sublist(i, (i + aiPairsPerRequest).clamp(0, pairs.length)),
    ];
    // 끝난 묶음 수
    var done = 0;
    // 처음 진행 상황 (0 / 전체)
    onProgress?.call(done, batches.length);

    // 묶음 하나를 채점한다 (빠진 쌍은 다시 요청)
    Future<void> scoreBatch(List<List<TeacherStudent>> batch) async {
      // 아직 점수를 못 받은 쌍 (처음엔 묶음 전체)
      var missing = batch;
      // 마지막 오류
      Object? lastError;
      // 최대 3번, 빠진 쌍이 있는 동안 반복
      for (
        // 첫 시도
        var attempt = 1;
        // 횟수 안이고 빠진 쌍이 있으면 계속
        attempt <= aiMaxAttempts && missing.isNotEmpty;
        // 다음 시도
        attempt++
      ) {
        // 요청
        try {
          // 받은 점수를 결과에 더한다
          result.addAll(
            // 빠진 쌍만 요청 (180초 제한)
            await _requestScores(missing).timeout(aiRequestTimeout),
          );
        } on AiRateLimitException {
          // 사용량 초과는 바로 다시 요청해도 또 거절되므로 재시도하지 않고 안내한다
          rethrow;
          // 그 밖의 오류는
        } catch (e) {
          // 기억해 두고 다시 시도
          lastError = e;
        }
        // 아직 결과에 없는 쌍만 남긴다
        missing = missing
            // 결과에 없는 쌍
            .where((p) => !result.containsKey(pairKey(p[0].id, p[1].id)))
            // 목록으로
            .toList();
      }
      // 3번 해도 빠진 쌍이 있으면
      if (missing.isNotEmpty) {
        // 실패 이유 문구
        final reason = lastError == null
            // 오류는 없었는데 AI가 일부를 빼먹음
            ? 'AI가 ${missing.length}개 쌍의 점수를 주지 않았어요.'
            // 시간 초과
            : lastError is TimeoutException
            ? 'AI 응답이 늦어요.'
            // 그 밖의 오류
            : friendlyError(lastError);
        // 전체 실패로 알린다
        throw Exception('AI 분석에 실패했어요. $reason');
      }
      // 이 묶음 완료
      done++;
      // 진행 상황 알림
      onProgress?.call(done, batches.length);
    }

    // 무료 API 사용량 제한을 고려해 aiConcurrency개씩 나눠서 동시에 요청
    for (var i = 0; i < batches.length; i += aiConcurrency) {
      // 이번 차례 묶음들을 동시에 처리하고 모두 끝날 때까지 기다린다
      await Future.wait(
        // i번째부터 aiConcurrency개
        batches.skip(i).take(aiConcurrency).map(scoreBatch),
        // 하나라도 실패하면 바로 오류
        eagerError: true,
      );
    }
    // 모든 점수
    return result;
  }

  /// AI 요청 한 번: 주어진 쌍들의 점수를 받아온다 (받은 만큼만 돌려줌)
  static Future<Map<String, PairScore>> _requestScores(
    // 이번에 보낼 쌍들
    List<List<TeacherStudent>> pairs,
  ) {
    // 쌍에 나오는 학생들 (중복 없이, 학번 → 학생)
    final studentsById = <String, TeacherStudent>{
      // 쌍마다 두 학생을 넣는다
      for (final p in pairs) ...{p[0].id: p[0], p[1].id: p[1]},
    };
    // 쌍의 학번 목록 [[id1, id2], ...]
    final pairIds = [
      // 쌍마다
      for (final p in pairs) [p[0].id, p[1].id],
    ];
    // 쌍마다 두 학생의 중요도 순위 가중치를 평균해서 함께 보낸다 (habitItems 순서)
    final pairsWithWeights = [
      // 쌍마다
      for (final p in pairs)
        // [id1, id2, 가중치 6개]
        [
          // 첫 학번
          p[0].id,
          // 둘째 학번
          p[1].id,
          // 두 학생의 평균 가중치
          AiMatchingService.pairWeights(
            // 첫 학생 순서
            p[0].priorities,
            // 둘째 학생 순서
            p[1].priorities,
            // 정수면 정수로 바꿔 프롬프트를 짧게
          ).map((w) => w == w.roundToDouble() ? w.toInt() : w).toList(),
        ],
    ];
    // 가중치 항목 순서 글자
    final itemOrder = habitItems.join(', ');
    // '1순위 30%, 2순위 25%, ...' 글자
    final rankWeightText = [
      // 순위마다
      for (var i = 0; i < AiMatchingService.rankWeights.length; i++)
        // 'n순위 x%'
        '${i + 1}순위 ${AiMatchingService.rankWeights[i]}%',
      // 쉼표로 잇는다
    ].join(', ');

    // AI 프롬프트 (안쪽에는 주석을 달지 않는다)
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

    // 요청한 쌍 키들 (요청하지 않은 쌍이 응답에 섞이면 버리기 위해)
    final wanted = {for (final p in pairIds) pairKey(p[0], p[1])};
    // AI에 요청하고 응답을 점수 Map으로 바꾼다
    return GeminiClient.generateJson(
      // 프롬프트
      prompt,
      // 응답 JSON 해석
      (json) {
        // 쌍 키 → 점수
        final scores = <String, PairScore>{};
        // 응답 항목마다
        for (final item in json as List<dynamic>) {
          // 첫 학번
          final a = item['a']?.toString();
          // 둘째 학번
          final b = item['b']?.toString();
          // 학번이 빠졌으면 건너뛴다
          if (a == null || b == null) continue;
          // 쌍 키
          final key = pairKey(a, b);
          // 요청하지 않은 쌍이면 건너뛴다
          if (!wanted.contains(key)) continue;

          // 생활패턴 점수
          final pattern = item['pattern_score'];
          // 생활습관 점수
          final habit = item['habit_score'];
          // 숫자가 아니면 건너뛴다
          if (pattern is! num || habit is! num) continue;
          // 40~100으로 자른 생활패턴
          final p = ScoringRules.clamp(pattern);
          // 40~100으로 자른 생활습관
          final h = ScoringRules.clamp(habit);
          // 총점은 AI가 매긴 두 점수로 앱이 다시 계산한다 (AI의 덧셈 실수 방지)
          final t = ScoringRules.total(p, h);
          // 저장
          scores[key] = PairScore(t, p, h, item['reason']?.toString() ?? '');
        }
        // 하나도 못 읽었으면
        if (scores.isEmpty) {
          // 오류 (다른 모델로 다시 시도하게 됨)
          throw Exception('AI 응답에서 점수를 읽지 못했어요.');
        }
        // 읽은 점수들
        return scores;
      },
      // 모델 하나당 60초
      timeout: const Duration(seconds: 60),
      // 최대 3개 모델까지 시도
      maxModels: aiMaxModels,
    );
  }
}

/// AI가 매긴 한 쌍의 점수 (총점은 생활패턴 70% + 생활습관 30%로 앱이 다시 맞춘 값)
class PairScore {
  // 종합 점수
  final double score;
  // 생활패턴 점수
  final double pattern;
  // 생활습관 점수
  final double habit;
  // AI가 쓴 이유
  final String reason;

  // 생성자 (순서대로: 종합, 패턴, 습관, 이유)
  const PairScore(this.score, this.pattern, this.habit, this.reason);
}
