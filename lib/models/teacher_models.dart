// 생활습관 항목 기본 순서(habitItems)를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 학생 생활 프로필 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 매칭 방식, 신청 기간 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';

/// 선생님 화면에서 다루는 학생 한 명 (프로필 + 매칭 방식 + 습관 우선순위)
class TeacherStudent {
  /// 우선순위를 등록하지 않은 학생에게 쓰는 기본 순서
  static const defaultPriorities = habitItems;

  // 생활 프로필
  final Roommate profile;
  // 매칭 방식
  final String preference; // MatchingPreference.choose / auto
  // 습관 중요도 순서
  final List<String> priorities; // 생활습관 중요도 순서 (앞일수록 중요)
  // Firestore 문서 id
  final String? uid; // users 문서 id

  // 생성자
  TeacherStudent({
    // 프로필
    required this.profile,
    // 매칭 방식
    required this.preference,
    // 중요도 순서 (없으면 기본 순서)
    this.priorities = defaultPriorities,
    // 문서 id
    this.uid,
  });

  /// 프로필만 바꾼 복사본 (체류 분석 결과를 붙일 때)
  TeacherStudent withProfile(Roommate p) => TeacherStudent(
    // 새 프로필
    profile: p,
    // 나머지는 그대로
    preference: preference,
    // 그대로
    priorities: priorities,
    // 그대로
    uid: uid,
  );

  // 학번
  String get id => profile.studentId;
  // 실명
  String get name => profile.name;
  // 자동 매칭을 원하는지
  bool get wantsAuto => preference == MatchingPreference.auto;

  /// 같은 방 배정이 가능한 그룹 (동 + 흡연 여부)
  String get groupKey =>
      // 예: '101동 · 비흡연'
      '${profile.dorm} · ${profile.smoking == 'O' ? '흡연' : '비흡연'}';

  /// AI 프롬프트에 넣을 학생 정보 (모든 항목)
  Map<String, dynamic> toAiJson() => {
    // 생활 정보 전부
    ...profile.toAiJson(),
    // 습관 중요도 순서
    'priorities': priorities,
  };
}

/// 대시보드 요약 정보
class TeacherOverview {
  // 전체 학생 수
  final int totalCount; // 프로필을 등록한 전체 학생
  // 확정된 학생 수
  final int matchedCount; // 이미 확정된 학생
  // 배정 대상 학생들
  final List<TeacherStudent> unmatched; // 아직 룸메이트가 없는 학생 (배정 대상)
  // 신청 기간 (마감일)
  final ApplicationPeriod period;

  // 생성자
  TeacherOverview({
    // 전체 수
    required this.totalCount,
    // 확정 수
    required this.matchedCount,
    // 배정 대상
    required this.unmatched,
    // 신청 기간
    required this.period,
  });

  // 배정 대상 중 자동 매칭을 원한 학생 수
  int get autoCount => unmatched.where((s) => s.wantsAuto).length;
  // 배정 대상 중 직접 고르겠다고 했지만 아직 짝이 없는 학생 수
  int get notAppliedCount => unmatched.length - autoCount;

  /// 그룹(동 · 흡연)별 배정 대상, 그룹 이름순
  Map<String, List<TeacherStudent>> get groups {
    // 그룹 이름 → 학생 목록
    final map = <String, List<TeacherStudent>>{};
    // 배정 대상 학생마다
    for (final s in unmatched) {
      // 그 학생 그룹의 목록에 넣는다 (없으면 새로 만든다)
      map.putIfAbsent(s.groupKey, () => []).add(s);
    }
    // 그룹 이름을 가나다순으로
    final keys = map.keys.toList()..sort();
    // 정렬된 순서로 새 Map을 만든다
    return {for (final k in keys) k: map[k]!};
  }
}

/// AI가 제안한 한 쌍
class TeacherPair {
  // 첫 번째 학생
  final TeacherStudent a;
  // 두 번째 학생
  final TeacherStudent b;
  // 종합 점수
  final double score; // 40~100 (생활패턴 70% + 생활습관 30%)
  // 생활패턴 점수
  final double patternScore; // 생활패턴 점수 (취침·기상·첫 수업·체류)
  // 생활습관 점수
  final double habitScore; // 생활습관 점수 (6가지 습관 + 우선순위)
  // AI가 쓴 이유
  final String reason;
  // 주의사항
  final String? warning; // 흡연 여부가 다른 쌍 등 주의사항
  // 확정할지 체크 상태 (화면에서 바뀐다)
  bool selected = true; // 확정할 쌍으로 선택됐는지 (화면에서 해제 가능)

  // 생성자
  TeacherPair({
    // 학생 a
    required this.a,
    // 학생 b
    required this.b,
    // 종합 점수
    required this.score,
    // 생활패턴 점수
    required this.patternScore,
    // 생활습관 점수
    required this.habitScore,
    // 이유
    required this.reason,
    // 주의사항 (없을 수 있음)
    this.warning,
  });
}

/// 그룹 하나의 매칭 결과
class TeacherGroupResult {
  // 그룹 이름 (동 · 흡연)
  final String groupKey;
  // 그 그룹에서 만든 쌍들
  final List<TeacherPair> pairs;

  // 생성자
  TeacherGroupResult({required this.groupKey, required this.pairs});
}

/// 일괄 매칭 전체 결과
class TeacherMatchResult {
  // 그룹별 결과
  final List<TeacherGroupResult> groups;
  // 그룹을 넘어선 쌍들
  final List<TeacherPair> crossGroupPairs; // 같은 동, 흡연 여부가 다른 남은 학생끼리
  // 남은 학생들
  final List<TeacherStudent> leftovers; // 짝을 찾지 못한 학생

  // 생성자
  TeacherMatchResult({
    // 그룹별 결과
    required this.groups,
    // 그룹 간 쌍
    required this.crossGroupPairs,
    // 남은 학생
    required this.leftovers,
  });

  // 모든 쌍을 한 목록으로
  List<TeacherPair> get allPairs => [
    // 그룹마다 그 쌍들을 펼쳐 넣고
    for (final g in groups) ...g.pairs,
    // 그룹 간 쌍도 넣는다
    ...crossGroupPairs,
  ];
}

/// 확정 저장 결과
class TeacherConfirmSummary {
  // 저장한 쌍 수
  final int saved;
  // 건너뛴 쌍 설명들
  final List<String> skipped; // 이미 다른 사람과 확정되어 건너뛴 쌍

  // 생성자
  TeacherConfirmSummary({required this.saved, required this.skipped});
}
