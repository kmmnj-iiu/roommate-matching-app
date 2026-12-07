/// 궁합 채점 기준. 학생 추천(ai_matching_service)과 선생님 일괄 배정(teacher_pair_scoring)이
/// 같은 기준으로 AI에게 묻고 같은 식으로 종합 점수를 내도록 한곳에 둔다.
/// 학생 정보는 `Roommate.toAiJson()`의 키(sleep, wake, first_class …)로 보낸다.
abstract final class ScoringRules {
  // 점수의 최솟값 (AI가 이보다 낮게 줘도 40점으로 올린다)
  static const minScore = 40.0;
  // 점수의 최댓값 (AI가 이보다 높게 줘도 100점으로 내린다)
  static const maxScore = 100.0;

  /// 종합 점수에서 생활패턴·생활습관이 차지하는 비율
  // 생활패턴 비율 70%
  static const patternRatio = 0.7;
  // 생활습관 비율 30%
  static const habitRatio = 0.3;

  /// AI가 준 점수를 40~100 안으로 자른다
  static double clamp(num score) => score.toDouble().clamp(minScore, maxScore);

  /// 종합 점수 = 생활패턴 70% + 생활습관 30% (소수점 1자리). AI의 덧셈 실수를 막으려고 앱이 다시 계산한다
  static double total(double pattern, double habit) =>
      // 가중합에 10을 곱해 반올림하고 다시 10으로 나눠 소수점 1자리로 만든다
      ((pattern * patternRatio + habit * habitRatio) * 10).roundToDouble() / 10;

  /// AI에게 주는 채점 기준 (생활패턴 점수, 생활습관 점수). 가중치 설명은 부르는 쪽이 덧붙인다
  // (아래 문자열은 AI 프롬프트에 그대로 들어가므로 안쪽에는 주석을 달지 않는다)
  static const criteria = '''
[생활패턴 점수 40~100]
- 취침 시간(sleep)과 기상 시간(wake)의 차이. 자정을 넘긴 취침은 전날 밤의 연장으로 본다(23:30과 00:30은 1시간 차이)
- 요일별 첫 수업 시간(first_class): 같은 요일에 한 명만 일찍 일어나야 하면 상대의 수면을 방해할 수 있다. 요일마다 비교한다
- 기숙사 체류(stay, stay_pattern): 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 08~24시 기숙사 체류 수준(비율)과 패턴. 체류 비율이 비슷할수록 좋다. 한쪽이라도 'GPS 데이터 없음'이면 이 항목은 비교하지 않는다

[생활습관 점수 40~100]
- 음주 빈도(drink_per_week), 청소 빈도(clean_per_week): 주당 횟수 차이
- 방 안 식사(eat_in_room), 방 안 통화(call_in_room): O/X/상관없음. '상관없음'은 감점하지 않는다
- 잠귀 예민(light_sleeper)과 코골이(snoring): 한 명이 잠귀 예민 O이고 상대가 코골이 O이면 크게 감점
- 위 6항목을 각각 40~100점으로 매긴 뒤, 주어진 중요도 가중치(%)로 가중평균한 값이 생활습관 점수다''';
}
