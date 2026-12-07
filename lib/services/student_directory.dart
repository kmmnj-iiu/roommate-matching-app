// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 생활 프로필 등록 여부 확인(isRegistered)을 위해 가져온다
import 'package:dorm_mate/models/student_models.dart';
// GPS 체류 분석 결과를 붙이기 위해 가져온다
import 'package:dorm_mate/services/dorm_stay_service.dart';
// Firestore 경로 모음을 가져온다
import 'package:dorm_mate/services/firestore_refs.dart';

/// users 문서 하나에서 읽은 학생: 문서 id, 문서 내용, 프로필
typedef StudentDoc = ({
  String uid,
  Map<String, dynamic> data,
  Roommate profile,
});

/// 학생 명단 읽기: 학생 추천 후보와 관리자 현황이 같은 규칙으로 학생을 읽도록 한 곳에 모은다
abstract final class StudentDirectory {
  /// 문서 내용 → 프로필. 생활 프로필을 아직 등록하지 않았거나 학번·실명이 없으면 null
  static Roommate? profileOf(Map<String, dynamic> data) {
    // 생활 프로필을 등록하지 않은 학생(예: 첫 등록 전)은 빠진다
    if (!RegisteredUserProfile.isRegistered(data)) return null;
    // 프로필로 바꿔 본다
    try {
      // 문서 → Roommate
      final profile = Roommate.fromJson(data);
      // 학번과 실명이 있어야 학생으로 본다
      return (profile.studentId.isEmpty || profile.name.isEmpty)
          // 없으면 빠진다
          ? null
          // 있으면 프로필
          : profile;
    } catch (_) {
      // 값 형식이 잘못된 문서(예전 익명 사용자 등)는 빠진다
      return null;
    }
  }

  /// 생활 프로필을 등록한 학생 전체와 확정된 학번들.
  /// 같은 학번 문서가 여럿이면 처음 것만 쓰고, 이미 분석해 둔 GPS 체류 결과를 붙인다 (AI는 부르지 않음).
  static Future<({List<StudentDoc> students, Set<String> matchedIds})>
  loadAll() async {
    // users 전체 문서
    final usersSnap = await FirestoreRefs.users.get();
    // 학번 → 학생 (같은 학번이 여러 번 있으면 처음 것만)
    final byId = <String, StudentDoc>{};
    // 문서마다
    for (final doc in usersSnap.docs) {
      // 이 문서의 프로필
      final profile = profileOf(doc.data());
      // 학생이 아니면 건너뛴다
      if (profile == null) continue;
      // 처음 나온 학번만 넣는다
      byId.putIfAbsent(
        // 학번
        profile.studentId,
        // 문서 id, 내용, 프로필
        () => (uid: doc.id, data: doc.data(), profile: profile),
      );
    }

    // 학생 목록
    final raw = byId.values.toList();
    // 저장된 체류 분석 결과를 붙인 프로필들 (같은 순서)
    final withStay = await DormStayService.withCachedStay([
      // 학생마다 프로필
      for (final s in raw) s.profile,
    ]);
    // 확정된 학번들 (matches 문서 id)
    final matchedIds = (await FirestoreRefs.matches.get()).docs
        // 문서 id
        .map((d) => d.id)
        // 집합으로
        .toSet();

    // 결과
    return (
      // 프로필을 체류 결과가 붙은 것으로 바꾼 학생들
      students: [
        // 같은 순서로
        for (var i = 0; i < raw.length; i++)
          // 문서 id와 내용은 그대로, 프로필만 교체
          (uid: raw[i].uid, data: raw[i].data, profile: withStay[i]),
      ],
      // 확정된 학번들
      matchedIds: matchedIds,
    );
  }
}
