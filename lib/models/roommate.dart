// 학생 한 명의 생활 프로필 (추천·배정·화면 표시에 모두 쓰는 기본 모델, 값은 바뀌지 않는다)
class Roommate {
  /// 운영 중인 기숙사 동 (프로필 화면의 드롭다운 순서). 첫 번째(101동)가 기본값이고,
  /// 시연 학생·GPS 데이터는 모두 101동이다.
  static const dorms = [
    // 100번대 동 6개 (줄 끝 //는 포맷터가 한 줄로 합치지 않게 하는 표시)
    '101동', '102동', '103동', '104동', '105동', '106동', //
    // 200번대 동 5개
    '201동', '202동', '203동', '204동', '205동',
  ];

  /// 저장된 동 값이 목록에 없으면 첫 번째 동(101동)으로 맞춘다
  static String normalizeDorm(Object? value) {
    // 글자로 바꾼 값 (없으면 null)
    final s = value?.toString();
    // 목록에 있으면 그대로, 없으면 101동
    return dorms.contains(s) ? s! : dorms.first;
  }

  // 학번
  final String studentId; // 학번 (고유 ID: 신청·쪽지·확정 모두 이 값으로 연결)
  // 실명
  final String name; // 실명 (선생님 화면과 확정 후에만 보인다)
  // 닉네임
  final String nickname; // 학생끼리 보는 이름 (첫 로그인 때 정함)

  /// 학생 화면에서 다른 학생을 부르는 이름 (실명·학번 대신 닉네임)
  String get displayName => displayNameOf(nickname);

  // 닉네임이 비어 있으면 '닉네임 없음'으로 보여준다
  static String displayNameOf(String nickname) =>
      // 비었으면 대체 글자, 아니면 닉네임
      nickname.isEmpty ? '닉네임 없음' : nickname;

  // 1순위 (필수 일치 필터)
  // 동
  final String dorm; // 기숙사 동 (Roommate.dorms 중 하나)
  // 흡연 여부
  final String smoking; // O, X

  // 2순위 (수면 및 기숙사 거주 리듬)
  // 취침 'HH:MM'
  final String sleep; // 취침 시간
  // 기상 'HH:MM'
  final String wake; // 기상 시간
  // '월 09:00, 화 수업 없음, ...' 요약
  final String firstClass; // 첫 수업 시간 (시간표 기준)
  // 기숙사 체류 수준 (거의 없음/중간/많음). 학생이 입력하지 않고,
  // 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 결과를 담은 복사본(withStay)으로 채운다
  final String stayInDorm;
  // 체류 비율 (분석 전이면 null)
  final double? stayRatio; // 08~24시 중 기숙사에 있던 비율(%), AI 분석 결과
  // 체류 패턴 한 문장
  final String staySummary; // AI가 요약한 체류 패턴 한 문장

  // 3순위 (6가지 세부 생활 습관)
  // 음주 횟수
  final int drinkingPerWeek; // 주당 음주 빈도
  // 청소 횟수
  final int cleaningPerWeek; // 주당 청소 빈도
  // 방 안 식사
  final String eatInRoom; // 방 안 식사 (O, X, 상관없음)
  // 방 안 통화
  final String callInRoom; // 방 안 통화 (O, X, 상관없음)
  // 잠귀 예민
  final String lightSleeper; // 잠귀 예민도 (O, X)
  // 코골이
  final String snoring; // 코골이 여부 (O, X)

  // 아직 GPS 분석을 하지 않았을 때 체류 표시
  static const unanalyzedStay = 'GPS 분석 전';
  // GPS 기록이 없는 학생의 체류 표시
  static const noGpsStay = 'GPS 데이터 없음';

  /// 좁은 칸에 쓰는 짧은 체류 표기 ('GPS 데이터 없음' → '기록 없음', 'GPS 분석 전' → '분석 전')
  static String shortStay(String label) => switch (label) {
    // 기록 없음
    noGpsStay => '기록 없음',
    // 분석 전
    unanalyzedStay => '분석 전',
    // 그 밖은 그대로
    _ => label,
  };

  /// 화면·프롬프트용 체류 표시: '많음 (62%)'
  String get stayLabel =>
      // 비율이 없으면 수준만, 있으면 '수준 (반올림%)'
      stayRatio == null ? stayInDorm : '$stayInDorm (${stayRatio!.round()}%)';

  // 생성자
  Roommate({
    // 학번
    required this.studentId,
    // 실명
    required this.name,
    // 닉네임 (기본 빈 글자)
    this.nickname = '',
    // 동
    required this.dorm,
    // 흡연
    required this.smoking,
    // 취침
    required this.sleep,
    // 기상
    required this.wake,
    // 첫 수업 요약
    required this.firstClass,
    // 체류 수준 (기본: 분석 전)
    this.stayInDorm = unanalyzedStay,
    // 체류 비율
    this.stayRatio,
    // 체류 설명 (기본 빈 글자)
    this.staySummary = '',
    // 음주
    required this.drinkingPerWeek,
    // 청소
    required this.cleaningPerWeek,
    // 방 안 식사
    required this.eatInRoom,
    // 방 안 통화
    required this.callInRoom,
    // 잠귀
    required this.lightSleeper,
    // 코골이
    required this.snoring,
  });

  /// 기숙사 체류 분석 결과를 담은 복사본. Roommate 자체는 바꾸지 않는다
  Roommate withStay({
    // 체류 수준
    required String level,
    // 체류 비율
    double? ratio,
    // 체류 설명
    String summary = '',
  }) => Roommate(
    // 학번 그대로
    studentId: studentId,
    // 실명 그대로
    name: name,
    // 닉네임 그대로
    nickname: nickname,
    // 동 그대로
    dorm: dorm,
    // 흡연 그대로
    smoking: smoking,
    // 취침 그대로
    sleep: sleep,
    // 기상 그대로
    wake: wake,
    // 첫 수업 그대로
    firstClass: firstClass,
    // 새 체류 수준
    stayInDorm: level,
    // 새 체류 비율
    stayRatio: ratio,
    // 새 체류 설명
    staySummary: summary,
    // 음주 그대로
    drinkingPerWeek: drinkingPerWeek,
    // 청소 그대로
    cleaningPerWeek: cleaningPerWeek,
    // 식사 그대로
    eatInRoom: eatInRoom,
    // 통화 그대로
    callInRoom: callInRoom,
    // 잠귀 그대로
    lightSleeper: lightSleeper,
    // 코골이 그대로
    snoring: snoring,
  );

  // Firestore users 문서(Map)에서 Roommate를 만든다 (필드가 빠지면 예외)
  factory Roommate.fromJson(Map<String, dynamic> json) {
    // 각 필드를 읽어 만든다
    return Roommate(
      // 학번
      studentId: json['student_id'],
      // 실명
      name: json['name'],
      // 닉네임 (없으면 빈 글자)
      nickname: json['nickname']?.toString() ?? '',
      // 동 (목록 밖이면 101동)
      dorm: normalizeDorm(json['dorm']),
      // 흡연
      smoking: json['smoking'],
      // 취침
      sleep: json['sleep'],
      // 기상
      wake: json['wake'],
      // 첫 수업 요약
      firstClass: json['first_class'],
      // 예전에 학생이 직접 입력한 stay_in_dorm 값은 쓰지 않는다 (GPS 분석으로 채움)
      stayInDorm: unanalyzedStay,
      // 음주
      drinkingPerWeek: json['drinking_per_week'],
      // 청소
      cleaningPerWeek: json['cleaning_per_week'],
      // 방 안 식사
      eatInRoom: json['eat_in_room'],
      // 방 안 통화
      callInRoom: json['call_in_room'],
      // 잠귀
      lightSleeper: json['light_sleeper'],
      // 코골이
      snoring: json['snoring'],
    );
  }

  /// AI 채점 프롬프트에 넣을 생활 정보 (모든 항목). 키 이름은 ScoringRules.criteria와 맞춘다
  Map<String, dynamic> toAiJson() => {
    // 학번 (결과를 다시 찾을 때 쓰는 키)
    'id': studentId,
    // 취침
    'sleep': sleep,
    // 기상
    'wake': wake,
    // 요일별 첫 수업
    'first_class': firstClass,
    // 체류 표시
    'stay': stayLabel,
    // 체류 설명이 있을 때만 넣는다
    if (staySummary.isNotEmpty) 'stay_pattern': staySummary,
    // 음주
    'drink_per_week': drinkingPerWeek,
    // 청소
    'clean_per_week': cleaningPerWeek,
    // 방 안 식사
    'eat_in_room': eatInRoom,
    // 방 안 통화
    'call_in_room': callInRoom,
    // 잠귀
    'light_sleeper': lightSleeper,
    // 코골이
    'snoring': snoring,
  };
}
