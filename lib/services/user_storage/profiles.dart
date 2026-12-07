part of '../user_storage_service.dart';

/// 내 계정·생활 프로필, 신청 기간, 매칭 방식, 다른 학생 프로필 조회
abstract final class _Profiles {
  // 내 계정 정보 (학교 명단: 학번·실명·닉네임). 명단에 없으면 null
  static Future<StudentAccount?> getMyAccount() async {
    if (!_Auth.isSignedIn) return null;
    final data = (await _users.doc(_requireUid()).get()).data();
    if (data == null) return null;
    return StudentAccount(
      studentId: _requireStudentId(),
      name: data['name']?.toString() ?? '',
      nickname: data['nickname']?.toString() ?? '',
    );
  }

  // 내 생활 프로필 불러오기 (로그인 전이거나 아직 등록하지 않았으면 null)
  static Future<RegisteredUserProfile?> getMyProfile() async {
    if (!_Auth.isSignedIn) return null;
    final uid = _requireUid();
    final doc = await _users.doc(uid).get();
    if (doc.data() == null ||
        !RegisteredUserProfile.isRegistered(doc.data()!)) {
      return null;
    }
    try {
      final profile = RegisteredUserProfile.fromJson(doc.data()!);
      // 학번은 항상 로그인 계정 기준으로 맞춘다
      return profile.studentId == _Auth.currentStudentId
          ? profile
          : RegisteredUserProfile.fromJson({
              ...doc.data()!,
              'student_id': _Auth.currentStudentId,
            });
    } catch (_) {
      return null;
    }
  }

  // 내 생활 프로필 저장하기 (merge: 학교 명단 정보·닉네임 같은 다른 필드는 유지).
  // 실명·닉네임은 여기서 쓰지 않는다. 저장된 결과(실명·닉네임 포함)를 돌려준다.
  static Future<RegisteredUserProfile> saveMyProfile(
    RegisteredUserProfile profile,
  ) async {
    final uid = _requireUid();
    final data = profile.toJson()
      ..remove('name')
      ..remove('nickname')
      ..['student_id'] =
          _requireStudentId() // 학번은 화면 입력값이 아니라 계정에서 가져옴
      ..['uid'] = uid
      ..['updatedAt'] = FieldValue.serverTimestamp()
      // 예전 버전에서 학생이 입력하던 체류 시간 (지금은 GPS 분석으로 대체)
      ..['stay_in_dorm'] = FieldValue.delete();
    await _users.doc(uid).set(data, SetOptions(merge: true));
    return (await getMyProfile())!;
  }

  // 신청 기간 불러오기. 문서나 deadline 필드가 없으면 마감일 미정(신청 가능)
  static Future<ApplicationPeriod> getApplicationPeriod() async {
    _requireUid();
    final data = (await _applicationSettings.get()).data();
    final deadline = data?['deadline'];
    return ApplicationPeriod(
      deadline: deadline is Timestamp ? deadline.toDate() : null,
    );
  }

  // 신청 기간이 끝났으면 예외를 던진다 (추천·신청·수락·확정·매칭 방식 변경 차단용)
  static Future<void> ensureApplicationOpen() async {
    final period = await getApplicationPeriod();
    if (!period.isOpen) {
      throw Exception('신청 기간이 끝났어요.');
    }
  }

  // 내가 고른 매칭 방식 (기본값: 자동 매칭)
  static Future<String> getMatchingPreference() async {
    final uid = _requireUid();
    final data = (await _users.doc(uid).get()).data();
    return MatchingPreference.normalize(data?['matching_preference']);
  }

  // 매칭 방식 변경 (확정 후나 마감 후에는 바꿀 수 없음)
  static Future<void> setMatchingPreference(String preference) async {
    final uid = _requireUid();
    await _Matches.ensureNotMatched();
    await ensureApplicationOpen();
    await _users.doc(uid).set({
      'matching_preference': MatchingPreference.normalize(preference),
      'preferenceUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // 학번으로 프로필을 등록한 학생 한 명 찾기 (없으면 null)
  static Future<Roommate?> findStudentById(String studentId) async {
    _requireUid();
    final snap = await _users
        .where('student_id', isEqualTo: studentId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    try {
      return Roommate.fromJson(snap.docs.first.data());
    } catch (_) {
      return null; // 필드가 빠진 문서
    }
  }

  // 주어진 학번들의 프로필만 불러온다 (신청 현황처럼 몇 명만 필요할 때 전체 학생을 읽지 않도록).
  // 이미 분석해 둔 GPS 체류 결과도 붙인다. 프로필이 없는 학번은 결과에 없다.
  static Future<Map<String, Roommate>> loadProfilesByIds(
    Iterable<String> studentIds,
  ) async {
    _requireUid();
    final snaps = await Future.wait([
      for (final chunk in _chunks(studentIds))
        _users.where('student_id', whereIn: chunk).get(),
    ]);
    final profiles = <Roommate>[];
    for (final snap in snaps) {
      for (final doc in snap.docs) {
        try {
          profiles.add(Roommate.fromJson(doc.data()));
        } catch (_) {
          // 필드가 빠진 문서는 건너뜀
        }
      }
    }
    final withStay = await DormStayService.withCachedStay(profiles);
    return {for (final r in withStay) r.studentId: r};
  }

  // 룸메이트 후보 불러오기: Firestore에 가입한 학생 전부 (학번 기준 중복 제거, 확정된 사람은 제외)
  static Future<List<Roommate>> loadAllCandidates() async {
    _requireUid();

    final snap = await _users.get();
    final byId = <String, Roommate>{}; // 같은 학번이 여러 번 있으면 처음 것만
    for (final doc in snap.docs) {
      final Roommate candidate;
      try {
        candidate = Roommate.fromJson(doc.data());
      } catch (_) {
        continue; // 학번 등 필드가 빠진 문서(예전 익명 사용자 포함)는 건너뜀
      }
      if (candidate.studentId.isNotEmpty && candidate.name.isNotEmpty) {
        byId.putIfAbsent(candidate.studentId, () => candidate);
      }
    }

    // 이미 AI가 분석해 둔 GPS 기숙사 체류 결과를 붙인다 (여기서는 AI를 새로 부르지 않음)
    final withStay = await DormStayService.withCachedStay(byId.values.toList());

    final matchedIds = (await _matches.get()).docs.map((d) => d.id).toSet();
    return withStay.where((r) => !matchedIds.contains(r.studentId)).toList();
  }
}
