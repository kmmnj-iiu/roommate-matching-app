// 이 파일은 user_storage_service.dart의 일부(part)다
part of '../user_storage_service.dart';

/// 룸메이트 신청 (likes)과 2단계 확정의 1단계(확정 요청)
abstract final class _Requests {
  // 내가 신청한 상대 학번 목록 (추천 화면의 하트 표시용)
  static Future<Set<String>> getLikedRoommates() async {
    // 내가 보낸 신청들
    final sent = await getSentRequests();
    // 받는 사람 학번만 모은다 (빈 값 제외)
    return sent.map((r) => r.toId).where((id) => id.isNotEmpty).toSet();
  }

  // 내가 보낸 신청 목록 (상대의 수락/거절 상태 포함)
  static Future<List<RoommateRequest>> getSentRequests() async {
    // 내 학번
    final myId = _requireStudentId();
    // fromId가 나인 신청 문서들
    final snap = await _likes.where('fromId', isEqualTo: myId).get();
    // 문서들을
    return snap.docs
        // 신청 객체로 바꾸고
        .map((d) => RoommateRequest.fromDoc(d.data()))
        // 받는 사람이 있는 것만
        .where((r) => r.toId.isNotEmpty)
        // 목록으로
        .toList();
  }

  // 룸메이트 신청 보내기 또는 취소 (토글). 내가 신청한 상대 학번 목록을 반환
  // - 확정 요청이 진행 중인 신청은 취소할 수 없다 (먼저 확정 요청을 취소·거절해야 함).
  // - 상대가 이미 수락한 신청은 confirmCancelAccepted가 true일 때만 취소한다
  //   (아니면 AcceptedRequestCancelException → 화면에서 확인 창을 띄움).
  static Future<Set<String>> toggleLikedRoommate({
    // 상대 학번
    required String targetId,
    // 상대 닉네임
    required String targetName,
    // 수락된 신청 취소를 허락하는지
    bool confirmCancelAccepted = false,
  }) async {
    // 내가 확정됐으면 예외
    await _Matches.ensureNotMatched();
    // 마감 후면 예외
    await _Profiles.ensureApplicationOpen();
    // 내 uid
    final uid = _requireUid();
    // 내 학번
    final myId = _requireStudentId();
    // 나 자신에게 신청하려 하면
    if (targetId == myId) {
      // 안내 예외
      throw Exception('자신에게는 신청할 수 없어요.');
    }
    // 내 프로필 (닉네임·동 확인용)
    final myProfile = await _Profiles.getMyProfile();
    // 내 → 상대 신청 문서 위치
    final docRef = _likes.doc('${myId}_$targetId');

    // 신청 문서를 읽는다
    final snap = await docRef.get();
    // 이미 신청했으면 → 취소
    if (snap.exists) {
      // 문서 내용 (없으면 빈 Map)
      final data = snap.data() ?? const <String, dynamic>{};
      // 확정 요청이 진행 중이면
      if (data['confirmRequestedBy'] != null) {
        // 취소 불가 안내
        throw Exception('확정 요청 중이라 취소할 수 없어요.');
      }
      // 상대가 이미 수락했는지
      final wasAccepted = data['status'] == RequestStatus.accepted;
      // 수락된 신청인데 확인을 받지 않았으면
      if (wasAccepted && !confirmCancelAccepted) {
        // 화면이 확인 창을 띄우도록 예외
        throw AcceptedRequestCancelException(targetName);
      }
      // 신청 문서 삭제
      await docRef.delete();
      // 수락됐던 신청이면
      if (wasAccepted) {
        // 수락했던 상대에게 취소 사실을 알린다 (실패해도 취소는 유지)
        try {
          // 시스템 쪽지 보내기
          await _Chats.sendChatMessage(
            // 내 학번
            myId: myId,
            // 내 닉네임
            myName: myProfile?.displayName ?? '',
            // 상대 학번
            partnerId: targetId,
            // 시스템 메시지
            system: true,
            // 내용
            text: '${myProfile?.displayName}님이 신청을 취소했어요.',
          );
          // 실패해도 무시
        } catch (_) {}
      }
      // 아직 신청하지 않았으면 → 새로 신청
    } else {
      // 상대가 이미 확정됐으면
      if (await _Matches.isStudentMatched(targetId)) {
        // 안내 예외
        throw Exception('$targetName님은 이미 확정됐어요.');
      }
      // 상대 프로필
      final target = await _Profiles.findStudentById(targetId);
      // 프로필이 없으면
      if (target == null) {
        // 안내 예외
        throw Exception('프로필이 없는 학생이에요.');
      }
      // 같은 방을 쓰려면 같은 동이어야 함 (흡연 여부가 다른 건 화면에서 경고만 함)
      if (myProfile != null && myProfile.dorm != target.dorm) {
        // 안내 예외
        throw Exception('같은 동 학생에게만 신청할 수 있어요.');
      }
      // 신청 문서를 만든다
      await docRef.set({
        // 보낸 학번
        'fromId': myId,
        // 보낸 uid
        'fromUid': uid,
        // 보낸 닉네임
        'fromName': myProfile?.displayName ?? '', // 학생끼리는 닉네임만 보인다
        // 받는 학번
        'toId': targetId,
        // 받는 닉네임
        'toName': targetName,
        // 상태: 대기
        'status': RequestStatus.pending,
        // 보낸 시각
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    // 바뀐 신청 목록을 돌려준다
    return getLikedRoommates();
  }

  // 내가 처리해야 할 일의 수 (대시보드 쪽지 아이콘의 배지):
  // 수락을 기다리는 받은 신청 + 상대가 보내 온 확정 요청(사람 수)
  static Future<int> countActionNeeded() async {
    // 내 학번
    final myId = _requireStudentId();
    // 받은 신청과 보낸 신청을 동시에 읽는다
    final lists = await Future.wait([getReceivedRequests(), getSentRequests()]);
    // 받은 신청
    final received = lists[0];
    // 보낸 신청
    final sent = lists[1];
    // 대기 중인 받은 신청 수
    final pending = received
        // 대기 상태만
        .where((r) => r.status == RequestStatus.pending)
        // 개수
        .length;
    // 나에게 확정을 요청한 사람들 (중복 없이)
    final confirmFrom = {
      // 받은·보낸 신청 전체에서
      for (final r in [...received, ...sent])
        // 수락됐고, 확정 요청이 있고, 요청자가 내가 아니면
        if (r.status == RequestStatus.accepted &&
            r.confirmRequestedBy != null &&
            r.confirmRequestedBy != myId)
          // 요청자 학번
          r.confirmRequestedBy!,
    };
    // 두 수를 더한다
    return pending + confirmFrom.length;
  }

  // 다른 학생이 나에게 보낸 신청 목록 (거절했거나 자동 종료된 신청은 제외)
  static Future<List<RoommateRequest>> getReceivedRequests() async {
    // 내 학번
    final myId = _requireStudentId();
    // toId가 나인 신청 문서들
    final snap = await _likes.where('toId', isEqualTo: myId).get();
    // 문서들을
    return snap.docs
        // 신청 객체로 바꾸고
        .map((d) => RoommateRequest.fromDoc(d.data()))
        // 거절·종료가 아닌 것만
        .where(
          // 신청 r이
          (r) =>
              // 거절이 아니고
              r.status != RequestStatus.rejected &&
              // 종료도 아님
              r.status != RequestStatus.closed,
        )
        // 목록으로
        .toList();
  }

  // 받은 신청 수락 또는 거절 (마감 후에는 수락만 막고 거절은 허용)
  static Future<void> respondReceivedRequest(
    // 처리할 신청
    RoommateRequest request,
    // true = 수락, false = 거절
    bool accept,
  ) async {
    // 로그인 확인
    _requireUid();
    // 수락이면
    if (accept) {
      // 마감 후면 예외
      await _Profiles.ensureApplicationOpen();
      // 보낸 사람이 이미 확정됐으면
      if (await _Matches.isStudentMatched(request.fromId)) {
        // 안내 예외
        throw Exception('${request.fromName}님은 이미 확정됐어요.');
      }
    }
    // 신청 문서의 상태를 바꾼다
    await _likes.doc('${request.fromId}_${request.toId}').update({
      // 수락 또는 거절
      'status': accept ? RequestStatus.accepted : RequestStatus.rejected,
      // 응답 시각
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // 두 사람 사이에 수락된 신청이 있는지 (어느 쪽이 보냈든 상관없음)
  static bool _hasAcceptedRequest(
    // 내가 보낸 신청 문서
    DocumentSnapshot<Map<String, dynamic>> mineToTheirs,
    // 상대가 보낸 신청 문서
    DocumentSnapshot<Map<String, dynamic>> theirsToMine,
  ) {
    // 둘 중 하나라도 수락됐으면 true
    return mineToTheirs.data()?['status'] == RequestStatus.accepted ||
        theirsToMine.data()?['status'] == RequestStatus.accepted;
  }

  // 두 사람 사이의 신청 문서에 적힌 확정 요청자 (어느 방향 문서든)
  static String? _confirmRequester(
    // 한쪽 문서
    DocumentSnapshot<Map<String, dynamic>> a,
    // 다른 쪽 문서
    DocumentSnapshot<Map<String, dynamic>> b,
  ) {
    // 두 문서를 차례로 보며
    for (final d in [a, b]) {
      // 확정 요청자 값
      final by = d.data()?['confirmRequestedBy']?.toString();
      // 값이 있으면 그것을 돌려준다
      if (by != null && by.isNotEmpty) return by;
    }
    // 없으면 null
    return null;
  }

  // 상대와의 수락 여부 + 확정 요청 상태 (쪽지 화면의 확정 버튼용)
  // 두 사람의 확정 진행 상태가 바뀔 수 있는 문서(서로의 신청 2개, 두 사람의 확정 문서)를
  // 실시간으로 지켜보다가 하나라도 바뀌면 알린다. (쪽지 화면이 상태를 다시 읽는 신호)
  static Stream<void> watchPairChanges(String partnerId) {
    // 내 학번
    final myId = _requireStudentId();
    // 지켜볼 문서 4개
    final refs = [
      // 내가 보낸 신청
      _likes.doc('${myId}_$partnerId'),
      // 상대가 보낸 신청
      _likes.doc('${partnerId}_$myId'),
      // 내 확정 문서
      _matches.doc(myId),
      // 상대 확정 문서
      _matches.doc(partnerId),
    ];
    // 문서별 구독들 (나중에 취소하려고 모아 둔다)
    final subs = <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    // 신호를 내보낼 스트림 컨트롤러
    late final StreamController<void> controller;
    // 컨트롤러를 만든다
    controller = StreamController<void>(
      // 누군가 듣기 시작하면
      onListen: () {
        // 문서마다
        for (final ref in refs) {
          // 구독을 추가한다
          subs.add(
            // 문서가 바뀔 때마다
            ref.snapshots().listen(
              // 신호(null)를 보낸다
              (_) => controller.add(null),
              // 오류도 그대로 전달
              onError: controller.addError,
            ),
          );
        }
      },
      // 듣기를 그만두면
      onCancel: () async {
        // 모든 구독을
        for (final s in subs) {
          // 취소한다
          await s.cancel();
        }
      },
    );
    // 신호 스트림
    return controller.stream;
  }

  // 두 사람의 수락 여부와 확정 요청자를 한 번 읽는다
  static Future<PairConfirmState> getPairConfirmState(String partnerId) async {
    // 내 학번
    final myId = _requireStudentId();
    // 내가 보낸 신청
    final mine = await _likes.doc('${myId}_$partnerId').get();
    // 상대가 보낸 신청
    final theirs = await _likes.doc('${partnerId}_$myId').get();
    // 상태 객체
    return PairConfirmState(
      // 수락된 신청이 있는지
      accepted: _hasAcceptedRequest(mine, theirs),
      // 확정 요청자
      requestedBy: _confirmRequester(mine, theirs),
    );
  }

  // 최종 확정 1단계: 상대에게 확정을 요청한다 (상대가 승인해야 확정됨)
  // 요청은 두 사람 사이의 신청(likes) 문서에 confirmRequestedBy로 기록한다.
  static Future<ConfirmRequestResult> requestConfirm({
    // 상대 학번
    required String partnerId,
  }) async {
    // 마감 후면 예외
    await _Profiles.ensureApplicationOpen();
    // 내 학번
    final myId = _requireStudentId();
    // 내가 보낸 신청 위치
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    // 상대가 보낸 신청 위치
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    // 트랜잭션으로 읽고 쓴다 (동시에 요청이 겹치지 않게)
    return _db.runTransaction<ConfirmRequestResult>((tx) async {
      // 내가 보낸 신청
      final myLike = await tx.get(myLikeRef);
      // 상대가 보낸 신청
      final theirLike = await tx.get(theirLikeRef);
      // 내 확정 문서
      final myMatch = await tx.get(_matches.doc(myId));
      // 상대 확정 문서
      final theirMatch = await tx.get(_matches.doc(partnerId));

      // 수락된 신청이 없으면
      if (!_hasAcceptedRequest(myLike, theirLike)) {
        // 수락 전 결과
        return ConfirmRequestResult.notAccepted;
      }
      // 내가 이미 확정됐으면
      if (myMatch.exists) return ConfirmRequestResult.iAmAlreadyMatched;
      // 상대가 이미 확정됐으면
      if (theirMatch.exists) return ConfirmRequestResult.partnerAlreadyMatched;

      // 지금 확정 요청자
      final by = _confirmRequester(myLike, theirLike);
      // 내가 이미 요청했으면
      if (by == myId) return ConfirmRequestResult.alreadyRequested;
      // 상대가 먼저 요청했으면
      if (by == partnerId) return ConfirmRequestResult.partnerRequested;

      // 있는 신청 문서마다
      for (final doc in [myLike, theirLike]) {
        // 없는 문서는 건너뛴다
        if (!doc.exists) continue;
        // 확정 요청자를 기록한다
        tx.update(doc.reference, {
          // 요청자 = 나
          'confirmRequestedBy': myId,
          // 요청 시각
          'confirmRequestedAt': FieldValue.serverTimestamp(),
        });
      }
      // 요청 성공
      return ConfirmRequestResult.requested;
    });
  }

  // 확정 요청 지우기: 요청한 사람의 '요청 취소' 또는 받은 사람의 '거절'
  // (마감 후에도 가능)
  static Future<void> clearConfirmRequest({required String partnerId}) async {
    // 내 학번
    final myId = _requireStudentId();
    // 두 방향 신청 문서마다
    for (final ref in [
      // 내가 보낸 신청
      _likes.doc('${myId}_$partnerId'),
      // 상대가 보낸 신청
      _likes.doc('${partnerId}_$myId'),
    ]) {
      // 문서를 읽는다
      final doc = await ref.get();
      // 문서가 없거나 확정 요청이 없으면 건너뛴다
      if (!doc.exists || doc.data()?['confirmRequestedBy'] == null) continue;
      // 확정 요청 필드를 지운다
      await ref.update({
        // 요청자 삭제
        'confirmRequestedBy': FieldValue.delete(),
        // 요청 시각 삭제
        'confirmRequestedAt': FieldValue.delete(),
      });
    }
  }
}
