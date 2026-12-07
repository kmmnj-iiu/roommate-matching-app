// 이 파일은 user_storage_service.dart의 일부(part)다
part of '../user_storage_service.dart';

/// 최종 매칭 확정 (matches)
abstract final class _Matches {
  // 나와 확정된 룸메이트 (없으면 null)
  static Future<StudentRef?> getConfirmedPartner() async {
    // 내 학번
    final myId = _Auth.currentStudentId;
    // 로그인 안 했거나 학번이 없으면 확정 상대도 없다
    if (!_Auth.isSignedIn || myId == null) return null;
    // matches/{내 학번} 문서 내용
    final data = (await _matches.doc(myId).get()).data();
    // 상대 학번
    final partnerId = data?['partnerId']?.toString();
    // 상대 학번이 없으면 확정 전
    if (partnerId == null || partnerId.isEmpty) return null;
    // 상대 학번과 실명을 돌려준다
    return StudentRef(
      // 상대 학번
      id: partnerId,
      // 상대 실명 (없으면 학번)
      name: data?['partnerName']?.toString() ?? partnerId,
    );
  }

  // 해당 학번의 학생이 이미 누군가와 확정됐는지
  static Future<bool> isStudentMatched(String studentId) async {
    // 로그인 확인
    _requireUid();
    // matches/{학번} 문서가 있으면 확정된 것
    return (await _matches.doc(studentId).get()).exists;
  }

  // 확정된 두 사람이 얽힌 나머지 신청을 모두 'closed'로 바꾼다
  // (두 사람끼리의 신청은 그대로 둠). 쿼리는 트랜잭션 안에서 쓸 수 없어서
  // 확정 트랜잭션이 끝난 뒤 따로 실행한다.
  static Future<void> closeOtherRequests(String idA, String idB) async {
    // 두 사람끼리의 신청 문서 id (이건 닫지 않는다)
    final pairDocIds = {'${idA}_$idB', '${idB}_$idA'};
    // 두 사람이 보낸·받은 신청을 동시에 읽는다
    final snaps = await Future.wait([
      // A가 보낸 신청
      _likes.where('fromId', isEqualTo: idA).get(),
      // A가 받은 신청
      _likes.where('toId', isEqualTo: idA).get(),
      // B가 보낸 신청
      _likes.where('fromId', isEqualTo: idB).get(),
      // B가 받은 신청
      _likes.where('toId', isEqualTo: idB).get(),
    ]);

    // 여러 문서를 한 번에 고치는 배치
    final batch = _db.batch();
    // 이미 처리한 문서 id (같은 문서가 두 번 나올 수 있어서)
    final seen = <String>{};
    // 고칠 문서 수
    var updates = 0;
    // 읽은 결과 묶음마다
    for (final snap in snaps) {
      // 문서마다
      for (final doc in snap.docs) {
        // 두 사람끼리의 신청이거나 이미 본 문서면 건너뛴다
        if (pairDocIds.contains(doc.id) || !seen.add(doc.id)) continue;
        // 이미 닫힌 신청도 건너뛴다
        if (doc.data()['status'] == RequestStatus.closed) continue;
        // 닫힘 상태로 바꾸도록 배치에 넣는다
        batch.update(doc.reference, {
          // 상태: 닫힘
          'status': RequestStatus.closed,
          // 이유: 확정됨
          'closedReason': 'matched',
          // 닫힌 시각
          'closedAt': FieldValue.serverTimestamp(),
        });
        // 개수 증가
        updates++;
      }
    }
    // 고칠 문서가 있을 때만 한 번에 저장
    if (updates > 0) await batch.commit();
  }

  // 이미 룸메이트가 확정된 학생이면 예외를 던진다 (추천·신청 기능 차단용)
  static Future<void> ensureNotMatched() async {
    // 내 확정 상대
    final partner = await getConfirmedPartner();
    // 있으면
    if (partner != null) {
      // 안내 예외
      throw Exception('이미 룸메이트가 확정됐어요.');
    }
  }

  // 최종 룸메이트 확정 2단계: 상대의 확정 요청을 승인한다
  // - 상대가 requestConfirm으로 확정을 요청한 상태여야 한다 (요청한 사람은 스스로 승인할 수 없음).
  // - 두 사람 모두 matches 문서를 만들어 양쪽 앱에서 확정 상태가 보이게 한다.
  // - 두 사람 사이의 신청이 수락된 상태여야만 확정할 수 있다.
  // - 트랜잭션으로 둘 중 한 명이라도 이미 다른 사람과 확정됐으면 실패시킨다.
  // - 프로필은 삭제하지 않고, 확정된 사람은 추천 후보(loadAllCandidates)에서 제외된다.
  static Future<ConfirmMatchResult> confirmMatch({
    // 승인할 상대 학번
    required String partnerId,
  }) async {
    // 로그인 확인, 내 uid
    final uid = _requireUid();
    // 마감 후면 예외
    await _Profiles.ensureApplicationOpen();
    // 내 프로필
    final profile = await _Profiles.getMyProfile();
    // 프로필이 없거나 실명이 없으면
    if (profile == null || profile.name.isEmpty) {
      // 프로필 없음 결과
      return ConfirmMatchResult.noProfile;
    }
    // 내 학번
    final myId = profile.studentId;
    // 내 실명
    final myName = profile.name;

    // 상대가 실제 가입한 사용자라면 uid를 함께 기록
    final partnerUserSnap = await _users
        // 학번이 같은 문서
        .where('student_id', isEqualTo: partnerId)
        // 하나만
        .limit(1)
        // 읽기
        .get();
    // 상대 uid (문서가 없으면 null)
    final partnerUid = partnerUserSnap.docs.isEmpty
        ? null
        : partnerUserSnap.docs.first.id;
    // matches에는 실명을 남긴다 (선생님 화면과 확정 후 공개용. 신청 단계에서는 닉네임만 보임)
    final partnerName = partnerUserSnap.docs.isEmpty
        ? partnerId
        : partnerUserSnap.docs.first.data()['name']?.toString() ?? partnerId;

    // 내 matches 문서 위치
    final myRef = _matches.doc(myId);
    // 상대 matches 문서 위치
    final partnerRef = _matches.doc(partnerId);
    // 내가 보낸 신청 문서 위치
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    // 상대가 보낸 신청 문서 위치
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    // 트랜잭션: 읽은 값이 그대로일 때만 쓰기가 적용된다 (동시에 확정되는 것 방지)
    final result = await _db.runTransaction<ConfirmMatchResult>((tx) async {
      // 내 확정 문서
      final mine = await tx.get(myRef);
      // 상대 확정 문서
      final theirs = await tx.get(partnerRef);
      // 내가 보낸 신청
      final myLike = await tx.get(myLikeRef);
      // 상대가 보낸 신청
      final theirLike = await tx.get(theirLikeRef);

      // 둘 사이에 수락된 신청이 없으면
      if (!_Requests._hasAcceptedRequest(myLike, theirLike)) {
        // 수락 전 결과
        return ConfirmMatchResult.notAccepted;
      }
      // 확정 요청을 보낸 사람이 상대가 아니면 (요청 전이거나 내가 요청한 경우)
      if (_Requests._confirmRequester(myLike, theirLike) != partnerId) {
        // 요청 없음 결과
        return ConfirmMatchResult.notRequested;
      }

      // 내가 이미 확정된 상대
      final myPartner = mine.data()?['partnerId'];
      // 상대가 이미 확정된 상대
      final theirPartner = theirs.data()?['partnerId'];

      // 내가 다른 사람과 이미 확정됐으면
      if (myPartner != null && myPartner != partnerId) {
        // 나 이미 확정 결과
        return ConfirmMatchResult.iAmAlreadyMatched;
      }
      // 상대가 다른 사람과 이미 확정됐으면
      if (theirPartner != null && theirPartner != myId) {
        // 상대 이미 확정 결과
        return ConfirmMatchResult.partnerAlreadyMatched;
      }

      // 서버 시각 (두 문서에 같이 씀)
      final now = FieldValue.serverTimestamp();
      // 내 확정 문서 쓰기
      tx.set(myRef, {
        // 내 학번
        'studentId': myId,
        // 내 실명
        'name': myName,
        // 내 uid
        'uid': uid,
        // 상대 학번
        'partnerId': partnerId,
        // 상대 실명
        'partnerName': partnerName,
        // 상대 uid
        'partnerUid': partnerUid,
        // 요청한 사람
        'requestedBy': partnerId, // 1단계: 확정을 요청한 사람
        // 승인한 사람
        'confirmedBy': myId, // 2단계: 승인한 사람
        // 확정 시각
        'confirmedAt': now,
      });
      // 상대 확정 문서 쓰기
      tx.set(partnerRef, {
        // 상대 학번
        'studentId': partnerId,
        // 상대 실명
        'name': partnerName,
        // 상대 uid
        'uid': partnerUid,
        // 상대의 짝 = 나
        'partnerId': myId,
        // 내 실명
        'partnerName': myName,
        // 내 uid
        'partnerUid': uid,
        // 요청한 사람
        'requestedBy': partnerId,
        // 승인한 사람
        'confirmedBy': myId,
        // 확정 시각
        'confirmedAt': now,
      });
      // 성공
      return ConfirmMatchResult.success;
    });

    // 확정에 성공했으면
    if (result == ConfirmMatchResult.success) {
      // 확정 자체는 이미 끝났으므로 정리에 실패해도 확정 실패로 보지 않는다.
      // (남은 신청은 수락·확정 단계의 isStudentMatched/트랜잭션 검사로 계속 막힘)
      try {
        // 두 사람의 다른 신청을 모두 닫는다
        await closeOtherRequests(myId, partnerId);
        // 실패해도 무시
      } catch (_) {}
    }
    // 결과를 돌려준다
    return result;
  }
}
