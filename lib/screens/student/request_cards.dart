// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 확정 버튼·배지 글자 함수를 가져온다
import 'package:dorm_mate/screens/student/confirm_flow.dart';
// 공통 색상을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 신청 현황 화면의 카드들. 상태 계산과 실제 동작(수락·취소·확정…)은 화면이 하고,
/// 카드는 받은 값으로 그리기만 한다.

/// 받은 신청 카드 (나도 신청했으면 '서로 신청' 한 장으로 합쳐 보인다)
class ReceivedRequestCard extends StatelessWidget {
  // 보낸 사람 닉네임
  final String sender; // 상대 닉네임
  // 서로 신청했는지
  final bool isMutual; // 나도 이 학생에게 신청했는지
  // 수락됐는지
  final bool isAccepted; // 둘 중 한 신청이라도 수락됐는지
  // 확정 요청을 보낸 사람
  final String? requestedBy; // 확정 요청을 보낸 학번
  // 이 사람과 확정됐는지
  final bool isConfirmedPartner; // 이미 이 학생과 확정됐는지
  // 내 학번 (확정 요청 주체 비교용)
  final String myId;
  // 내가 확정됐는지
  final bool isMatched; // 내가 누군가와 확정됐는지
  // 마감됐는지
  final bool closed; // 신청 기간이 끝났는지
  // 카드를 누르면 프로필 열기
  final VoidCallback onOpenProfile;
  // 내가 보낸 신청 취소
  final VoidCallback onCancelMine;
  // 수락/거절
  final ValueChanged<bool> onRespond; // true = 수락, false = 거절
  // 쪽지 열기
  final VoidCallback onChat;
  // 확정 버튼
  final VoidCallback onConfirm;

  // 생성자: 모든 값을 받는다
  const ReceivedRequestCard({
    // 위젯 키
    super.key,
    // 닉네임
    required this.sender,
    // 서로 신청
    required this.isMutual,
    // 수락됨
    required this.isAccepted,
    // 확정 요청자
    required this.requestedBy,
    // 확정 상대인지
    required this.isConfirmedPartner,
    // 내 학번
    required this.myId,
    // 내가 확정됐는지
    required this.isMatched,
    // 마감
    required this.closed,
    // 프로필 열기
    required this.onOpenProfile,
    // 내 신청 취소
    required this.onCancelMine,
    // 수락/거절
    required this.onRespond,
    // 쪽지
    required this.onChat,
    // 확정
    required this.onConfirm,
  });

  // 카드를 그린다
  @override
  Widget build(BuildContext context) {
    // 공통 카드 틀
    return RequestCard(
      // 확정 상대면 파란 테두리
      highlighted: isConfirmedPartner,
      // 카드를 누르면 프로필
      onTap: onOpenProfile,
      // 카드 내용 (세로)
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 첫 줄: 이름 + 상태 배지
          Row(
            // 양 끝으로 벌리기
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            // 줄 내용
            children: [
              // 남는 너비를 이름 쪽에
              Expanded(
                // 아바타 + 이름
                child: Row(
                  // 줄 내용
                  children: [
                    // 이름 첫 글자 원
                    StudentAvatar(name: sender),
                    // 간격
                    const SizedBox(width: 8),
                    // 이름이 길면 줄이도록
                    Expanded(
                      // 닉네임
                      child: Text(
                        // 닉네임 글자
                        sender,
                        // 한 줄만
                        maxLines: 1,
                        // 넘치면 ...
                        overflow: TextOverflow.ellipsis,
                        // 글자 모양
                        style: const TextStyle(
                          // 크기 16
                          fontSize: 16,
                          // 아주 굵게
                          fontWeight: FontWeight.w800,
                          // 기본 글자색
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 간격
              const SizedBox(width: 6),
              // 상태 배지 상자
              Container(
                // 안쪽 여백
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                // 배지 꾸미기
                decoration: BoxDecoration(
                  // 배경색: 확정·수락은 연한 파랑, 대기는 연한 주황
                  color: isConfirmedPartner
                      ? AppColors.lightBlue
                      : (isAccepted
                            ? AppColors.lightBlue
                            : AppColors.cautionLight),
                  // 둥근 모서리
                  borderRadius: BorderRadius.circular(8),
                ),
                // 배지 글자
                child: Text(
                  // 확정됨 / 확정 진행 상태 / 확인 대기
                  isConfirmedPartner
                      ? '매칭 확정됨'
                      : (isAccepted
                            ? confirmStatusBadge(
                                // 내 학번
                                myId: myId,
                                // 확정 요청자
                                requestedBy: requestedBy,
                              )
                            : '확인 대기'),
                  // 배지 글자 모양
                  style: TextStyle(
                    // 크기 12
                    fontSize: 12,
                    // 굵게
                    fontWeight: FontWeight.w700,
                    // 글자색: 확정·수락은 파랑, 대기는 주황
                    color: isConfirmedPartner
                        ? AppColors.blue
                        : (isAccepted ? AppColors.blue : AppColors.caution),
                  ),
                ),
              ),
            ],
          ),
          // 서로 신청이고, 확정 전이고, 마감 전이면
          if (isMutual && !isMatched && !closed)
            // 오른쪽 정렬
            Align(
              // 오른쪽 가운데
              alignment: Alignment.centerRight,
              // '내 신청 취소' 글자 버튼
              child: TextButton(
                // 누르면 내 신청 취소
                onPressed: onCancelMine,
                // 버튼 글자
                child: const Text('내 신청 취소'),
              ),
            ),
          // 간격
          const SizedBox(height: 12),
          // 대기 중인 신청: 거절 / 수락
          if (!isAccepted)
            // 버튼 두 개 가로 배치
            Row(
              // 버튼들
              children: [
                // 반반 너비
                Expanded(
                  // 거절 버튼 (테두리만)
                  child: OutlinedButton(
                    // 내가 확정됐으면 비활성, 아니면 거절
                    onPressed: isMatched ? null : () => onRespond(false),
                    // 버튼 글자
                    child: const Text('거절'),
                  ),
                ),
                // 간격
                const SizedBox(width: 8),
                // 반반 너비
                Expanded(
                  // 수락 버튼 (채워진)
                  child: FilledButton.icon(
                    // 확정됐거나 마감이면 비활성
                    onPressed: (isMatched || closed)
                        ? null
                        // 아니면 수락
                        : () => onRespond(true),
                    // 체크 아이콘
                    icon: const Icon(Icons.check_rounded, size: 16),
                    // 버튼 글자
                    label: const Text('수락'),
                  ),
                ),
              ],
            )
          // 수락한 신청: 쪽지 / 룸메 확정
          else
            // 버튼 두 개 가로 배치
            Row(
              // 버튼들
              children: [
                // 반반 너비
                Expanded(
                  // 쪽지 버튼 (연한 파랑)
                  child: FilledButton.tonalIcon(
                    // 색 지정
                    style: FilledButton.styleFrom(
                      // 연한 파랑 배경
                      backgroundColor: AppColors.lightBlue,
                      // 파란 글자
                      foregroundColor: AppColors.blue,
                    ),
                    // 누르면 쪽지 화면
                    onPressed: onChat,
                    // 말풍선 아이콘
                    icon: const Icon(
                      // 아이콘 모양
                      Icons.chat_bubble_outline_rounded,
                      // 크기
                      size: 16,
                    ),
                    // 버튼 글자
                    label: const Text('쪽지'),
                  ),
                ),
                // 간격
                const SizedBox(width: 6),
                // 반반 너비
                Expanded(
                  // 확정 버튼
                  child: FilledButton.icon(
                    // 내가 확정됐거나, 마감인데 진행 중인 요청도 없으면 비활성
                    onPressed: (isMatched || (closed && requestedBy == null))
                        ? null
                        // 아니면 확정 처리
                        : onConfirm,
                    // 악수 아이콘
                    icon: const Icon(Icons.handshake_rounded, size: 16),
                    // 버튼 글자
                    label: Text(
                      // 확정 상대면 '확정 완료'
                      isConfirmedPartner
                          ? '확정 완료'
                          // 확정 불가 상태면 '확정 불가'
                          : (isMatched || (closed && requestedBy == null))
                          ? '확정 불가'
                          // 그 밖에는 진행 상태에 맞는 글자
                          : confirmButtonLabel(
                              // 내 학번
                              myId: myId,
                              // 확정 요청자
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
  // 받는 사람 닉네임
  final String name; // 상대 닉네임
  // 상태 한 줄
  final String statusText; // 이름 아래 한 줄 상태
  // 확정 버튼 글자
  final String confirmLabel; // 확정 버튼 글자
  // 확정 버튼을 누를 수 있는지
  final bool canConfirm;
  // 이 사람과 확정됐는지
  final bool isConfirmedPartner;
  // 거절됐는지
  final bool isRejected;
  // 자동 종료됐는지
  final bool isClosedRequest; // 다른 확정 때문에 자동 종료된 신청
  // 내가 확정됐는지
  final bool isMatched;
  // 마감됐는지
  final bool closed;
  // 카드를 누르면 프로필
  final VoidCallback onOpenProfile;
  // 신청 취소
  final VoidCallback onCancel;
  // 쪽지 열기
  final VoidCallback onChat;
  // 확정 버튼
  final VoidCallback onConfirm;

  // 생성자: 모든 값을 받는다
  const SentRequestCard({
    // 위젯 키
    super.key,
    // 닉네임
    required this.name,
    // 상태 글자
    required this.statusText,
    // 확정 버튼 글자
    required this.confirmLabel,
    // 확정 가능
    required this.canConfirm,
    // 확정 상대인지
    required this.isConfirmedPartner,
    // 거절됨
    required this.isRejected,
    // 자동 종료됨
    required this.isClosedRequest,
    // 내가 확정됨
    required this.isMatched,
    // 마감
    required this.closed,
    // 프로필 열기
    required this.onOpenProfile,
    // 취소
    required this.onCancel,
    // 쪽지
    required this.onChat,
    // 확정
    required this.onConfirm,
  });

  // 카드를 그린다
  @override
  Widget build(BuildContext context) {
    // 공통 카드 틀
    return RequestCard(
      // 확정 상대면 파란 테두리
      highlighted: isConfirmedPartner,
      // 카드를 누르면 프로필
      onTap: onOpenProfile,
      // 카드 내용 (세로)
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 첫 줄: 아바타 + 이름/상태 + 취소 버튼
          Row(
            // 줄 내용
            children: [
              // 이름 첫 글자 원
              StudentAvatar(name: name),
              // 간격
              const SizedBox(width: 10),
              // 남는 너비를 이름 쪽에
              Expanded(
                // 이름과 상태를 세로로
                child: Column(
                  // 왼쪽 정렬
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 내용
                  children: [
                    // 닉네임
                    Text(
                      // 닉네임 글자
                      name,
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 16
                        fontSize: 16,
                        // 아주 굵게
                        fontWeight: FontWeight.w800,
                        // 기본 글자색
                        color: AppColors.text,
                      ),
                    ),
                    // 상태 한 줄
                    Text(
                      // 상태 글자
                      statusText,
                      // 글자 모양
                      style: TextStyle(
                        // 크기 12
                        fontSize: 12,
                        // 확정은 파랑, 거절·종료는 빨강, 그 밖은 회색
                        color: isConfirmedPartner
                            ? AppColors.blue
                            : (isRejected || isClosedRequest)
                            ? AppColors.danger
                            : AppColors.muted,
                        // 조금 굵게
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              // 확정 전이고 마감 전일 때만
              if (!isMatched && !closed)
                // X 아이콘 버튼
                IconButton(
                  // 길게 누르면 나오는 설명
                  tooltip: '신청 취소',
                  // 누르면 취소
                  onPressed: onCancel,
                  // X 아이콘
                  icon: const Icon(
                    // 아이콘 모양
                    Icons.close_rounded,
                    // 회색
                    color: AppColors.muted,
                    // 크기
                    size: 20,
                  ),
                ),
            ],
          ),
          // 간격
          const SizedBox(height: 12),
          // 버튼 두 개 가로 배치
          Row(
            // 버튼들
            children: [
              // 반반 너비
              Expanded(
                // 쪽지 버튼 (연한 파랑)
                child: FilledButton.tonalIcon(
                  // 색 지정
                  style: FilledButton.styleFrom(
                    // 연한 파랑 배경
                    backgroundColor: AppColors.lightBlue,
                    // 파란 글자
                    foregroundColor: AppColors.blue,
                  ),
                  // 누르면 쪽지 화면
                  onPressed: onChat,
                  // 말풍선 아이콘
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  // 버튼 글자
                  label: const Text('쪽지'),
                ),
              ),
              // 간격
              const SizedBox(width: 8),
              // 반반 너비
              Expanded(
                // 확정 버튼
                child: FilledButton.icon(
                  // 확정 가능할 때만 누를 수 있다
                  onPressed: canConfirm ? onConfirm : null,
                  // 악수 아이콘
                  icon: const Icon(Icons.handshake_rounded, size: 16),
                  // 버튼 글자 (화면이 계산해 준 값)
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
  // 강조(파란 테두리) 여부
  final bool highlighted; // 최종 확정된 상대면 파란 테두리
  // 카드를 눌렀을 때 할 일
  final VoidCallback onTap;
  // 카드 안 내용
  final Widget child;

  // 생성자
  const RequestCard({
    // 위젯 키
    super.key,
    // 강조 여부
    required this.highlighted,
    // 누름 처리
    required this.onTap,
    // 내용
    required this.child,
  });

  // 카드를 그린다
  @override
  Widget build(BuildContext context) {
    // 카드 아래 간격
    return Padding(
      // 아래 12
      padding: const EdgeInsets.only(bottom: 12),
      // 누름 효과를 위한 Material
      child: Material(
        // 카드 배경색
        color: AppColors.background,
        // 카드 모양
        shape: RoundedRectangleBorder(
          // 둥근 모서리
          borderRadius: BorderRadius.circular(14),
          // 테두리
          side: BorderSide(
            // 강조면 파랑, 아니면 연한 회색
            color: highlighted ? AppColors.blue : AppColors.border,
            // 강조면 조금 두껍게
            width: highlighted ? 1.5 : 1,
          ),
        ),
        // 누름 물결이 모서리 밖으로 나가지 않게
        clipBehavior: Clip.antiAlias,
        // 누를 수 있는 영역
        child: InkWell(
          // 누르면 onTap
          onTap: onTap,
          // 안쪽 여백 14를 두고 내용
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}

/// 학생 이름 첫 글자 원
class StudentAvatar extends StatelessWidget {
  // 이름 (첫 글자를 쓴다)
  final String name;

  // 생성자
  const StudentAvatar({super.key, required this.name});

  // 원을 그린다
  @override
  Widget build(BuildContext context) {
    // 동그란 아바타
    return CircleAvatar(
      // 반지름 16
      radius: 16,
      // 연한 파랑 배경
      backgroundColor: AppColors.lightBlue,
      // 가운데 글자
      child: Text(
        // 이름 첫 글자 (비어 있으면 '?')
        name.isNotEmpty ? name[0] : '?',
        // 글자 모양
        style: const TextStyle(
          // 크기 13
          fontSize: 13,
          // 파랑
          color: AppColors.blue,
          // 아주 굵게
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
