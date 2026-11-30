// lib/teacher/teacher_matching_logic.dart

class StudentProfile {
  final String id;
  final String name;
  final int sleepTime; // 예: 취침 시간 (23시 = 23)
  final int wakeTime;  // 예: 기상 시간 (7시 = 7)
  final String smoking; // '흡연', '비흡연'

  StudentProfile({
    required this.id,
    required this.name,
    required this.sleepTime,
    required this.wakeTime,
    required this.smoking,
  });
}

class MatchPair {
  final StudentProfile student1;
  final StudentProfile student2;
  final int compatibilityScore;

  MatchPair(this.student1, this.student2, this.compatibilityScore);
}

class TeacherMatchingLogic {
  // 미신청자 목록을 받아 최적의 짝을 찾아주는 함수
  static List<MatchPair> generateOptimalMatches(List<StudentProfile> unassignedStudents) {
    List<MatchPair> results = [];
    List<StudentProfile> pool = List.from(unassignedStudents);

    while (pool.length >= 2) {
      StudentProfile p1 = pool.removeAt(0);
      StudentProfile? bestPartner;
      int bestScore = -1;
      int bestIndex = -1;

      for (int i = 0; i < pool.length; i++) {
        StudentProfile p2 = pool[i];
        // 함수 호출 시 인자 2개만 정확히 전달하도록 수정
        int score = calculateCompatibility(p1, p2);

        if (score > bestScore) {
          bestScore = score;
          bestPartner = p2;
          bestIndex = i;
        }
      }

      if (bestPartner != null) {
        pool.removeAt(bestIndex);
        results.add(MatchPair(p1, bestPartner, bestScore));
      }
    }

    return results;
  }

  // 궁합 점수 계산 로직 (수면 패턴, 흡연 여부 일치 등)
  // 불필요한 'String,' 파라미터를 제거하여 에러 해결
  static int calculateCompatibility(StudentProfile s1, StudentProfile s2) {
    int score = 100;

    // 흡연 여부가 다르면 감점 (-50점)
    if (s1.smoking != s2.smoking) {
      score -= 50;
    }

    // 취침 시간 차이만큼 감점 (시간당 -10점)
    int sleepDiff = (s1.sleepTime - s2.sleepTime).abs();
    score -= (sleepDiff * 10);

    return score < 0 ? 0 : score;
  }
}