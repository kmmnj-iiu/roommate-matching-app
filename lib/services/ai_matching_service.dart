import 'dart:convert';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/dorm_stay_service.dart';
import 'package:dorm_mate/services/gemini_client.dart';
import 'package:dorm_mate/services/user_storage_service.dart';

/// 추천 후보 한 명과 AI가 매긴 점수·이유 (공유 모델 [Roommate]는 바꾸지 않고 따로 담는다)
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

/// 학생 추천 결과 (TOP 5와 내 체류 표기)
class AiMatchResponse {
  final List<AiRecommendation> recommendations;

  /// GPS 기록으로 AI가 분석한 내 기숙사 체류 (예: '중간 (42%)', 'GPS 데이터 없음')
  final String myStayLabel;

  /// AI를 다시 부르지 않고 저장해 둔 지난 결과를 돌려준 경우
  final bool fromCache;

  AiMatchResponse({
    required this.recommendations,
    this.myStayLabel = Roommate.unanalyzedStay,
    this.fromCache = false,
  });

  AiMatchResponse _asCached() => AiMatchResponse(
    recommendations: recommendations,
    myStayLabel: myStayLabel,
    fromCache: true,
  );
}

/// 후보 한 명의 AI 점수 (생활패턴·생활습관)
typedef _Scored = ({Roommate profile, double pattern, double habit});

/// 학생 AI 추천 TOP 5 (점수 요청 → 상위 5명 이유 요청)와 중요도 가중치
class AiMatchingService {
  /// 학번 → 마지막 추천 (AI에 보낸 내용 전체를 key로). 앱을 끄면 사라진다.
  /// 내 프로필·중요도·후보 목록과 후보 정보가 하나라도 바뀌면 key가 달라져 다시 AI에게 묻는다.
  static final _lastResults =
      <String, ({String key, AiMatchResponse response})>{};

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

  /// AI가 돌려준 [{"id": ...}, ...] 배열 → id별 항목
  static Map<String, dynamic> _byId(dynamic json) => {
    for (final item in json as List<dynamic>) item['id'].toString(): item,
  };

  /// 종합 점수 = 생활패턴 70% + 생활습관 30% (소수 첫째 자리)
  static double _total(_Scored s) =>
      ((s.pattern * 0.7 + s.habit * 0.3) * 10).roundToDouble() / 10;

  /// 내 프로필 [p]와 같은 동·같은 흡연 여부인 후보 중 AI 점수 TOP 5를 구한다
  static Future<AiMatchResponse> findTop5Matches(
    RegisteredUserProfile p,
  ) async {
    // ★ 룸메이트가 이미 확정된 학생은 추천을 받을 수 없음
    await UserStorageService.ensureNotMatched();
    // ★ 신청 기간이 끝나면 추천도 받을 수 없음 (남은 학생은 기숙사에서 일괄 매칭)
    await UserStorageService.ensureApplicationOpen();

    // ★ 가입한 학생 전부 (시연용 학생 60명 포함)
    final allCandidates = await UserStorageService.loadAllCandidates();

    // ★ 1순위 조건 필터링 + 본인(학번) 제외
    final candidates = allCandidates
        .where(
          (r) =>
              r.dorm == p.dorm &&
              r.smoking == p.smoking &&
              r.studentId != p.studentId,
        )
        .toList();

    if (candidates.isEmpty) {
      return AiMatchResponse(recommendations: []);
    }

    // ★ 기숙사 체류는 학생이 입력하지 않는다: 지난 학기 GPS 기록을 AI가 먼저 분석해서 채운다
    final analyzed = await DormStayService.analyze([
      p.toRoommate(),
      ...candidates,
    ]);
    final me = analyzed.first;
    final others = analyzed.sublist(1);
    final myStay = me.stayLabel;
    final myStayPattern = me.staySummary.isEmpty
        ? ''
        : ' / 패턴: ${me.staySummary}';

    final candidatesJson = others
        .map(
          (r) => {
            'id': r.studentId,
            'name': r.displayName, // 실명 대신 닉네임 (추천 이유에 실명이 나오지 않도록)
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

    final weightText = weightsText(priorityWeights(p.rank3Priorities));
    final myInfo =
        '취침 ${p.sleep}, 기상 ${p.wake}, 첫수업 ${p.firstClass}, 체류 $myStay$myStayPattern, '
        '음주 ${p.drinkingPerWeek}, 청소 ${p.cleaningPerWeek}, 식사 ${p.eatInRoom}, 통화 ${p.callInRoom}, '
        '잠귀예민 ${p.lightSleeper}, 코골이 ${p.snoring}';

    // AI에 보낼 내용이 지난번과 똑같으면 저장해 둔 결과를 그대로 쓴다 (무료 사용량이 하루 약 20번이라)
    final cacheKey = jsonEncode([myInfo, weightText, candidatesJson]);
    final last = _lastResults[p.studentId];
    if (last != null && last.key == cacheKey) return last.response._asCached();

    // 1단계: 후보 전원의 점수만 받는다 (이유까지 쓰게 하면 응답이 길어져 몇 분씩 걸림)
    final scorePrompt =
        '''
기숙사 룸메이트 매칭 평가관으로서 기준 사용자와 후보자 각각의 궁합 점수를 매겨라.
- p (생활패턴 점수 40~100): 취침, 기상, 요일별 첫수업, 기숙사 체류의 조화도. 체류는 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 08~24시 기숙사 체류 수준(비율)이며, 한쪽이라도 'GPS 데이터 없음'이면 체류는 비교하지 않는다
- h (생활습관 점수 40~100): 음주, 청소, 식사, 통화, 잠귀예민, 코골이를 항목마다 40~100점으로 매긴 뒤, 기준 사용자의 중요도 가중치로 가중평균한다. 가중치: $weightText (합 100%). '상관없음'은 감점 없음

기준 사용자: $myInfo
후보자: ${jsonEncode(candidatesJson)}

다른 설명 없이 순수 JSON 배열만 출력. 후보자 전원을 빠짐없이:
[{"id":"후보자 id 그대로","p":93.0,"h":88.0}]
''';

    final scored = await GeminiClient.generateJson(scorePrompt, (json) {
      final byId = _byId(json);
      final list = <_Scored>[
        for (final r in others)
          if (byId[r.studentId] case final info?)
            (
              profile: r,
              pattern: (info['p'] as num).toDouble().clamp(40.0, 100.0),
              habit: (info['h'] as num).toDouble().clamp(40.0, 100.0),
            ),
      ];
      if (list.isEmpty) throw const FormatException('점수가 비어 있음');
      return list;
    }, timeout: const Duration(seconds: 60));

    // 점수 자체는 모두 AI가 매긴 값이고, 앱은 70/30 합산과 정렬만 한다
    scored.sort((a, b) => _total(b).compareTo(_total(a)));
    final top = scored.take(5).toList();

    // 2단계: 화면에 보이는 TOP 5만 추천 이유와 주의사항을 받는다
    final topJson = [
      for (final s in top)
        {
          ...candidatesJson.firstWhere((c) => c['id'] == s.profile.studentId),
          'pattern_score': s.pattern,
          'habit_score': s.habit,
          'total_score': _total(s),
        },
    ];
    final reasonPrompt =
        '''
기숙사 룸메이트 추천 결과의 설명을 써라. 아래 후보 5명은 AI가 이미 점수를 매겼다(pattern_score 생활패턴, habit_score 생활습관, total_score 종합).
- reason: 점수의 근거가 되는 핵심 2문장. 기준 사용자가 중요하게 여기는 항목(가중치: $weightText)을 우선 언급
- warnings: 잠귀예민 O인데 상대 코골이 O이거나 생활 차이가 큰 경우 주의사항 1줄(없으면 [])

기준 사용자: $myInfo
후보자: ${jsonEncode(topJson)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"id":"후보자 id 그대로","reason":"핵심 평가 2문장","warnings":[]}]
''';

    final response = await GeminiClient.generateJson(reasonPrompt, (json) {
      final byId = _byId(json);
      AiRecommendation recommend(_Scored s) {
        final info = byId[s.profile.studentId];
        return AiRecommendation(
          profile: s.profile,
          totalScore: _total(s),
          patternScore: s.pattern,
          habitScore: s.habit,
          reason: info?['reason']?.toString() ?? '',
          warnings: [
            for (final w in (info?['warnings'] as List?) ?? const [])
              if (w.toString().isNotEmpty) w.toString(),
          ],
        );
      }

      return AiMatchResponse(
        myStayLabel: myStay,
        recommendations: [for (final s in top) recommend(s)],
      );
    });
    _lastResults[p.studentId] = (key: cacheKey, response: response);
    return response;
  }
}
