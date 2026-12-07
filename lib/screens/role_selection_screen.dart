// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 학생 입구(로그인 확인 → 등록 → 대시보드)를 가져온다
import 'package:dorm_mate/screens/student/entry_gate.dart';
// 관리자 로그인 화면을 가져온다
import 'package:dorm_mate/screens/teacher/teacher_login_page.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 0. 앱 첫 화면: 학생은 가운데 버튼으로 로그인, 관리자는 오른쪽 위 '관리자'로 들어간다
class RoleSelectionScreen extends StatelessWidget {
  // 생성자
  const RoleSelectionScreen({super.key});

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 기본 화면 틀
    return Scaffold(
      // 관리자 입구는 로그아웃 버튼처럼 오른쪽 위에 작게 둔다
      appBar: AppBar(
        // 첫 화면이라 뒤로가기 버튼을 자동으로 넣지 않는다
        automaticallyImplyLeading: false,
        // 오른쪽 버튼들
        actions: [
          // '관리자' 글자 버튼
          TextButton(
            // 누르면
            onPressed: () {
              // 관리자 로그인 화면으로 이동
              Navigator.of(context).push(
                // 관리자 로그인 화면
                MaterialPageRoute(builder: (_) => const TeacherLoginPage()),
              );
            },
            // 버튼 글자
            child: const Text(
              // 글자
              '관리자',
              // 회색, 조금 굵게
              style: TextStyle(
                // 회색
                color: AppColors.muted,
                // 조금 굵게
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // 오른쪽 끝 여백
          const SizedBox(width: 8),
        ],
      ),
      // 본문 (위쪽은 AppBar가 있으니 아래·옆만 안전 영역 처리)
      body: SafeArea(
        // 위쪽 안전 영역은 쓰지 않음
        top: false,
        // 화면을 채우고, 넘치면 스크롤되는 세로 배치
        child: ScrollFillColumn(
          // 바깥 여백
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          // 가로로 꽉 채우기
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // 내용
          children: [
            // 위쪽 빈 공간 (비율 3)
            const Spacer(flex: 3),
            // 가운데 정렬
            Center(
              // 앱 아이콘 상자
              child: Container(
                // 너비
                width: 92,
                // 높이
                height: 92,
                // 상자 꾸미기
                decoration: BoxDecoration(
                  // 흰 배경
                  color: Colors.white,
                  // 둥근 모서리
                  borderRadius: BorderRadius.circular(28),
                  // 연한 테두리
                  border: Border.all(color: AppColors.border),
                  // 은은한 파란 그림자
                  boxShadow: [
                    // 그림자 하나
                    BoxShadow(
                      // 아주 옅은 파랑
                      color: AppColors.blue.withValues(alpha: 0.08),
                      // 번짐 정도
                      blurRadius: 24,
                      // 아래쪽으로 10 내림
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                // 방 아이콘
                child: const Icon(
                  // 방문 모양 아이콘
                  Icons.meeting_room_rounded,
                  // 파랑
                  color: AppColors.blue,
                  // 크기
                  size: 46,
                ),
              ),
            ),
            // 간격
            const SizedBox(height: 28),
            // 가운데 정렬
            Center(
              // 'DORM MATE' 알약 배지
              child: Container(
                // 안쪽 여백
                padding: const EdgeInsets.symmetric(
                  // 좌우 12
                  horizontal: 12,
                  // 위아래 5
                  vertical: 5,
                ),
                // 배지 꾸미기
                decoration: BoxDecoration(
                  // 연한 파랑 배경
                  color: AppColors.lightBlue,
                  // 완전히 둥근 모서리
                  borderRadius: BorderRadius.circular(99),
                ),
                // 배지 글자
                child: const Text(
                  // 글자
                  'DORM MATE',
                  // 글자 모양
                  style: TextStyle(
                    // 크기 12
                    fontSize: 12,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 파랑
                    color: AppColors.blue,
                    // 글자 사이 간격
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
            // 간격
            const SizedBox(height: 16),
            // 큰 제목
            const Text(
              // 글자
              '나와 딱 맞는 룸메이트',
              // 가운데 정렬
              textAlign: TextAlign.center,
              // 첫 화면 큰 글자
              style: TextStyle(
                // 크기 26
                fontSize: 26,
                // 아주 굵게
                fontWeight: FontWeight.w800,
                // 기본 글자색
                color: AppColors.text,
                // 줄 간격
                height: 1.35,
                // 글자 사이를 조금 좁게
                letterSpacing: -0.6,
              ),
            ),
            // 아래쪽 빈 공간 (비율 4)
            const Spacer(flex: 4),
            // 학생 시작 버튼: 예전 '내 정보 등록하고 시작하기'와 같은 자리·크기 (화면 맨 아래)
            FilledButton.icon(
              // 버튼 모양
              style: FilledButton.styleFrom(
                // 높이 56, 가로 꽉
                minimumSize: const Size.fromHeight(56),
                // 둥근 모서리
                shape: RoundedRectangleBorder(
                  // 반지름 16
                  borderRadius: BorderRadius.circular(16),
                ),
                // 버튼 글자 모양
                textStyle: const TextStyle(
                  // 크기 16
                  fontSize: 16,
                  // 굵게
                  fontWeight: FontWeight.w700,
                ),
              ),
              // 누르면
              onPressed: () {
                // 학생 입구 화면으로 이동
                Navigator.of(context)
                    // 로그인 확인부터 시작하는 EntryGate
                    .push(MaterialPageRoute(builder: (_) => const EntryGate()));
              },
              // 로그인 아이콘
              icon: const Icon(Icons.login_rounded),
              // 버튼 글자
              label: const Text('학번으로 로그인'),
            ),
          ],
        ),
      ),
    );
  }
}
