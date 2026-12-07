part of '../user_storage_service.dart';

/// 룸메이트 신청 (likes)과 2단계 확정의 1단계(확정 요청)
abstract final class _Requests {
  // 내가 신청한 상대 학번 목록 (추천 화면의 하트 표시용)
  static Future<Set<String>> getLikedRoommates() async {
    final sent = await getSentRequests();
    return sent.map((r) => r.toId).where((id) => id.isNotEmpty).toSet();
  }

  // 내가 보낸 신청 목록 (상대의 수락/거절 상태 포함)
  static Future<List<RoommateRequest>> getSentRequests() async {
    final myId = _requireStudentId();
    final snap = await _likes.where('fromId', isEqualTo: myId).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where((r) => r.toId.isNotEmpty)
        .toList();
  }

  // 룸메이트 신청 보내기 또는 취소 (토글). 내가 신청한 상대 학번 목록을 반환
  // - 확정 요청이 진행 중인 신청은 취소할 수 없다 (먼저 확정 요청을 취소·거절해야 함).
  // - 상대가 이미 수락한 신청은 confirmCancelAccepted가 true일 때만 취소한다
  //   (아니면 AcceptedRequestCancelException → 화면에서 확인 창을 띄움).
  static Future<Set<String>> toggleLikedRoommate({
    required String targetId,
    required String targetName,
    bool confirmCancelAccepted = false,
  }) async {
    await _Matches.ensureNotMatched();
    await _Profiles.ensureApplicationOpen();
    final uid = _requireUid();
    final myId = _requireStudentId();
    if (targetId == myId) {
      throw Exception('자신에게는 신청할 수 없어요.');
    }
    final myProfile = await _Profiles.getMyProfile();
    final docRef = _likes.doc('${myId}_$targetId');

    final snap = await docRef.get();
    if (snap.exists) {
      final data = snap.data() ?? const <String, dynamic>{};
      if (data['confirmRequestedBy'] != null) {
        throw Exception('확정 요청 중이라 취소할 수 없어요.');
      }
      final wasAccepted = data['status'] == RequestStatus.accepted;
      if (wasAccepted && !confirmCancelAccepted) {
        throw AcceptedRequestCancelException(targetName);
      }
      await docRef.delete();
      if (wasAccepted) {
        // 수락했던 상대에게 취소 사실을 알린다 (실패해도 취소는 유지)
        try {
          await _Chats.sendChatMessage(
            myId: myId,
            myName: myProfile?.displayName ?? '',
            partnerId: targetId,
            system: true,
            text: '${myProfile?.displayName}님이 신청을 취소했어요.',
          );
        } catch (_) {}
      }
    } else {
      if (await _Matches.isStudentMatched(targetId)) {
        throw Exception('$targetName님은 이미 확정됐어요.');
      }
      final target = await _Profiles.findStudentById(targetId);
      if (target == null) {
        throw Exception('프로필이 없는 학생이에요.');
      }
      // 같은 방을 쓰려면 같은 동이어야 함 (흡연 여부가 다른 건 화면에서 경고만 함)
      if (myProfile != null && myProfile.dorm != target.dorm) {
        throw Exception('같은 동 학생에게만 신청할 수 있어요.');
      }
      await docRef.set({
        'fromId': myId,
        'fromUid': uid,
        'fromName': myProfile?.displayName ?? '', // 학생끼리는 닉네임만 보인다
        'toId': targetId,
        'toName': targetName,
        'status': RequestStatus.pending,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return getLikedRoommates();
  }

  // 내가 처리해야 할 일의 수 (대시보드 쪽지 아이콘의 배지):
  // 수락을 기다리는 받은 신청 + 상대가 보내 온 확정 요청(사람 수)
  static Future<int> countActionNeeded() async {
    final myId = _requireStudentId();
    final lists = await Future.wait([getReceivedRequests(), getSentRequests()]);
    final received = lists[0];
    final sent = lists[1];
    final pending = received
        .where((r) => r.status == RequestStatus.pending)
        .length;
    final confirmFrom = {
      for (final r in [...received, ...sent])
        if (r.status == RequestStatus.accepted &&
            r.confirmRequestedBy != null &&
            r.confirmRequestedBy != myId)
          r.confirmRequestedBy!,
    };
    return pending + confirmFrom.length;
  }

  // 다른 학생이 나에게 보낸 신청 목록 (거절했거나 자동 종료된 신청은 제외)
  static Future<List<RoommateRequest>> getReceivedRequests() async {
    final myId = _requireStudentId();
    final snap = await _likes.where('toId', isEqualTo: myId).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where(
          (r) =>
              r.status != RequestStatus.rejected &&
              r.status != RequestStatus.closed,
        )
        .toList();
  }

  // 받은 신청 수락 또는 거절 (마감 후에는 수락만 막고 거절은 허용)
  static Future<void> respondReceivedRequest(
    RoommateRequest request,
    bool accept,
  ) async {
    _requireUid();
    if (accept) {
      await _Profiles.ensureApplicationOpen();
      if (await _Matches.isStudentMatched(request.fromId)) {
        throw Exception('${request.fromName}님은 이미 확정됐어요.');
      }
    }
    await _likes.doc('${request.fromId}_${request.toId}').update({
      'status': accept ? RequestStatus.accepted : RequestStatus.rejected,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // 두 사람 사이에 수락된 신청이 있는지 (어느 쪽이 보냈든 상관없음)
  static bool _hasAcceptedRequest(
    DocumentSnapshot<Map<String, dynamic>> mineToTheirs,
    DocumentSnapshot<Map<String, dynamic>> theirsToMine,
  ) {
    return mineToTheirs.data()?['status'] == RequestStatus.accepted ||
        theirsToMine.data()?['status'] == RequestStatus.accepted;
  }

  // 두 사람 사이의 신청 문서에 적힌 확정 요청자 (어느 방향 문서든)
  static String? _confirmRequester(
    DocumentSnapshot<Map<String, dynamic>> a,
    DocumentSnapshot<Map<String, dynamic>> b,
  ) {
    for (final d in [a, b]) {
      final by = d.data()?['confirmRequestedBy']?.toString();
      if (by != null && by.isNotEmpty) return by;
    }
    return null;
  }

  // 상대와의 수락 여부 + 확정 요청 상태 (쪽지 화면의 확정 버튼용)
  // 두 사람의 확정 진행 상태가 바뀔 수 있는 문서(서로의 신청 2개, 두 사람의 확정 문서)를
  // 실시간으로 지켜보다가 하나라도 바뀌면 알린다. (쪽지 화면이 상태를 다시 읽는 신호)
  static Stream<void> watchPairChanges(String partnerId) {
    final myId = _requireStudentId();
    final refs = [
      _likes.doc('${myId}_$partnerId'),
      _likes.doc('${partnerId}_$myId'),
      _matches.doc(myId),
      _matches.doc(partnerId),
    ];
    final subs = <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    late final StreamController<void> controller;
    controller = StreamController<void>(
      onListen: () {
        for (final ref in refs) {
          subs.add(
            ref.snapshots().listen(
              (_) => controller.add(null),
              onError: controller.addError,
            ),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  static Future<PairConfirmState> getPairConfirmState(String partnerId) async {
    final myId = _requireStudentId();
    final mine = await _likes.doc('${myId}_$partnerId').get();
    final theirs = await _likes.doc('${partnerId}_$myId').get();
    return PairConfirmState(
      accepted: _hasAcceptedRequest(mine, theirs),
      requestedBy: _confirmRequester(mine, theirs),
    );
  }

  // 최종 확정 1단계: 상대에게 확정을 요청한다 (상대가 승인해야 확정됨)
  // 요청은 두 사람 사이의 신청(likes) 문서에 confirmRequestedBy로 기록한다.
  static Future<ConfirmRequestResult> requestConfirm({
    required String partnerId,
  }) async {
    await _Profiles.ensureApplicationOpen();
    final myId = _requireStudentId();
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    return _db.runTransaction<ConfirmRequestResult>((tx) async {
      final myLike = await tx.get(myLikeRef);
      final theirLike = await tx.get(theirLikeRef);
      final myMatch = await tx.get(_matches.doc(myId));
      final theirMatch = await tx.get(_matches.doc(partnerId));

      if (!_hasAcceptedRequest(myLike, theirLike)) {
        return ConfirmRequestResult.notAccepted;
      }
      if (myMatch.exists) return ConfirmRequestResult.iAmAlreadyMatched;
      if (theirMatch.exists) return ConfirmRequestResult.partnerAlreadyMatched;

      final by = _confirmRequester(myLike, theirLike);
      if (by == myId) return ConfirmRequestResult.alreadyRequested;
      if (by == partnerId) return ConfirmRequestResult.partnerRequested;

      for (final doc in [myLike, theirLike]) {
        if (!doc.exists) continue;
        tx.update(doc.reference, {
          'confirmRequestedBy': myId,
          'confirmRequestedAt': FieldValue.serverTimestamp(),
        });
      }
      return ConfirmRequestResult.requested;
    });
  }

  // 확정 요청 지우기: 요청한 사람의 '요청 취소' 또는 받은 사람의 '거절'
  // (마감 후에도 가능)
  static Future<void> clearConfirmRequest({required String partnerId}) async {
    final myId = _requireStudentId();
    for (final ref in [
      _likes.doc('${myId}_$partnerId'),
      _likes.doc('${partnerId}_$myId'),
    ]) {
      final doc = await ref.get();
      if (!doc.exists || doc.data()?['confirmRequestedBy'] == null) continue;
      await ref.update({
        'confirmRequestedBy': FieldValue.delete(),
        'confirmRequestedAt': FieldValue.delete(),
      });
    }
  }
}
