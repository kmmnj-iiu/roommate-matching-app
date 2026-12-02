import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 룸메이트 신청 보내기/취소 (추천 결과·친구 신청·신청 현황 화면 공용).
///
/// 상대가 이미 수락한 신청을 취소하려 하면 확인 창을 띄우고, 확인한 경우에만 취소한다.
/// 반환값: 내가 신청한 상대 학번 목록. 사용자가 취소 확인 창에서 그만두면 null.
/// 그 밖의 오류(마감, 확정 요청 진행 중 등)는 그대로 던진다.
Future<Set<String>?> toggleRoommateRequest(
  BuildContext context, {
  required String targetId,
  required String targetName,
}) async {
  try {
    return await UserStorageService.toggleLikedRoommate(
      targetId: targetId,
      targetName: targetName,
    );
  } on AcceptedRequestCancelException {
    if (!context.mounted) return null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '수락된 신청 취소',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '$targetName님이 이미 수락한 신청이에요.\n\n'
          '취소하면 $targetName님과는 다시 신청하고 수락받아야 확정할 수 있어요. '
          '$targetName님에게는 쪽지로 취소 안내가 전달돼요.\n\n신청을 취소할까요?',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('그대로 두기'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('신청 취소'),
          ),
        ],
      ),
    );
    if (ok != true) return null;
    return UserStorageService.toggleLikedRoommate(
      targetId: targetId,
      targetName: targetName,
      confirmCancelAccepted: true,
    );
  }
}
