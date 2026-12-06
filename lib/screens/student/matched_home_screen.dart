import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/roommate_chat_screen.dart';
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 최종 룸메이트가 확정된 학생의 홈 화면 (룸메 추천받기·신청 기능 사용 불가)
class MatchedHomeScreen extends StatelessWidget {
  final String myId;
  final String myName;
  final StudentRef partner;
  final Future<void> Function() onReturnFromStatus;
  final Future<void> Function() onSignedOut;

  const MatchedHomeScreen({
    super.key,
    required this.myId,
    required this.myName,
    required this.partner,
    required this.onReturnFromStatus,
    required this.onSignedOut,
  });

  @override
  Widget build(BuildContext context) {
    final partnerName = partner.name;
    return Scaffold(
      appBar: AppBar(
        title: const AppBrandTitle(),
        actions: [
          TextButton(
            onPressed: onSignedOut,
            child: const Text(
              '로그아웃',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(
                Icons.verified_rounded,
                size: 64,
                color: AppColors.blue,
              ),
              const SizedBox(height: 18),
              Text(
                '$myName님은 $partnerName님과\n최종 룸메이트로 확정되었습니다',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              // 확정된 뒤에만 서로의 실명·학번을 공개한다 (신청 단계에서는 닉네임만 보임)
              Center(
                child: InfoPill(text: '룸메이트 $partnerName · 학번 ${partner.id}'),
              ),
              const SizedBox(height: 12),
              const Text(
                '매칭이 끝나서 룸메이트 추천과 새로운 신청은 더 이상 이용할 수 없습니다.\n'
                '확정된 룸메이트와의 쪽지는 계속 주고받을 수 있어요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.muted,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RoommateChatScreen(
                        myId: myId,
                        myName: myName,
                        partnerId: partner.id,
                        partnerName: partnerName,
                      ),
                    ),
                  );
                  await onReturnFromStatus();
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: Text('$partnerName님과 쪽지하기'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RoommateStatusScreen(),
                    ),
                  );
                  await onReturnFromStatus();
                },
                icon: const Icon(Icons.mark_email_unread_outlined),
                label: const Text('룸메이트 신청 현황 · 쪽지함'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('첫 화면으로 돌아가기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
