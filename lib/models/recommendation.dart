// 추천 후보의 생활 프로필(Roommate)을 쓰기 위해 가져온다
import 'package:dorm_mate/models/roommate.dart';

/// AI가 추천한 후보 한 명 (점수는 모두 AI가 매긴 값, 종합은 생활패턴 70% + 생활습관 30%)
class AiRecommendation {
  // 추천된 학생의 생활 프로필
  final Roommate profile;
  // 종합 궁합 점수 (앱이 70/30으로 다시 계산한 값)
  final double totalScore;
  // 생활패턴 점수 (AI가 매긴 값)
  final double patternScore;
  // 생활습관 점수 (AI가 매긴 값)
  final double habitScore;
  // AI가 쓴 추천 이유
  final String reason;
  // AI가 쓴 주의할 점 목록
  final List<String> warnings;

  // 모든 값을 받아 추천 한 건을 만든다
  AiRecommendation({
    // 후보 프로필
    required this.profile,
    // 종합 점수
    required this.totalScore,
    // 생활패턴 점수
    required this.patternScore,
    // 생활습관 점수
    required this.habitScore,
    // 추천 이유
    required this.reason,
    // 주의할 점
    required this.warnings,
  });
}

// AI 추천 요청 한 번의 결과 전체 (TOP5 목록 + 내 체류 정보)
class AiMatchResponse {
  // 점수 순으로 정렬된 추천 목록 (최대 5명)
  final List<AiRecommendation> recommendations;

  /// GPS 기록으로 AI가 분석한 내 기숙사 체류 (예: '중간 (42%)', 'GPS 데이터 없음')
  final String myStayLabel;

  // 추천 목록은 꼭 넣고, 내 체류는 없으면 '분석 전' 문구를 쓴다
  AiMatchResponse({
    // 추천 목록
    required this.recommendations,
    // 내 체류 글자 (기본값: 아직 분석 안 됨)
    this.myStayLabel = Roommate.unanalyzedStay,
  });
}
