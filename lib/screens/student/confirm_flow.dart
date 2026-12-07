import 'dart:async';

import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';

/// 확정 버튼 문구: 요청 전 '확정 요청' / 내가 요청함 '요청 취소' / 상대가 요청함 '확정 승인'
String confirmButtonLabel({
  required String myId,
  required String? requestedBy,
}) => requestedBy == null
    ? '확정 요청'
    : requestedBy == myId
    ? '요청 취소'
    : '확정 승인';

/// 받은 신청 카드의 상태 배지
String confirmStatusBadge({
  required String myId,
  required String? requestedBy,
}) => requestedBy == null
    ? '수락함'
    : requestedBy == myId
    ? '승인 대기'
    : '확정 요청 받음';

void _snack(ScaffoldMessengerState messenger, String text) =>
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

/// 2단계 최종 확정 처리 (현황 화면과 쪽지 화면에서 함께 사용).
/// - 요청 전: 상대에게 확정 요청을 보낸다 (1단계)
/// - 내가 요청함: 요청을 취소할 수 있다
/// - 상대가 요청함: 승인하면 최종 확정(2단계), 거절하면 요청이 사라진다
/// 상태가 바뀌었으면 true를 반환한다.
Future<bool> handleRoommateConfirm({
  required BuildContext context,
  required String myId,
  required String myName,
  required String partnerId,
  required String partnerName,
  required String? requestedBy,
  bool closed = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);

  Future<void> system(String text) => UserStorageService.sendChatMessage(
    myId: myId,
    myName: myName,
    partnerId: partnerId,
    system: true,
    text: text,
  );

  // ---- 내가 보낸 요청 → 취소
  if (requestedBy == myId) {
    final cancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '확정 요청 취소',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text('확정 요청을 취소할까요?', style: const TextStyle(height: 1.45)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('계속 기다리기'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('요청 취소'),
          ),
        ],
      ),
    );
    if (cancel != true) return false;
    try {
      await UserStorageService.clearConfirmRequest(partnerId: partnerId);
      await system('$myName님이 확정 요청을 취소했어요.');
      _snack(messenger, '확정 요청을 취소했어요.');
    } catch (e) {
      _snack(messenger, '취소하지 못했어요. ${friendlyError(e)}');
    }
    return true;
  }

  // ---- 상대가 보낸 요청 → 승인 또는 거절
  if (requestedBy == partnerId) {
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '확정 요청 승인',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          closed ? '신청 기간이 끝나 거절만 할 수 있어요.' : '$partnerName님과 룸메이트로 확정할까요?',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'reject'),
            child: const Text('거절'),
          ),
          if (!closed)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'approve'),
              child: const Text('승인'),
            ),
        ],
      ),
    );
    if (answer == null) return false;

    if (answer == 'reject') {
      try {
        await UserStorageService.clearConfirmRequest(partnerId: partnerId);
        await system('$myName님이 확정 요청을 거절했어요.');
        _snack(messenger, '확정 요청을 거절했어요.');
      } catch (e) {
        _snack(messenger, '거절하지 못했어요. ${friendlyError(e)}');
      }
      return true;
    }

    final ConfirmMatchResult result;
    try {
      result = await UserStorageService.confirmMatch(partnerId: partnerId);
    } catch (e) {
      _snack(messenger, '확정하지 못했어요. ${friendlyError(e)}');
      return false;
    }
    switch (result) {
      case ConfirmMatchResult.success:
        await system('🎉 룸메이트로 확정됐어요!');
        _snack(messenger, '룸메이트 확정 완료!');
        return true;
      case ConfirmMatchResult.iAmAlreadyMatched:
        _snack(messenger, '이미 룸메이트가 확정돼 있어요.');
        return true;
      case ConfirmMatchResult.partnerAlreadyMatched:
        _snack(messenger, '$partnerName님은 이미 확정됐어요.');
        return true;
      case ConfirmMatchResult.notAccepted:
        _snack(messenger, '신청이 아직 수락되지 않았어요.');
        return true;
      case ConfirmMatchResult.notRequested:
        _snack(messenger, '확정 요청이 취소됐어요.');
        return true;
      case ConfirmMatchResult.noProfile:
        _snack(messenger, '먼저 프로필을 등록해 주세요.');
        return false;
    }
  }

  // ---- 요청 전 → 확정 요청 보내기 (1단계)
  if (!context.mounted) return false;
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('확정 요청', style: TextStyle(fontWeight: FontWeight.w800)),
      content: Text(
        '$partnerName님에게 확정을 요청할까요?',
        style: const TextStyle(height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('요청'),
        ),
      ],
    ),
  );
  if (send != true) return false;

  final ConfirmRequestResult result;
  try {
    result = await UserStorageService.requestConfirm(partnerId: partnerId);
  } catch (e) {
    _snack(messenger, '요청하지 못했어요. ${friendlyError(e)}');
    return false;
  }
  switch (result) {
    case ConfirmRequestResult.requested:
      await system('$myName님이 확정을 요청했어요.');
      _snack(messenger, '확정 요청을 보냈어요.');
      return true;
    case ConfirmRequestResult.alreadyRequested:
      _snack(messenger, '이미 확정 요청을 보냈어요.');
      return true;
    case ConfirmRequestResult.partnerRequested:
      _snack(messenger, '상대가 먼저 요청했어요. [확정 승인]을 눌러 주세요.');
      return true;
    case ConfirmRequestResult.iAmAlreadyMatched:
      _snack(messenger, '이미 룸메이트가 확정돼 있어요.');
      return true;
    case ConfirmRequestResult.partnerAlreadyMatched:
      _snack(messenger, '$partnerName님은 이미 확정됐어요.');
      return true;
    case ConfirmRequestResult.notAccepted:
      _snack(messenger, '신청이 수락돼야 요청할 수 있어요.');
      return true;
  }
}
