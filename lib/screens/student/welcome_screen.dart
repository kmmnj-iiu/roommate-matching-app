import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/profile_register_screen.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 1. 미등록 학생 사용자를 위한 첫 화면
class WelcomeScreen extends StatelessWidget {
  final ValueChanged<RegisteredUserProfile> onRegistered;
  final Future<void> Function() onSignedOut;

  const WelcomeScreen({
    super.key,
    required this.onRegistered,
    required this.onSignedOut,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '학생 모드 · ${UserStorageService.currentStudentId ?? ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          SignOutButton(onPressed: onSignedOut),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ScrollFillColumn(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          children: [
            const Spacer(flex: 3),
            const AppHero(
              badge: 'STUDENT MODE',
              title: '생활 패턴을 등록하고\n나와 맞는 룸메이트를 찾아보세요',
            ),
            const Spacer(flex: 4),
            FilledButton(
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
                final result = await Navigator.of(context)
                    .push<RegisteredUserProfile>(
                      MaterialPageRoute(
                        builder: (_) => const ProfileRegisterScreen(),
                      ),
                    );
                if (result != null) {
                  onRegistered(result);
                }
              },
              child: const Text('내 정보 등록하고 시작하기'),
            ),
          ],
        ),
      ),
    );
  }
}
