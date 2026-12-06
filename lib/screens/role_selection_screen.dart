import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/student/entry_gate.dart';
import 'package:dorm_mate/screens/teacher/teacher_login_page.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 0. 앱 최초 진입 시 학생 / 선생님 역할을 선택하는 화면
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ScrollFillColumn(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          children: [
            const Spacer(flex: 3),
            const AppHero(
              badge: 'DORM MATE',
              title: '나와 딱 맞는\n기숙사 룸메이트, Dorm Mate',
              titleSize: 28,
            ),
            const SizedBox(height: 10),
            const Text(
              '이용하실 사용자 유형을 선택해 주세요',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(flex: 4),
            // 학생 시작 버튼
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const EntryGate()));
              },
              icon: const Icon(Icons.person_rounded),
              label: const Text('학생으로 시작하기'),
            ),
            const SizedBox(height: 10),
            // 선생님(관리자) 시작 버튼
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.text,
                side: const BorderSide(color: AppColors.border, width: 1.3),
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TeacherLoginPage()),
                );
              },
              icon: const Icon(
                Icons.admin_panel_settings_rounded,
                color: AppColors.blue,
              ),
              label: const Text('선생님(생활관 관리자)으로 시작하기'),
            ),
          ],
        ),
      ),
    );
  }
}
