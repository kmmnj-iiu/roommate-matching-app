/// AI가 GPS 기록을 보고 판단한 한 학생의 기숙사 체류 결과
class StayAnalysis {
  final double ratio; // 08~24시 중 기숙사에 있던 비율(%)
  final String level; // 거의 없음 / 중간 / 많음
  final String summary; // 체류 패턴 한 문장

  StayAnalysis({
    required this.ratio,
    required this.level,
    required this.summary,
  });

  Map<String, dynamic> toJson() => {
    'ratio': ratio,
    'level': level,
    'summary': summary,
  };

  factory StayAnalysis.fromJson(Map<String, dynamic> j) => StayAnalysis(
    ratio: (j['ratio'] as num).toDouble(),
    level: j['level'].toString(),
    summary: j['summary']?.toString() ?? '',
  );
}
