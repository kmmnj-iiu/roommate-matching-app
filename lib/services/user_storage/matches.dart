part of '../user_storage_service.dart';

/// 최종 매칭 확정 (matches)
abstract final class _Matches {
  // 나와 확정된 룸메이트 (없으면 null)
  static Future<StudentRef?> getConfirmedPartner() async {
    final myId = _Auth.currentStudentId;
    if (!_Auth.isSignedIn || myId == null) return null;
    final data = (await _matches.doc(myId).get()).data();
    final partnerId = data?['partnerId']?.toString();
    if (partnerId == null || partnerId.isEmpty) return null;
    return StudentRef(
      id: partnerId,
      name: data?['partnerName']?.toString() ?? partnerId,
    );
  }

  // 해당 학번의 학생이 이미 누군가와 확정됐는지
  static Future<bool> isStudentMatched(String studentId) async {
    _requireUid();
    return (await _matches.doc(studentId).get()).exists;
  }

  // 확정된 두 사람이 얽힌 나머지 신청을 모두 'closed'로 바꾼다
  // (두 사람끼리의 신청은 그대로 둠). 쿼리는 트랜잭션 안에서 쓸 수 없어서
  // 확정 트랜잭션이 끝난 뒤 따로 실행한다.
  static Future<void> closeOtherRequests(String idA, String idB) async {
    final pairDocIds = {'${idA}_$idB', '${idB}_$idA'};
    final snaps = await Future.wait([
      _likes.where('fromId', isEqualTo: idA).get(),
      _likes.where('toId', isEqualTo: idA).get(),
      _likes.where('fromId', isEqualTo: idB).get(),
      _likes.where('toId', isEqualTo: idB).get(),
    ]);

    final batch = _db.batch();
    final seen = <String>{};
    var updates = 0;
    for (final snap in snaps) {
      for (final doc in snap.docs) {
        if (pairDocIds.contains(doc.id) || !seen.add(doc.id)) continue;
        if (doc.data()['status'] == RequestStatus.closed) continue;
        batch.update(doc.reference, {
          'status': RequestStatus.closed,
          'closedReason': 'matched',
          'closedAt': FieldValue.serverTimestamp(),
        });
        updates++;
      }
    }
    if (updates > 0) await batch.commit();
  }

  // 이미 룸메이트가 확정된 학생이면 예외를 던진다 (추천·신청 기능 차단용)
  static Future<void> ensureNotMatched() async {
    final partner = await getConfirmedPartner();
    if (partner != null) {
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
    required String partnerId,
  }) async {
    final uid = _requireUid();
    await _Profiles.ensureApplicationOpen();
    final profile = await _Profiles.getMyProfile();
    if (profile == null || profile.name.isEmpty) {
      return ConfirmMatchResult.noProfile;
    }
    final myId = profile.studentId;
    final myName = profile.name;

    // 상대가 실제 가입한 사용자라면 uid를 함께 기록
    final partnerUserSnap = await _users
        .where('student_id', isEqualTo: partnerId)
        .limit(1)
        .get();
    final partnerUid = partnerUserSnap.docs.isEmpty
        ? null
        : partnerUserSnap.docs.first.id;
    // matches에는 실명을 남긴다 (선생님 화면과 확정 후 공개용. 신청 단계에서는 닉네임만 보임)
    final partnerName = partnerUserSnap.docs.isEmpty
        ? partnerId
        : partnerUserSnap.docs.first.data()['name']?.toString() ?? partnerId;

    final myRef = _matches.doc(myId);
    final partnerRef = _matches.doc(partnerId);
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    final result = await _db.runTransaction<ConfirmMatchResult>((tx) async {
      final mine = await tx.get(myRef);
      final theirs = await tx.get(partnerRef);
      final myLike = await tx.get(myLikeRef);
      final theirLike = await tx.get(theirLikeRef);

      if (!_Requests._hasAcceptedRequest(myLike, theirLike)) {
        return ConfirmMatchResult.notAccepted;
      }
      if (_Requests._confirmRequester(myLike, theirLike) != partnerId) {
        return ConfirmMatchResult.notRequested;
      }

      final myPartner = mine.data()?['partnerId'];
      final theirPartner = theirs.data()?['partnerId'];

      if (myPartner != null && myPartner != partnerId) {
        return ConfirmMatchResult.iAmAlreadyMatched;
      }
      if (theirPartner != null && theirPartner != myId) {
        return ConfirmMatchResult.partnerAlreadyMatched;
      }

      final now = FieldValue.serverTimestamp();
      tx.set(myRef, {
        'studentId': myId,
        'name': myName,
        'uid': uid,
        'partnerId': partnerId,
        'partnerName': partnerName,
        'partnerUid': partnerUid,
        'requestedBy': partnerId, // 1단계: 확정을 요청한 사람
        'confirmedBy': myId, // 2단계: 승인한 사람
        'confirmedAt': now,
      });
      tx.set(partnerRef, {
        'studentId': partnerId,
        'name': partnerName,
        'uid': partnerUid,
        'partnerId': myId,
        'partnerName': myName,
        'partnerUid': uid,
        'requestedBy': partnerId,
        'confirmedBy': myId,
        'confirmedAt': now,
      });
      return ConfirmMatchResult.success;
    });

    if (result == ConfirmMatchResult.success) {
      // 확정 자체는 이미 끝났으므로 정리에 실패해도 확정 실패로 보지 않는다.
      // (남은 신청은 수락·확정 단계의 isStudentMatched/트랜잭션 검사로 계속 막힘)
      try {
        await closeOtherRequests(myId, partnerId);
      } catch (_) {}
    }
    return result;
  }
}
