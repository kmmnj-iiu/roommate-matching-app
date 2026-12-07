// 비동기 도구를 가져온다
import 'dart:async';

// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 확정 결과 enum을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';

/// 확정 버튼 문구: 요청 전 '확정 요청' / 내가 요청함 '요청 취소' / 상대가 요청함 '확정 승인'
String confirmButtonLabel({
  // 내 학번
  required String myId,
  // 확정 요청을 보낸 학번 (없으면 null)
  required String? requestedBy,
  // 요청 전이면
}) => requestedBy == null
    ? '확정 요청'
    // 내가 요청했으면
    : requestedBy == myId
    ? '요청 취소'
    // 상대가 요청했으면
    : '확정 승인';

/// 받은 신청 카드의 상태 배지
String confirmStatusBadge({
  // 내 학번
  required String myId,
  // 확정 요청을 보낸 학번
  required String? requestedBy,
  // 요청 전이면
}) => requestedBy == null
    ? '수락함'
    // 내가 요청했으면
    : requestedBy == myId
    ? '승인 대기'
    // 상대가 요청했으면
    : '확정 요청 받음';

// 아래쪽 짧은 알림 (context 대신 미리 받아 둔 messenger로 띄운다: 창을 닫은 뒤에도 쓰기 위해)
void _snack(ScaffoldMessengerState messenger, String text) =>
    // 알림 관리자에서
    messenger
      // 떠 있는 알림을 닫고
      ..hideCurrentSnackBar()
      // 새 알림을 띄운다
      ..showSnackBar(SnackBar(content: Text(text)));

/// 2단계 최종 확정 처리 (현황 화면과 쪽지 화면에서 함께 사용).
/// - 요청 전: 상대에게 확정 요청을 보낸다 (1단계)
/// - 내가 요청함: 요청을 취소할 수 있다
/// - 상대가 요청함: 승인하면 최종 확정(2단계), 거절하면 요청이 사라진다
/// 상태가 바뀌었으면 true를 반환한다.
Future<bool> handleRoommateConfirm({
  // 창을 띄울 화면
  required BuildContext context,
  // 내 학번
  required String myId,
  // 내 닉네임
  required String myName,
  // 상대 학번
  required String partnerId,
  // 상대 닉네임
  required String partnerName,
  // 확정 요청을 보낸 학번 (없으면 null)
  required String? requestedBy,
  // 신청 기간이 끝났는지
  bool closed = false,
}) async {
  // 알림 관리자를 미리 받아 둔다
  final messenger = ScaffoldMessenger.of(context);

  // 쪽지방에 시스템 안내 메시지를 남기는 함수
  Future<void> system(String text) => UserStorageService.sendChatMessage(
    // 내 학번
    myId: myId,
    // 내 닉네임
    myName: myName,
    // 상대 학번
    partnerId: partnerId,
    // 시스템 메시지
    system: true,
    // 내용
    text: text,
  );

  // ---- 내가 보낸 요청 → 취소
  if (requestedBy == myId) {
    // 취소할지 묻는 창
    final cancel = await showDialog<bool>(
      // 창을 띄울 화면
      context: context,
      // 창 모양
      builder: (ctx) => AlertDialog(
        // 제목
        title: const Text(
          // 글자
          '확정 요청 취소',
          // 굵게
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        // 본문
        content: Text('확정 요청을 취소할까요?', style: const TextStyle(height: 1.45)),
        // 버튼들
        actions: [
          // 그대로 두기
          TextButton(
            // false로 닫기
            onPressed: () => Navigator.pop(ctx, false),
            // 글자
            child: const Text('계속 기다리기'),
          ),
          // 취소하기
          FilledButton(
            // true로 닫기
            onPressed: () => Navigator.pop(ctx, true),
            // 글자
            child: const Text('요청 취소'),
          ),
        ],
      ),
    );
    // 취소를 고르지 않았으면 바뀐 것 없음
    if (cancel != true) return false;
    // 취소 처리
    try {
      // 확정 요청 지우기
      await UserStorageService.clearConfirmRequest(partnerId: partnerId);
      // 쪽지방에 안내
      await system('$myName님이 확정 요청을 취소했어요.');
      // 알림
      _snack(messenger, '확정 요청을 취소했어요.');
      // 실패하면
    } catch (e) {
      // 실패 알림
      _snack(messenger, '취소하지 못했어요. ${friendlyError(e)}');
    }
    // 화면을 새로 고치도록 true
    return true;
  }

  // ---- 상대가 보낸 요청 → 승인 또는 거절
  if (requestedBy == partnerId) {
    // 승인/거절을 묻는 창 ('approve' / 'reject' / 닫으면 null)
    final answer = await showDialog<String>(
      // 창을 띄울 화면
      context: context,
      // 창 모양
      builder: (ctx) => AlertDialog(
        // 제목
        title: const Text(
          // 글자
          '확정 요청 승인',
          // 굵게
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        // 본문
        content: Text(
          // 마감이면 거절만 가능하다는 안내, 아니면 확정할지 묻기
          closed ? '신청 기간이 끝나 거절만 할 수 있어요.' : '$partnerName님과 룸메이트로 확정할까요?',
          // 줄 간격
          style: const TextStyle(height: 1.45),
        ),
        // 버튼들
        actions: [
          // 닫기
          TextButton(
            // null로 닫기
            onPressed: () => Navigator.pop(ctx),
            // 글자
            child: const Text('닫기'),
          ),
          // 거절
          OutlinedButton(
            // 'reject'로 닫기
            onPressed: () => Navigator.pop(ctx, 'reject'),
            // 글자
            child: const Text('거절'),
          ),
          // 마감 전일 때만 승인 버튼
          if (!closed)
            // 승인
            FilledButton(
              // 'approve'로 닫기
              onPressed: () => Navigator.pop(ctx, 'approve'),
              // 글자
              child: const Text('승인'),
            ),
        ],
      ),
    );
    // 그냥 닫았으면 바뀐 것 없음
    if (answer == null) return false;

    // 거절을 골랐으면
    if (answer == 'reject') {
      // 거절 처리
      try {
        // 확정 요청 지우기
        await UserStorageService.clearConfirmRequest(partnerId: partnerId);
        // 쪽지방에 안내
        await system('$myName님이 확정 요청을 거절했어요.');
        // 알림
        _snack(messenger, '확정 요청을 거절했어요.');
        // 실패하면
      } catch (e) {
        // 실패 알림
        _snack(messenger, '거절하지 못했어요. ${friendlyError(e)}');
      }
      // 화면 새로 고침
      return true;
    }

    // 승인 결과
    final ConfirmMatchResult result;
    // 승인 처리
    try {
      // 최종 확정
      result = await UserStorageService.confirmMatch(partnerId: partnerId);
      // 실패하면
    } catch (e) {
      // 실패 알림
      _snack(messenger, '확정하지 못했어요. ${friendlyError(e)}');
      // 바뀐 것 없음
      return false;
    }
    // 결과별로
    switch (result) {
      // 성공
      case ConfirmMatchResult.success:
        // 쪽지방에 축하 안내
        await system('🎉 룸메이트로 확정됐어요!');
        // 알림
        _snack(messenger, '룸메이트 확정 완료!');
        // 새로 고침
        return true;
      // 내가 이미 다른 사람과 확정
      case ConfirmMatchResult.iAmAlreadyMatched:
        // 알림
        _snack(messenger, '이미 룸메이트가 확정돼 있어요.');
        // 새로 고침
        return true;
      // 상대가 이미 다른 사람과 확정
      case ConfirmMatchResult.partnerAlreadyMatched:
        // 알림
        _snack(messenger, '$partnerName님은 이미 확정됐어요.');
        // 새로 고침
        return true;
      // 신청이 수락 전
      case ConfirmMatchResult.notAccepted:
        // 알림
        _snack(messenger, '신청이 아직 수락되지 않았어요.');
        // 새로 고침
        return true;
      // 그사이 상대가 요청을 취소함
      case ConfirmMatchResult.notRequested:
        // 알림
        _snack(messenger, '확정 요청이 취소됐어요.');
        // 새로 고침
        return true;
      // 내 프로필이 없음
      case ConfirmMatchResult.noProfile:
        // 알림
        _snack(messenger, '먼저 프로필을 등록해 주세요.');
        // 바뀐 것 없음
        return false;
    }
  }

  // ---- 요청 전 → 확정 요청 보내기 (1단계)
  // 화면이 닫혔으면 멈춘다
  if (!context.mounted) return false;
  // 요청할지 묻는 창
  final send = await showDialog<bool>(
    // 창을 띄울 화면
    context: context,
    // 창 모양
    builder: (ctx) => AlertDialog(
      // 제목
      title: const Text('확정 요청', style: TextStyle(fontWeight: FontWeight.w800)),
      // 본문
      content: Text(
        // 안내
        '$partnerName님에게 확정을 요청할까요?',
        // 줄 간격
        style: const TextStyle(height: 1.45),
      ),
      // 버튼들
      actions: [
        // 취소
        TextButton(
          // false로 닫기
          onPressed: () => Navigator.pop(ctx, false),
          // 글자
          child: const Text('취소'),
        ),
        // 요청
        FilledButton(
          // true로 닫기
          onPressed: () => Navigator.pop(ctx, true),
          // 글자
          child: const Text('요청'),
        ),
      ],
    ),
  );
  // 요청을 고르지 않았으면 바뀐 것 없음
  if (send != true) return false;

  // 요청 결과
  final ConfirmRequestResult result;
  // 요청 처리
  try {
    // 확정 요청 보내기
    result = await UserStorageService.requestConfirm(partnerId: partnerId);
    // 실패하면
  } catch (e) {
    // 실패 알림
    _snack(messenger, '요청하지 못했어요. ${friendlyError(e)}');
    // 바뀐 것 없음
    return false;
  }
  // 결과별로
  switch (result) {
    // 요청 성공
    case ConfirmRequestResult.requested:
      // 쪽지방에 안내
      await system('$myName님이 확정을 요청했어요.');
      // 알림
      _snack(messenger, '확정 요청을 보냈어요.');
      // 새로 고침
      return true;
    // 이미 요청함
    case ConfirmRequestResult.alreadyRequested:
      // 알림
      _snack(messenger, '이미 확정 요청을 보냈어요.');
      // 새로 고침
      return true;
    // 상대가 먼저 요청함
    case ConfirmRequestResult.partnerRequested:
      // 알림
      _snack(messenger, '상대가 먼저 요청했어요. [확정 승인]을 눌러 주세요.');
      // 새로 고침
      return true;
    // 내가 이미 확정
    case ConfirmRequestResult.iAmAlreadyMatched:
      // 알림
      _snack(messenger, '이미 룸메이트가 확정돼 있어요.');
      // 새로 고침
      return true;
    // 상대가 이미 확정
    case ConfirmRequestResult.partnerAlreadyMatched:
      // 알림
      _snack(messenger, '$partnerName님은 이미 확정됐어요.');
      // 새로 고침
      return true;
    // 수락 전
    case ConfirmRequestResult.notAccepted:
      // 알림
      _snack(messenger, '신청이 수락돼야 요청할 수 있어요.');
      // 새로 고침
      return true;
  }
}
