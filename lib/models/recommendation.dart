import 'package:dorm_mate/models/roommate.dart';

/// AI가 추천한 후보 한 명 (점수는 모두 AI가 매긴 값, 종합은 생활패턴 70% + 생활습관 30%)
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
  final List<AiRecommendation> recommendations;

  /// GPS 기록으로 AI가 분석한 내 기숙사 체류 (예: '중간 (42%)', 'GPS 데이터 없음')
  final String myStayLabel;

  AiMatchResponse({
    required this.recommendations,
    this.myStayLabel = Roommate.unanalyzedStay,
  });
}
