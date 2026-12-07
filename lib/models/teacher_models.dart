import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';

/// 선생님 화면에서 다루는 학생 한 명 (프로필 + 매칭 방식 + 습관 우선순위)
class TeacherStudent {
  /// 우선순위를 등록하지 않은 학생에게 쓰는 기본 순서
  static const defaultPriorities = habitItems;

  final Roommate profile;
  final String preference; // MatchingPreference.choose / auto
  final List<String> priorities; // 생활습관 중요도 순서 (앞일수록 중요)
  final String? uid; // users 문서 id

  TeacherStudent({
    required this.profile,
    required this.preference,
    this.priorities = defaultPriorities,
    this.uid,
  });

  /// 프로필만 바꾼 복사본 (체류 분석 결과를 붙일 때)
  TeacherStudent withProfile(Roommate p) => TeacherStudent(
    profile: p,
    preference: preference,
    priorities: priorities,
    uid: uid,
  );

  String get id => profile.studentId;
  String get name => profile.name;
  bool get wantsAuto => preference == MatchingPreference.auto;

  /// 같은 방 배정이 가능한 그룹 (동 + 흡연 여부)
  String get groupKey =>
      '${profile.dorm} · ${profile.smoking == 'O' ? '흡연' : '비흡연'}';

  /// AI 프롬프트에 넣을 학생 정보 (모든 항목)
  Map<String, dynamic> toAiJson() => {
    ...profile.toAiJson(),
    'priorities': priorities,
  };
}

/// 대시보드 요약 정보
class TeacherOverview {
  final int totalCount; // 프로필을 등록한 전체 학생
  final int matchedCount; // 이미 확정된 학생
  final List<TeacherStudent> unmatched; // 아직 룸메이트가 없는 학생 (배정 대상)
  final ApplicationPeriod period;

  TeacherOverview({
    required this.totalCount,
    required this.matchedCount,
    required this.unmatched,
    required this.period,
  });

  int get autoCount => unmatched.where((s) => s.wantsAuto).length;
  int get notAppliedCount => unmatched.length - autoCount;

  /// 그룹(동 · 흡연)별 배정 대상, 그룹 이름순
  Map<String, List<TeacherStudent>> get groups {
    final map = <String, List<TeacherStudent>>{};
    for (final s in unmatched) {
      map.putIfAbsent(s.groupKey, () => []).add(s);
    }
    final keys = map.keys.toList()..sort();
    return {for (final k in keys) k: map[k]!};
  }
}

/// AI가 제안한 한 쌍
class TeacherPair {
  final TeacherStudent a;
  final TeacherStudent b;
  final double score; // 40~100 (생활패턴 70% + 생활습관 30%)
  final double patternScore; // 생활패턴 점수 (취침·기상·첫 수업·체류)
  final double habitScore; // 생활습관 점수 (6가지 습관 + 우선순위)
  final String reason;
  final String? warning; // 흡연 여부가 다른 쌍 등 주의사항
  bool selected = true; // 확정할 쌍으로 선택됐는지 (화면에서 해제 가능)

  TeacherPair({
    required this.a,
    required this.b,
    required this.score,
    required this.patternScore,
    required this.habitScore,
    required this.reason,
    this.warning,
  });
}

/// 그룹 하나의 매칭 결과
class TeacherGroupResult {
  final String groupKey;
  final List<TeacherPair> pairs;

  TeacherGroupResult({required this.groupKey, required this.pairs});
}

/// 일괄 매칭 전체 결과
class TeacherMatchResult {
  final List<TeacherGroupResult> groups;
  final List<TeacherPair> crossGroupPairs; // 같은 동, 흡연 여부가 다른 남은 학생끼리
  final List<TeacherStudent> leftovers; // 짝을 찾지 못한 학생

  TeacherMatchResult({
    required this.groups,
    required this.crossGroupPairs,
    required this.leftovers,
  });

  List<TeacherPair> get allPairs => [
    for (final g in groups) ...g.pairs,
    ...crossGroupPairs,
  ];
}

/// 확정 저장 결과
class TeacherConfirmSummary {
  final int saved;
  final List<String> skipped; // 이미 다른 사람과 확정되어 건너뛴 쌍

  TeacherConfirmSummary({required this.saved, required this.skipped});
}
