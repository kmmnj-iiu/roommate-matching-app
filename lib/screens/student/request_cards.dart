import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/student/confirm_flow.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 신청 현황 화면의 카드들. 상태 계산과 실제 동작(수락·취소·확정…)은 화면이 하고,
/// 카드는 받은 값으로 그리기만 한다.

/// 받은 신청 카드 (나도 신청했으면 '서로 신청' 한 장으로 합쳐 보인다)
class ReceivedRequestCard extends StatelessWidget {
  final String sender; // 상대 닉네임
  final bool isMutual; // 나도 이 학생에게 신청했는지
  final bool isAccepted; // 둘 중 한 신청이라도 수락됐는지
  final String? requestedBy; // 확정 요청을 보낸 학번
  final bool isConfirmedPartner; // 이미 이 학생과 확정됐는지
  final String myId;
  final bool isMatched; // 내가 누군가와 확정됐는지
  final bool closed; // 신청 기간이 끝났는지
  final VoidCallback onOpenProfile;
  final VoidCallback onCancelMine;
  final ValueChanged<bool> onRespond; // true = 수락, false = 거절
  final VoidCallback onChat;
  final VoidCallback onConfirm;

  const ReceivedRequestCard({
    super.key,
    required this.sender,
    required this.isMutual,
    required this.isAccepted,
    required this.requestedBy,
    required this.isConfirmedPartner,
    required this.myId,
    required this.isMatched,
    required this.closed,
    required this.onOpenProfile,
    required this.onCancelMine,
    required this.onRespond,
    required this.onChat,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return RequestCard(
      highlighted: isConfirmedPartner,
      onTap: onOpenProfile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    StudentAvatar(name: sender),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isMutual ? '$sender님과 서로 신청' : '$sender님의 신청',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isConfirmedPartner
                      ? AppColors.lightBlue
                      : (isAccepted
                            ? AppColors.lightBlue
                            : AppColors.cautionLight),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isConfirmedPartner
                      ? '매칭 확정됨'
                      : (isAccepted
                            ? confirmStatusBadge(
                                myId: myId,
                                requestedBy: requestedBy,
                              )
                            : '확인 대기'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isConfirmedPartner
                        ? AppColors.blue
                        : (isAccepted ? AppColors.blue : AppColors.caution),
                  ),
                ),
              ),
            ],
          ),
          if (isMutual && !isMatched && !closed)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancelMine,
                child: const Text('내 신청 취소'),
              ),
            ),
          const SizedBox(height: 12),
          // 대기 중인 신청: 거절 / 수락
          if (!isAccepted)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isMatched ? null : () => onRespond(false),
                    child: const Text('거절'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: (isMatched || closed)
                        ? null
                        : () => onRespond(true),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('수락'),
                  ),
                ),
              ],
            )
          // 수락한 신청: 쪽지 / 룸메 확정
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lightBlue,
                      foregroundColor: AppColors.blue,
                    ),
                    onPressed: onChat,
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                    ),
                    label: const Text('쪽지'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: (isMatched || (closed && requestedBy == null))
                        ? null
                        : onConfirm,
                    icon: const Icon(Icons.handshake_rounded, size: 16),
                    label: Text(
                      isConfirmedPartner
                          ? '확정 완료'
                          : (isMatched || (closed && requestedBy == null))
                          ? '확정 불가'
                          : confirmButtonLabel(
                              myId: myId,
                              requestedBy: requestedBy,
                            ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 보낸 신청 카드
class SentRequestCard extends StatelessWidget {
  final String name; // 상대 닉네임
  final String statusText; // 이름 아래 한 줄 상태
  final String confirmLabel; // 확정 버튼 글자
  final bool canConfirm;
  final bool isConfirmedPartner;
  final bool isRejected;
  final bool isClosedRequest; // 다른 확정 때문에 자동 종료된 신청
  final bool isMatched;
  final bool closed;
  final VoidCallback onOpenProfile;
  final VoidCallback onCancel;
  final VoidCallback onChat;
  final VoidCallback onConfirm;

  const SentRequestCard({
    super.key,
    required this.name,
    required this.statusText,
    required this.confirmLabel,
    required this.canConfirm,
    required this.isConfirmedPartner,
    required this.isRejected,
    required this.isClosedRequest,
    required this.isMatched,
    required this.closed,
    required this.onOpenProfile,
    required this.onCancel,
    required this.onChat,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return RequestCard(
      highlighted: isConfirmedPartner,
      onTap: onOpenProfile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StudentAvatar(name: name),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        color: isConfirmedPartner
                            ? AppColors.blue
                            : (isRejected || isClosedRequest)
                            ? AppColors.danger
                            : AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isMatched && !closed)
                IconButton(
                  tooltip: '신청 취소',
                  onPressed: onCancel,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.muted,
                    size: 20,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lightBlue,
                    foregroundColor: AppColors.blue,
                  ),
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  label: const Text('쪽지'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: canConfirm ? onConfirm : null,
                  icon: const Icon(Icons.handshake_rounded, size: 16),
                  label: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 신청 카드 한 장. 카드의 버튼이 아닌 곳을 누르면 [onTap](학생 프로필 모달)이 열린다
class RequestCard extends StatelessWidget {
  final bool highlighted; // 최종 확정된 상대면 파란 테두리
  final VoidCallback onTap;
  final Widget child;

  const RequestCard({
    super.key,
    required this.highlighted,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: highlighted ? AppColors.blue : AppColors.border,
            width: highlighted ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}

/// 학생 이름 첫 글자 원
class StudentAvatar extends StatelessWidget {
  final String name;

  const StudentAvatar({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: AppColors.lightBlue,
      child: Text(
        name.isNotEmpty ? name[0] : '?',
        style: const TextStyle(
          fontSize: 13,
          color: AppColors.blue,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
