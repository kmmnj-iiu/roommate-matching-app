// 비동기 도구를 가져온다
import 'dart:async';
// JSON 변환(jsonEncode)을 위해 가져온다
import 'dart:convert';

// 학생 생활 프로필 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// GPS 체류 분석 서비스를 가져온다
import 'package:dorm_mate/services/dorm_stay_service.dart';
// Gemini 요청 도구를 가져온다
import 'package:dorm_mate/services/gemini_client.dart';
// 공통 채점 기준을 가져온다
import 'package:dorm_mate/services/scoring_rules.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 생활습관 항목 순서를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 내 프로필 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 추천 결과 모델을 가져온다
import 'package:dorm_mate/models/recommendation.dart';

// 학생용 AI 룸메이트 추천 (TOP 5)
class AiMatchingService {
  /// 중요도 순위별 가중치(%): 1순위 30, 2순위 25, 3순위 20, 4순위 12, 5순위 8, 6순위 5 (합 100)
  static const rankWeights = [30, 25, 20, 12, 8, 5];

  /// 한 학생의 중요도 순서 → 항목별 가중치(%). 순서에 없는 항목은 뒤 순위로 채운다
  static Map<String, double> priorityWeights(List<String> order) {
    // 빠진 항목 없이 6개를 채운 순서
    final full = [
      // 학생이 정한 순서 중 올바른 항목만
      for (final item in order)
        // habitItems에 있는 것만
        if (habitItems.contains(item)) item,
      // 학생 순서에 없는 항목은 뒤에 붙인다
      for (final item in habitItems)
        // 아직 없는 것만
        if (!order.contains(item)) item,
    ];
    // 항목 → 순위 가중치
    return {
      // i번째 항목에 i순위 가중치
      for (var i = 0; i < full.length; i++) full[i]: rankWeights[i].toDouble(),
    };
  }

  /// 두 학생의 가중치 평균 (habitItems 순서, 합 100)
  static List<double> pairWeights(List<String> a, List<String> b) {
    // 두 학생 각각의 가중치
    final wa = priorityWeights(a), wb = priorityWeights(b);
    // 항목마다 두 값의 평균
    return [for (final item in habitItems) (wa[item]! + wb[item]!) / 2];
  }

  /// 프롬프트용 문자열: "잠귀 예민도 30%, 코골이 여부 25%, ..."
  static String weightsText(Map<String, double> w) =>
      // 항목마다 '이름 숫자%'를 만들어 쉼표로 잇는다
      habitItems.map((i) => '$i ${_fmt(w[i]!)}%').join(', ');

  // 정수면 소수점 없이, 아니면 소수점 1자리로
  static String _fmt(double v) =>
      // 예: 30.0 → '30', 27.5 → '27.5'
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  /// 내 프로필 [myProfile]과 같은 동·같은 흡연 여부인 후보 중 AI 점수 TOP 5를 구한다
  static Future<AiMatchResponse> findTop5Matches(
    // 내 프로필
    RegisteredUserProfile myProfile,
  ) async {
    // 내 학번
    final myStudentId = myProfile.studentId;
    // 내 동
    final myDorm = myProfile.dorm;
    // 내 흡연 여부
    final mySmoking = myProfile.smoking;

    // ★ 룸메이트가 이미 확정된 학생은 추천을 받을 수 없음
    await UserStorageService.ensureNotMatched();
    // ★ 신청 기간이 끝나면 추천도 받을 수 없음 (남은 학생은 기숙사에서 일괄 매칭)
    await UserStorageService.ensureApplicationOpen();

    // ★ 가입한 학생 전부 (시연용 학생 60명 포함)
    final allCandidates = await UserStorageService.loadAllCandidates();

    // ★ 1순위 조건 필터링 + 본인(학번) 제외
    final candidates = allCandidates
        // 조건에 맞는 학생만
        .where(
          // 후보 r이
          (r) =>
              // 같은 동이고
              r.dorm == myDorm &&
              // 흡연 여부가 같고
              r.smoking == mySmoking &&
              // 내가 아닌 학생
              r.studentId != myStudentId,
        )
        // 목록으로
        .toList();

    // 후보가 없으면
    if (candidates.isEmpty) {
      // 빈 추천 결과
      return AiMatchResponse(recommendations: []);
    }

    // ★ 기숙사 체류는 학생이 입력하지 않는다: 지난 학기 GPS 기록을 AI가 먼저 분석해서 채운다
    final analyzed = await DormStayService.analyze([
      // 맨 앞은 나
      myProfile.toRoommate(),
      // 그 뒤로 후보들
      ...candidates,
    ]);
    // 분석된 나 (같은 순서로 돌아온다)
    final me = analyzed.first;
    // 분석된 후보들
    final filtered = analyzed.sublist(1);
    // 내 체류 표시 글자
    final myStay = me.stayLabel;

    // AI에 보낼 후보 정보 목록
    final candidatesJson = [
      // 후보마다
      for (final r in filtered)
        // 실명 대신 닉네임 (추천 이유에 실명이 나오지 않도록)
        {...r.toAiJson(), 'name': r.displayName},
    ];

    // 내 중요도 가중치 글자
    final weightText = weightsText(priorityWeights(myProfile.rank3Priorities));
    // 기준 사용자는 학번 없이 생활 정보만 보낸다
    final myInfo = jsonEncode(me.toAiJson()..remove('id'));

    // 1단계: 후보 전원의 점수만 받는다 (이유까지 쓰게 하면 응답이 길어져 몇 분씩 걸림)
    // (아래 ''' 문자열은 AI 프롬프트이므로 안쪽에는 주석을 달지 않는다)
    final scorePrompt =
        '''
기숙사 룸메이트 매칭 평가관으로서 기준 사용자와 후보자 각각의 궁합 점수를 매겨라.
학생 정보의 모든 항목을 빠짐없이 비교해야 한다. p는 생활패턴 점수, h는 생활습관 점수다.

${ScoringRules.criteria}
- 가중치는 기준 사용자의 중요도 순위로 정한다: $weightText (합 100%)

기준 사용자: $myInfo
후보자: ${jsonEncode(candidatesJson)}

다른 설명 없이 순수 JSON 배열만 출력. 후보자 전원을 빠짐없이:
[{"id":"후보자 id 그대로","p":93.0,"h":88.0}]
''';

    // AI에게 점수를 받고 JSON을 (프로필, 패턴, 습관) 목록으로 바꾼다
    final scored = await GeminiClient.generateJson(scorePrompt, (json) {
      // 응답 배열을 id → 항목 Map으로
      final byId = {
        // 항목마다 id를 키로
        for (final item in json as List<dynamic>) item['id'].toString(): item,
      };
      // 점수를 받은 후보만 모은다
      final list = [
        // 후보마다
        for (final r in filtered)
          // 응답에 그 후보가 있으면
          if (byId[r.studentId] case final info?)
            // (프로필, 생활패턴 점수, 생활습관 점수) 묶음
            (
              // 후보 프로필
              profile: r,
              // 생활패턴 점수 (40~100으로 자름)
              pattern: ScoringRules.clamp(info['p'] as num),
              // 생활습관 점수 (40~100으로 자름)
              habit: ScoringRules.clamp(info['h'] as num),
            ),
      ];
      // 하나도 못 받았으면 형식 오류로 보고 다른 모델로 다시 시도하게 한다
      if (list.isEmpty) throw const FormatException('점수가 비어 있음');
      // 결과 목록
      return list;
      // 최대 60초 기다린다
    }, timeout: const Duration(seconds: 60));

    // 종합 점수 = 생활패턴 70% + 생활습관 30% (점수 자체는 모두 AI가 매긴 값)
    double total(({Roommate profile, double pattern, double habit}) s) =>
        // 공통 계산식
        ScoringRules.total(s.pattern, s.habit);
    // 종합 점수가 높은 순으로 정렬
    scored.sort((a, b) => total(b).compareTo(total(a)));
    // 위에서 5명
    final top = scored.take(5).toList();

    // 2단계: 화면에 보이는 TOP 5만 추천 이유와 주의사항을 받는다
    final topJson = [
      // TOP 5마다
      for (final s in top)
        // 후보 정보 + 점수
        {
          // 그 후보의 AI용 정보
          ...candidatesJson.firstWhere((c) => c['id'] == s.profile.studentId),
          // 생활패턴 점수
          'pattern_score': s.pattern,
          // 생활습관 점수
          'habit_score': s.habit,
          // 종합 점수
          'total_score': total(s),
        },
    ];
    // 이유를 묻는 프롬프트 (안쪽에는 주석을 달지 않는다)
    final reasonPrompt =
        '''
기숙사 룸메이트 추천 결과의 설명을 써라. 아래 후보 5명은 AI가 이미 점수를 매겼다(pattern_score 생활패턴, habit_score 생활습관, total_score 종합).
- reason: 점수의 근거가 되는 핵심 2문장. 기준 사용자가 중요하게 여기는 항목(가중치: $weightText)을 우선 언급
- warnings: 잠귀 예민 O인데 상대 코골이 O이거나 생활 차이가 큰 경우 주의사항 1줄(없으면 [])

기준 사용자: $myInfo
후보자: ${jsonEncode(topJson)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"id":"후보자 id 그대로","reason":"핵심 평가 2문장","warnings":[]}]
''';

    // AI에게 이유를 받고 최종 추천 결과를 만든다
    return GeminiClient.generateJson(reasonPrompt, (json) {
      // 응답 배열을 id → 항목 Map으로
      final byId = {
        // 항목마다 id를 키로
        for (final item in json as List<dynamic>) item['id'].toString(): item,
      };
      // 최종 결과
      return AiMatchResponse(
        // 내 체류 표시
        myStayLabel: myStay,
        // 추천 목록
        recommendations: [
          // TOP 5마다
          for (final s in top)
            // 추천 한 건
            AiRecommendation(
              // 후보 프로필
              profile: s.profile,
              // 종합 점수
              totalScore: total(s),
              // 생활패턴 점수
              patternScore: s.pattern,
              // 생활습관 점수
              habitScore: s.habit,
              // 이유 (없으면 빈 글자)
              reason: byId[s.profile.studentId]?['reason']?.toString() ?? '',
              // 주의사항 목록
              warnings: [
                // 응답의 warnings 배열 항목마다 (없으면 빈 배열)
                for (final w
                    in (byId[s.profile.studentId]?['warnings'] as List?) ??
                        const [])
                  // 빈 글자가 아닌 것만
                  if (w.toString().isNotEmpty) w.toString(),
              ],
            ),
        ],
      );
    });
  }
}
