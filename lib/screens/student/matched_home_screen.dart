import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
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
              const Spacer(),
              // 확정 후에는 쪽지함 하나만 둔다 (룸메이트와의 쪽지도 여기서 연다)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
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
                icon: const Icon(Icons.mail_outline_rounded),
                label: const Text('쪽지함'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
