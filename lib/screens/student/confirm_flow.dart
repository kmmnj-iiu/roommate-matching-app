import 'dart:async';

import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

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
    messenger.showSnackBar(SnackBar(content: Text(text)));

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
        content: Text(
          '$partnerName님의 승인을 기다리는 중이에요.\n확정 요청을 취소할까요?',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('계속 기다리기'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('요청 취소'),
          ),
        ],
      ),
    );
    if (cancel != true) return false;
    try {
      await UserStorageService.clearConfirmRequest(partnerId: partnerId);
      await system('$myName님이 최종 룸메이트 확정 요청을 취소했습니다.');
      _snack(messenger, '확정 요청을 취소했어요.');
    } catch (e) {
      _snack(messenger, '요청 취소에 실패했습니다: ${friendlyError(e)}');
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
          '$partnerName님이 최종 룸메이트 확정을 요청했어요.\n\n'
          '• 승인하면 바로 최종 룸메이트로 확정됩니다.\n'
          '• 확정 후에는 다른 사람과 중복 확정할 수 없습니다.\n'
          '• 두 사람은 다른 학생의 추천 목록에서 제외됩니다.'
          '${closed ? '\n\n신청 기간이 끝나서 지금은 거절만 할 수 있어요.' : ''}',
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
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, 'approve'),
              child: const Text('승인하고 확정'),
            ),
        ],
      ),
    );
    if (answer == null) return false;

    if (answer == 'reject') {
      try {
        await UserStorageService.clearConfirmRequest(partnerId: partnerId);
        await system('$myName님이 최종 룸메이트 확정 요청을 거절했습니다. 쪽지로 더 이야기해 보세요.');
        _snack(messenger, '확정 요청을 거절했어요.');
      } catch (e) {
        _snack(messenger, '거절에 실패했습니다: ${friendlyError(e)}');
      }
      return true;
    }

    final ConfirmMatchResult result;
    try {
      result = await UserStorageService.confirmMatch(
        partnerId: partnerId,
        partnerName: partnerName,
      );
    } catch (e) {
      _snack(messenger, '확정에 실패했습니다: ${friendlyError(e)}');
      return false;
    }
    switch (result) {
      case ConfirmMatchResult.success:
        await system(
          '🎉 $partnerName님의 확정 요청을 $myName님이 승인해 최종 룸메이트로 확정되었습니다.',
        );
        _snack(messenger, '$partnerName님과 최종 룸메이트 확정 완료!');
        return true;
      case ConfirmMatchResult.iAmAlreadyMatched:
        _snack(messenger, '이미 다른 사람과 최종 룸메이트로 확정되어 있습니다.');
        return true;
      case ConfirmMatchResult.partnerAlreadyMatched:
        _snack(messenger, '$partnerName님은 이미 다른 사람과 룸메이트로 확정되었습니다.');
        return true;
      case ConfirmMatchResult.notAccepted:
        _snack(messenger, '두 사람 사이의 룸메이트 신청이 수락된 상태가 아니에요.');
        return true;
      case ConfirmMatchResult.notRequested:
        _snack(messenger, '$partnerName님의 확정 요청이 취소되었어요.');
        return true;
      case ConfirmMatchResult.noProfile:
        _snack(messenger, '먼저 내 프로필을 등록해 주세요.');
        return false;
    }
  }

  // ---- 요청 전 → 확정 요청 보내기 (1단계)
  if (!context.mounted) return false;
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(
        '최종 룸메이트 확정 요청',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Text(
        '$partnerName님에게 최종 룸메이트 확정을 요청할까요?\n\n'
        '• $partnerName님이 승인하면 최종 룸메이트로 확정됩니다.\n'
        '• 승인 전까지는 요청을 취소할 수 있어요.\n'
        '• 확정 후에는 다른 사람과 중복 확정할 수 없습니다.',
        style: const TextStyle(height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('확정 요청 보내기'),
        ),
      ],
    ),
  );
  if (send != true) return false;

  final ConfirmRequestResult result;
  try {
    result = await UserStorageService.requestConfirm(partnerId: partnerId);
  } catch (e) {
    _snack(messenger, '확정 요청에 실패했습니다: ${friendlyError(e)}');
    return false;
  }
  switch (result) {
    case ConfirmRequestResult.requested:
      await system('$myName님이 최종 룸메이트 확정을 요청했습니다. $partnerName님이 승인하면 확정됩니다.');
      _snack(messenger, '$partnerName님에게 확정 요청을 보냈어요. 승인을 기다려 주세요.');
      return true;
    case ConfirmRequestResult.alreadyRequested:
      _snack(messenger, '이미 확정 요청을 보냈어요. $partnerName님의 승인을 기다려 주세요.');
      return true;
    case ConfirmRequestResult.partnerRequested:
      _snack(messenger, '$partnerName님이 먼저 확정을 요청했어요. [확정 승인]을 눌러 주세요.');
      return true;
    case ConfirmRequestResult.iAmAlreadyMatched:
      _snack(messenger, '이미 다른 사람과 최종 룸메이트로 확정되어 있습니다.');
      return true;
    case ConfirmRequestResult.partnerAlreadyMatched:
      _snack(messenger, '$partnerName님은 이미 다른 사람과 룸메이트로 확정되었습니다.');
      return true;
    case ConfirmRequestResult.notAccepted:
      _snack(messenger, '$partnerName님이 룸메이트 신청을 수락해야 확정을 요청할 수 있어요.');
      return true;
  }
}
