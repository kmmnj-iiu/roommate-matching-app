import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/student/entry_gate.dart';
import 'package:dorm_mate/screens/teacher/teacher_login_page.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 0. 앱 첫 화면: 학생은 가운데 버튼으로 로그인, 관리자는 오른쪽 위 '관리자'로 들어간다
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 관리자 입구는 로그아웃 버튼처럼 오른쪽 위에 작게 둔다
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TeacherLoginPage()),
              );
            },
            child: const Text(
              '관리자',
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
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              Center(
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.blue.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.meeting_room_rounded,
                    color: AppColors.blue,
                    size: 46,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'ROOMFIT',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.blue,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '나와 딱 맞는\n기숙사 룸메이트, Dorm Mate',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  height: 1.35,
                  letterSpacing: -0.6,
                ),
              ),
              const Spacer(flex: 4),
              // 학생 시작 버튼: 예전 '내 정보 등록하고 시작하기'와 같은 자리·크기 (화면 맨 아래)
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
                onPressed: () {
                  Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const EntryGate()));
                },
                icon: const Icon(Icons.login_rounded),
                label: const Text('학번으로 로그인'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
