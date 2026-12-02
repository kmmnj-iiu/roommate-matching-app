import 'dart:async';
import 'dart:convert';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/services/dorm_stay_service.dart';
import 'package:dorm_mate/services/gemini_client.dart';
import 'package:dorm_mate/services/user_storage_service.dart';

class AiRecommendation {
  final Roommate profile;
  final double totalScore;
  final double patternScore;
  final double habitScore;
  final String reason;
  final List<String> warnings;

  AiRecommendation({
    required this.profile,
    required this.totalScore,
    required this.patternScore,
    required this.habitScore,
    required this.reason,
    required this.warnings,
  });
}

class AiMatchResponse {
  final int eligibleCount;
  final List<AiRecommendation> recommendations;

  /// GPS 기록으로 AI가 분석한 내 기숙사 체류 (예: '중간 (42%)', 'GPS 데이터 없음')
  final String myStayLabel;

  AiMatchResponse({
    required this.eligibleCount,
    required this.recommendations,
    this.myStayLabel = Roommate.unanalyzedStay,
  });
}

class AiMatchingService {
  /// 생활습관 6항목 (AI에게 가중치를 줄 때 이 순서로 보낸다)
  static const habitItems = [
    '잠귀 예민도',
    '코골이 여부',
    '청소 빈도',
    '방 안 식사',
    '방 안 통화',
    '음주 빈도',
  ];

  /// 중요도 순위별 가중치(%): 1순위 30, 2순위 25, 3순위 20, 4순위 12, 5순위 8, 6순위 5 (합 100)
  static const rankWeights = [30, 25, 20, 12, 8, 5];

  /// 한 학생의 중요도 순서 → 항목별 가중치(%). 순서에 없는 항목은 뒤 순위로 채운다
  static Map<String, double> priorityWeights(List<String> order) {
    final full = [
      for (final item in order)
        if (habitItems.contains(item)) item,
      for (final item in habitItems)
        if (!order.contains(item)) item,
    ];
    return {
      for (var i = 0; i < full.length; i++) full[i]: rankWeights[i].toDouble(),
    };
  }

  /// 두 학생의 가중치 평균 (habitItems 순서, 합 100)
  static List<double> pairWeights(List<String> a, List<String> b) {
    final wa = priorityWeights(a), wb = priorityWeights(b);
    return [for (final item in habitItems) (wa[item]! + wb[item]!) / 2];
  }

  /// 프롬프트용 문자열: "잠귀 예민도 30%, 코골이 여부 25%, ..."
  static String weightsText(Map<String, double> w) =>
      habitItems.map((i) => '$i ${_fmt(w[i]!)}%').join(', ');

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  static Future<AiMatchResponse> findTop5Matches({
    required String myStudentId,
    required String myDorm,
    required String mySmoking,
    required String mySleep,
    required String myWake,
    required String myFirstClass,
    required int myDrinking,
    required int myCleaning,
    required String myEatInRoom,
    required String myCallInRoom,
    required String myLightSleeper,
    required String mySnoring,
    required List<String> rank3Priorities,
  }) async {
    // ★ 룸메이트가 이미 확정된 학생은 추천을 받을 수 없음
    await UserStorageService.ensureNotMatched();
    // ★ 신청 기간이 끝나면 추천도 받을 수 없음 (남은 학생은 기숙사에서 일괄 매칭)
    await UserStorageService.ensureApplicationOpen();

    // ★ 가입한 학생 (+ 테스트 모드에서는 샘플 60명) 통합 로드
    final allCandidates = await UserStorageService.loadAllCandidates();

    // ★ 1순위 조건 필터링 + 본인(학번) 제외
    final filtered = allCandidates
        .where(
          (r) =>
              r.dorm == myDorm &&
              r.smoking == mySmoking &&
              r.studentId != myStudentId,
        )
        .toList();

    if (filtered.isEmpty) {
      return AiMatchResponse(eligibleCount: 0, recommendations: []);
    }

    // ★ 기숙사 체류는 학생이 입력하지 않는다: 지난 학기 GPS 기록을 AI가 먼저 분석해서 채운다
    final me = Roommate(
      studentId: myStudentId,
      name: '',
      dorm: myDorm,
      smoking: mySmoking,
      sleep: mySleep,
      wake: myWake,
      firstClass: myFirstClass,
      drinkingPerWeek: myDrinking,
      cleaningPerWeek: myCleaning,
      eatInRoom: myEatInRoom,
      callInRoom: myCallInRoom,
      lightSleeper: myLightSleeper,
      snoring: mySnoring,
    );
    await DormStayService.analyzeAndApply([me, ...filtered]);
    final myStay = me.stayLabel;
    final myStayPattern = me.staySummary.isEmpty
        ? ''
        : ' / 패턴: ${me.staySummary}';

    final candidatesJson = filtered
        .map(
          (r) => {
            'id': r.studentId,
            'name': r.name,
            'sleep': r.sleep,
            'wake': r.wake,
            'first_class': r.firstClass,
            'stay': r.stayLabel,
            if (r.staySummary.isNotEmpty) 'stay_pattern': r.staySummary,
            'drink': r.drinkingPerWeek,
            'clean': r.cleaningPerWeek,
            'eat': r.eatInRoom,
            'call': r.callInRoom,
            'light_sleeper': r.lightSleeper,
            'snoring': r.snoring,
          },
        )
        .toList();

    final weightText = weightsText(priorityWeights(rank3Priorities));

    final prompt =
        '''
기숙사 룸메이트 매칭 평가관으로서 기준 사용자와 후보자들을 비교해 점수와 추천 사유를 산출하라.
- pattern_score(40~100): 취침($mySleep), 기상($myWake), 첫수업($myFirstClass), 기숙사 체류($myStay) 조화도. 체류는 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 08~24시 기숙사 체류 수준(비율)이며, 한쪽이라도 'GPS 데이터 없음'이면 체류는 비교하지 않는다
- habit_score(40~100): 음주($myDrinking회), 청소($myCleaning회), 식사($myEatInRoom), 통화($myCallInRoom), 잠귀예민($myLightSleeper), 코골이($mySnoring)을 항목마다 40~100점으로 매긴 뒤, 기준 사용자의 중요도 순위로 정한 가중치로 가중평균한다. 가중치: $weightText (합 100%). '상관없음'은 감점 없음
- total_score: pattern_score 70% + habit_score 30% (소수점 1자리)
- warnings: 잠귀예민 O인데 상대 코골이 O이거나 생활 차이가 큰 경우 주의사항 1줄(없으면 [])

기준 사용자: 취침 $mySleep, 기상 $myWake, 첫수업 $myFirstClass, 체류 $myStay$myStayPattern, 음주 $myDrinking, 청소 $myCleaning, 식사 $myEatInRoom, 통화 $myCallInRoom, 잠귀예민 $myLightSleeper, 코골이 $mySnoring
후보자: ${jsonEncode(candidatesJson)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"id":"후보자 id 그대로","total_score":91.5,"pattern_score":93.0,"habit_score":88.0,"reason":"핵심 평가 2문장","warnings":[]}]
''';

    return GeminiClient.generateJson(prompt, (json) {
      final resultList = json as List<dynamic>;
      final resultMap = {
        for (var item in resultList) item['id'].toString(): item,
      };

      final List<AiRecommendation> recs = [];
      for (var r in filtered) {
        final info = resultMap[r.studentId];
        if (info != null) {
          final total = (info['total_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final pattern = (info['pattern_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final habit = (info['habit_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final reason = info['reason']?.toString() ?? '';
          final warns =
              (info['warnings'] as List?)
                  ?.map((w) => w.toString())
                  .where((w) => w.isNotEmpty)
                  .toList() ??
              [];

          r.score = total.round();
          r.aiReason = reason;

          recs.add(
            AiRecommendation(
              profile: r,
              totalScore: total,
              patternScore: pattern,
              habitScore: habit,
              reason: reason,
              warnings: warns,
            ),
          );
        }
      }

      recs.sort((a, b) => b.totalScore.compareTo(a.totalScore));
      return AiMatchResponse(
        eligibleCount: filtered.length,
        recommendations: recs.take(5).toList(),
        myStayLabel: myStay,
      );
    });
  }
}
