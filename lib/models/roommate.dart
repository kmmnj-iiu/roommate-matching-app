
class Roommate {
  /// 샘플(시드) 학생의 학번 접두사. 실제 학번은 숫자만 허용하므로 겹치지 않는다.
  /// STU_: GPS 가상 데이터(dorm_geofence_101_60students_2026_1sem.csv)의 학생 60명
  /// seed-: 예전 샘플 학번 (예전 테스트 배정 기록을 지울 때 쓰려고 남겨 둠)
  static const seedIdPrefixes = ['STU_', 'seed-'];

  static bool isSampleId(String id) => seedIdPrefixes.any(id.startsWith);

  /// 운영 중인 기숙사 동. 지금은 101동 하나뿐이다 (샘플 학생·GPS 데이터 모두 101동).
  /// 동을 늘리려면 여기에 추가하면 프로필 화면에 선택지가 생긴다.
  static const dorms = ['101동'];

  /// 저장된 동 값이 운영 중인 동이 아니면 (예전에 102동 등을 고른 경우) 첫 번째 동으로 맞춘다
  static String normalizeDorm(Object? value) {
    final s = value?.toString();
    return dorms.contains(s) ? s! : dorms.first;
  }

  final String studentId; // 학번 (고유 ID: 신청·쪽지·확정 모두 이 값으로 연결)
  final String name; // 화면 표시용 이름

  // 1순위 (필수 일치 필터)
  final String dorm; // 기숙사 동 (Roommate.dorms 중 하나, 지금은 101동)
  final String smoking; // O, X

  // 2순위 (수면 및 기숙사 거주 리듬)
  final String sleep; // 취침 시간
  final String wake; // 기상 시간
  final String firstClass; // 첫 수업 시간 (시간표 기준)
  // 기숙사 체류 수준 (거의 없음/중간/많음). 학생이 입력하지 않고,
  // 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 결과를 담은 복사본(withStay)으로 채운다
  final String stayInDorm;
  final double? stayRatio; // 08~24시 중 기숙사에 있던 비율(%), AI 분석 결과
  final String staySummary; // AI가 요약한 체류 패턴 한 문장

  // 3순위 (6가지 세부 생활 습관)
  final int drinkingPerWeek; // 주당 음주 빈도
  final int cleaningPerWeek; // 주당 청소 빈도
  final String eatInRoom; // 방 안 식사 (O, X, 상관없음)
  final String callInRoom; // 방 안 통화 (O, X, 상관없음)
  final String lightSleeper; // 잠귀 예민도 (O, X)
  final String snoring; // 코골이 여부 (O, X)

  static const unanalyzedStay = 'GPS 분석 전';
  static const noGpsStay = 'GPS 데이터 없음';

  /// 좁은 칸에 쓰는 짧은 체류 표기 ('GPS 데이터 없음' → '기록 없음', 'GPS 분석 전' → '분석 전')
  static String shortStay(String label) => switch (label) {
    noGpsStay => '기록 없음',
    unanalyzedStay => '분석 전',
    _ => label,
  };

  /// 화면·프롬프트용 체류 표시: '많음 (62%)'
  String get stayLabel =>
      stayRatio == null ? stayInDorm : '$stayInDorm (${stayRatio!.round()}%)';

  /// assets/roommates.json 의 샘플 학생인지 (테스트 모드에서만 후보에 나옴)
  bool get isSample => isSampleId(studentId);

  Roommate({
    required this.studentId,
    required this.name,
    required this.dorm,
    required this.smoking,
    required this.sleep,
    required this.wake,
    required this.firstClass,
    this.stayInDorm = unanalyzedStay,
    this.stayRatio,
    this.staySummary = '',
    required this.drinkingPerWeek,
    required this.cleaningPerWeek,
    required this.eatInRoom,
    required this.callInRoom,
    required this.lightSleeper,
    required this.snoring,
  });

  /// 기숙사 체류 분석 결과를 담은 복사본. Roommate 자체는 바꾸지 않는다
  Roommate withStay({
    required String level,
    double? ratio,
    String summary = '',
  }) => Roommate(
    studentId: studentId,
    name: name,
    dorm: dorm,
    smoking: smoking,
    sleep: sleep,
    wake: wake,
    firstClass: firstClass,
    stayInDorm: level,
    stayRatio: ratio,
    staySummary: summary,
    drinkingPerWeek: drinkingPerWeek,
    cleaningPerWeek: cleaningPerWeek,
    eatInRoom: eatInRoom,
    callInRoom: callInRoom,
    lightSleeper: lightSleeper,
    snoring: snoring,
  );

  factory Roommate.fromJson(Map<String, dynamic> json) {
    return Roommate(
      studentId: json['student_id'],
      name: json['name'],
      dorm: normalizeDorm(json['dorm']),
      smoking: json['smoking'],
      sleep: json['sleep'],
      wake: json['wake'],
      firstClass: json['first_class'],
      // 예전에 학생이 직접 입력한 stay_in_dorm 값은 쓰지 않는다 (GPS 분석으로 채움)
      stayInDorm: unanalyzedStay,
      drinkingPerWeek: json['drinking_per_week'],
      cleaningPerWeek: json['cleaning_per_week'],
      eatInRoom: json['eat_in_room'],
      callInRoom: json['call_in_room'],
      lightSleeper: json['light_sleeper'],
      snoring: json['snoring'],
    );
  }
}
