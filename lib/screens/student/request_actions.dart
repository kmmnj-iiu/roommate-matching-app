// 확인 창(AlertDialog) 등 Flutter 위젯을 쓰기 위해 가져온다
import 'package:flutter/material.dart';

// AcceptedRequestCancelException을 쓰기 위해 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 신청 보내기/취소 서비스를 쓰기 위해 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';

/// 룸메이트 신청 보내기/취소 (추천 결과·신청 현황 화면 공용).
///
/// 상대가 이미 수락한 신청을 취소하려 하면 확인 창을 띄우고, 확인한 경우에만 취소한다.
/// 반환값: 내가 신청한 상대 학번 목록. 사용자가 취소 확인 창에서 그만두면 null.
/// 그 밖의 오류(마감, 확정 요청 진행 중 등)는 그대로 던진다.
Future<Set<String>?> toggleRoommateRequest(
  // 확인 창을 띄울 화면의 context
  BuildContext context, {
  // 신청할(또는 취소할) 상대 학번
  required String targetId,
  // 상대 닉네임 (신청 문서에 표시용으로 저장)
  required String targetName,
}) async {
  // 먼저 그냥 신청/취소를 시도한다
  try {
    // 성공하면 바뀐 '내가 신청한 학번 목록'을 돌려준다
    return await UserStorageService.toggleLikedRoommate(
      // 상대 학번
      targetId: targetId,
      // 상대 닉네임
      targetName: targetName,
    );
    // 이미 수락된 신청을 취소하려 하면 서비스가 이 예외를 던진다
  } on AcceptedRequestCancelException {
    // 기다리는 동안 화면이 닫혔으면 아무것도 하지 않는다
    if (!context.mounted) return null;
    // 정말 취소할지 묻는 확인 창을 띄우고 결과(true/false)를 기다린다
    final ok = await showDialog<bool>(
      // 창을 띄울 화면
      context: context,
      // 확인 창 모양
      builder: (ctx) => AlertDialog(
        // 창 제목
        title: const Text(
          // 제목 글자
          '수락된 신청 취소',
          // 굵게
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        // 창 본문
        content: Text(
          // 안내 문구
          '이미 수락된 신청이에요. 취소할까요?',
          // 줄 간격을 조금 넓힌다
          style: const TextStyle(height: 1.45),
        ),
        // 아래쪽 버튼들
        actions: [
          // 취소하지 않는 버튼
          TextButton(
            // 누르면 false를 돌려주며 창을 닫는다
            onPressed: () => Navigator.pop(ctx, false),
            // 버튼 글자
            child: const Text('그대로 두기'),
          ),
          // 취소를 확정하는 버튼
          FilledButton(
            // 누르면 true를 돌려주며 창을 닫는다
            onPressed: () => Navigator.pop(ctx, true),
            // 버튼 글자
            child: const Text('신청 취소'),
          ),
        ],
      ),
    );
    // '신청 취소'를 누르지 않았으면(바깥 터치 포함) 그만둔다
    if (ok != true) return null;
    // 확인했으니 수락된 신청도 취소하도록 다시 요청한다
    return UserStorageService.toggleLikedRoommate(
      // 상대 학번
      targetId: targetId,
      // 상대 닉네임
      targetName: targetName,
      // 수락된 신청 취소를 허락한다는 표시
      confirmCancelAccepted: true,
    );
  }
}
