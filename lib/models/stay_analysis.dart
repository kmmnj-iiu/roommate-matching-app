/// AI가 GPS 기록을 보고 판단한 한 학생의 기숙사 체류 결과
class StayAnalysis {
  // 체류 비율 숫자 (예: 42.0)
  final double ratio; // 08~24시 중 기숙사에 있던 비율(%)
  // 체류 수준 글자
  final String level; // 거의 없음 / 중간 / 많음
  // AI가 쓴 한 줄 설명
  final String summary; // 체류 패턴 한 문장

  // 세 값을 모두 받아 만드는 생성자
  StayAnalysis({
    // 체류 비율은 꼭 넣어야 한다
    required this.ratio,
    // 체류 수준도 꼭 넣어야 한다
    required this.level,
    // 한 줄 설명도 꼭 넣어야 한다
    required this.summary,
  });

  // Firestore에 저장할 때 쓰는 Map으로 바꾼다
  Map<String, dynamic> toJson() => {
    // 비율 저장
    'ratio': ratio,
    // 수준 저장
    'level': level,
    // 설명 저장
    'summary': summary,
  };

  // Firestore에서 읽은 Map을 StayAnalysis로 되돌린다
  factory StayAnalysis.fromJson(Map<String, dynamic> j) => StayAnalysis(
    // 숫자는 int로 저장됐을 수도 있어서 num으로 받아 double로 바꾼다
    ratio: (j['ratio'] as num).toDouble(),
    // 수준은 글자로 바꿔서 쓴다
    level: j['level'].toString(),
    // 설명이 없으면 빈 글자로 둔다
    summary: j['summary']?.toString() ?? '',
  );
}
