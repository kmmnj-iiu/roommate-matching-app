// 이 파일은 user_storage_service.dart의 일부(part)다
part of '../user_storage_service.dart';

/// 내 계정·생활 프로필, 신청 기간, 매칭 방식, 다른 학생 프로필 조회
abstract final class _Profiles {
  // 내 계정 정보 (학교 명단: 학번·실명·닉네임). 명단에 없으면 null
  static Future<StudentAccount?> getMyAccount() async {
    // 로그인 안 했으면 없음
    if (!_Auth.isSignedIn) return null;
    // users/{내 uid} 문서 내용
    final data = (await _users.doc(_requireUid()).get()).data();
    // 문서가 없으면 명단에 없는 것
    if (data == null) return null;
    // 명단 정보를 돌려준다
    return StudentAccount(
      // 학번 (로그인 계정 기준)
      studentId: _requireStudentId(),
      // 실명
      name: data['name']?.toString() ?? '',
      // 닉네임
      nickname: data['nickname']?.toString() ?? '',
    );
  }

  // 내 생활 프로필 불러오기 (로그인 전이거나 아직 등록하지 않았으면 null)
  static Future<RegisteredUserProfile?> getMyProfile() async {
    // 로그인 안 했으면 없음
    if (!_Auth.isSignedIn) return null;
    // 내 uid
    final uid = _requireUid();
    // users/{uid} 문서
    final doc = await _users.doc(uid).get();
    // 문서가 없거나 생활 프로필을 아직 등록하지 않았으면
    if (doc.data() == null ||
        !RegisteredUserProfile.isRegistered(doc.data()!)) {
      // 없음
      return null;
    }
    // 프로필로 바꿔 본다
    try {
      // 문서 → 프로필
      final profile = RegisteredUserProfile.fromJson(doc.data()!);
      // 학번은 항상 로그인 계정 기준으로 맞춘다
      return profile.studentId == _Auth.currentStudentId
          ? profile
          : RegisteredUserProfile.fromJson({
              // 문서 내용 그대로에
              ...doc.data()!,
              // 학번만 로그인 계정 것으로 덮어쓴다
              'student_id': _Auth.currentStudentId,
            });
      // 형식이 깨진 문서면
    } catch (_) {
      // 없음으로 본다
      return null;
    }
  }

  // 내 생활 프로필 저장하기 (merge: 학교 명단 정보·닉네임 같은 다른 필드는 유지).
  // 실명·닉네임은 여기서 쓰지 않는다. 저장된 결과(실명·닉네임 포함)를 돌려준다.
  static Future<RegisteredUserProfile> saveMyProfile(
    // 저장할 프로필
    RegisteredUserProfile profile,
  ) async {
    // 내 uid
    final uid = _requireUid();
    // 저장할 Map을 만든다
    final data = profile.toJson()
      // 실명은 빼고
      ..remove('name')
      // 닉네임도 뺀다
      ..remove('nickname')
      // 학번을 넣는다
      ..['student_id'] =
          _requireStudentId() // 학번은 화면 입력값이 아니라 계정에서 가져옴
      // uid
      ..['uid'] = uid
      // 저장 시각
      ..['updatedAt'] = FieldValue.serverTimestamp()
      // 예전 버전에서 학생이 입력하던 체류 시간 (지금은 GPS 분석으로 대체)
      ..['stay_in_dorm'] = FieldValue.delete();
    // 문서에 합쳐서 저장 (다른 필드는 유지)
    await _users.doc(uid).set(data, SetOptions(merge: true));
    // 저장된 프로필을 다시 읽어 돌려준다
    return (await getMyProfile())!;
  }

  // 신청 기간 불러오기. 문서나 deadline 필드가 없으면 마감일 미정(신청 가능)
  static Future<ApplicationPeriod> getApplicationPeriod() async {
    // 로그인 확인
    _requireUid();
    // settings/application 문서 내용
    final data = (await _applicationSettings.get()).data();
    // 마감일 값
    final deadline = data?['deadline'];
    // 신청 기간 객체
    return ApplicationPeriod(
      // 타임스탬프면 날짜로, 아니면 마감 없음
      deadline: deadline is Timestamp ? deadline.toDate() : null,
    );
  }

  // 신청 기간이 끝났으면 예외를 던진다 (추천·신청·수락·확정·매칭 방식 변경 차단용)
  static Future<void> ensureApplicationOpen() async {
    // 신청 기간
    final period = await getApplicationPeriod();
    // 마감됐으면
    if (!period.isOpen) {
      // 안내 예외
      throw Exception('신청 기간이 끝났어요.');
    }
  }

  // 내가 고른 매칭 방식 (기본값: 자동 매칭)
  static Future<String> getMatchingPreference() async {
    // 내 uid
    final uid = _requireUid();
    // 내 문서 내용
    final data = (await _users.doc(uid).get()).data();
    // 'choose'가 아니면 모두 'auto'로 읽는다
    return MatchingPreference.normalize(data?['matching_preference']);
  }

  // 매칭 방식 변경 (확정 후나 마감 후에는 바꿀 수 없음)
  static Future<void> setMatchingPreference(String preference) async {
    // 내 uid
    final uid = _requireUid();
    // 확정됐으면 예외
    await _Matches.ensureNotMatched();
    // 마감 후면 예외
    await ensureApplicationOpen();
    // 내 문서에 합쳐서 저장
    await _users.doc(uid).set({
      // 매칭 방식
      'matching_preference': MatchingPreference.normalize(preference),
      // 바꾼 시각
      'preferenceUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // 학번으로 프로필을 등록한 학생 한 명 찾기 (없으면 null)
  static Future<Roommate?> findStudentById(String studentId) async {
    // 로그인 확인
    _requireUid();
    // 학번이 같은 문서 하나
    final snap = await _users
        // 학번 조건
        .where('student_id', isEqualTo: studentId)
        // 하나만
        .limit(1)
        // 읽기
        .get();
    // 없으면 null
    if (snap.docs.isEmpty) return null;
    // 프로필로 바꿔 본다
    try {
      // 문서 → Roommate
      return Roommate.fromJson(snap.docs.first.data());
    } catch (_) {
      // 생활 프로필이 없으면 null
      return null; // 필드가 빠진 문서
    }
  }

  // 주어진 학번들의 프로필만 불러온다 (신청 현황처럼 몇 명만 필요할 때 전체 학생을 읽지 않도록).
  // 이미 분석해 둔 GPS 체류 결과도 붙인다. 프로필이 없는 학번은 결과에 없다.
  static Future<Map<String, Roommate>> loadProfilesByIds(
    // 불러올 학번들
    Iterable<String> studentIds,
  ) async {
    // 로그인 확인
    _requireUid();
    // 30개씩 나눠 동시에 조회한다
    final snaps = await Future.wait([
      // 묶음마다
      for (final chunk in _chunks(studentIds))
        // 학번이 묶음 안에 있는 문서들
        _users.where('student_id', whereIn: chunk).get(),
    ]);
    // 읽은 프로필들
    final profiles = <Roommate>[];
    // 결과 묶음마다
    for (final snap in snaps) {
      // 문서마다
      for (final doc in snap.docs) {
        // 프로필로 바꿔 본다
        try {
          // 목록에 추가
          profiles.add(Roommate.fromJson(doc.data()));
        } catch (_) {
          // 필드가 빠진 문서는 건너뜀
        }
      }
    }
    // 저장된 체류 분석 결과를 붙인다
    final withStay = await DormStayService.withCachedStay(profiles);
    // 학번 → 프로필 Map으로
    return {for (final r in withStay) r.studentId: r};
  }

  // 룸메이트 후보 불러오기: Firestore에 가입한 학생 전부 (학번 기준 중복 제거, 확정된 사람은 제외)
  static Future<List<Roommate>> loadAllCandidates() async {
    // 로그인 확인
    _requireUid();

    // users 전체 문서
    final snap = await _users.get();
    // 학번 → 프로필
    final byId = <String, Roommate>{}; // 같은 학번이 여러 번 있으면 처음 것만
    // 문서마다
    for (final doc in snap.docs) {
      // 이 문서의 프로필
      final Roommate candidate;
      // 프로필로 바꿔 본다
      try {
        // 문서 → Roommate
        candidate = Roommate.fromJson(doc.data());
      } catch (_) {
        // 생활 프로필이 없는 문서는 건너뛴다
        continue; // 학번 등 필드가 빠진 문서(예전 익명 사용자 포함)는 건너뜀
      }
      // 학번과 실명이 있는 문서만
      if (candidate.studentId.isNotEmpty && candidate.name.isNotEmpty) {
        // 처음 나온 학번만 넣는다
        byId.putIfAbsent(candidate.studentId, () => candidate);
      }
    }

    // 이미 AI가 분석해 둔 GPS 기숙사 체류 결과를 붙인다 (여기서는 AI를 새로 부르지 않음)
    final withStay = await DormStayService.withCachedStay(byId.values.toList());

    // 확정된 학생 학번들 (matches 문서 id)
    final matchedIds = (await _matches.get()).docs.map((d) => d.id).toSet();
    // 확정된 학생을 빼고 돌려준다
    return withStay.where((r) => !matchedIds.contains(r.studentId)).toList();
  }
}
