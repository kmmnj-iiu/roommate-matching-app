// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// StudentRef(학번 + 이름)를 쓰기 위해 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 쪽지함(신청 현황) 화면을 가져온다
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 최종 룸메이트가 확정된 학생의 홈 화면 (룸메 추천받기·신청 기능 사용 불가)
class MatchedHomeScreen extends StatelessWidget {
  // 내 학번
  final String myId;
  // 내 이름
  final String myName;
  // 확정된 룸메이트 (실명·학번)
  final StudentRef partner;
  // 쪽지함에서 돌아왔을 때 할 일 (상태 다시 확인)
  final Future<void> Function() onReturnFromStatus;
  // 로그아웃 버튼을 눌렀을 때 할 일
  final Future<void> Function() onSignedOut;

  // 생성자: 모든 값을 받는다
  const MatchedHomeScreen({
    // 위젯 키
    super.key,
    // 내 학번
    required this.myId,
    // 내 이름
    required this.myName,
    // 룸메이트
    required this.partner,
    // 쪽지함 복귀 처리
    required this.onReturnFromStatus,
    // 로그아웃 처리
    required this.onSignedOut,
  });

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 룸메이트 실명
    final partnerName = partner.name;
    // 기본 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(
        // 앱 로고 + 이름
        title: const AppBrandTitle(),
        // 오른쪽 버튼들
        actions: [
          // 로그아웃 글자 버튼
          TextButton(
            // 누르면 로그아웃
            onPressed: onSignedOut,
            // 버튼 글자
            child: const Text(
              // 글자
              '로그아웃',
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
      // 본문 (노치·상태바 피하기)
      body: SafeArea(
        // 화면을 채우고, 넘치면 스크롤되는 세로 배치
        child: ScrollFillColumn(
          // 바깥 여백
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          // 가로로 꽉 채우기
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // 내용
          children: [
            // 위쪽 빈 공간 (가운데로 밀기)
            const Spacer(),
            // 확인 표시 아이콘
            const Icon(Icons.verified_rounded, size: 64, color: AppColors.blue),
            // 간격
            const SizedBox(height: 18),
            // 축하 문구
            Text(
              // 글자
              '룸메이트가 정해졌어요!',
              // 가운데 정렬
              textAlign: TextAlign.center,
              // 화면 제목 크기
              style: const TextStyle(
                // 크기 22
                fontSize: 22,
                // 아주 굵게
                fontWeight: FontWeight.w800,
                // 기본 글자색
                color: AppColors.text,
                // 줄 간격
                height: 1.35,
              ),
            ),
            // 간격
            const SizedBox(height: 14),
            // 확정된 뒤에만 서로의 실명·학번을 공개한다 (신청 단계에서는 닉네임만 보임)
            Center(
              // 룸메이트 이름·학번 알약
              child: InfoPill(text: '룸메이트 $partnerName · 학번 ${partner.id}'),
            ),
            // 아래쪽 빈 공간 (버튼을 맨 아래로)
            const Spacer(),
            // 확정 후에는 쪽지함 하나만 둔다 (룸메이트와의 쪽지도 여기서 연다)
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
              onPressed: () async {
                // 쪽지함 화면으로 이동하고 돌아올 때까지 기다린다
                await Navigator.of(context).push(
                  // 일반 화면 전환
                  MaterialPageRoute(
                    // 쪽지함 화면
                    builder: (_) => const RoommateStatusScreen(),
                  ),
                );
                // 돌아오면 상태를 다시 확인한다
                await onReturnFromStatus();
              },
              // 편지 아이콘
              icon: const Icon(Icons.mail_outline_rounded),
              // 버튼 글자
              label: const Text('쪽지함'),
            ),
          ],
        ),
      ),
    );
  }
}
