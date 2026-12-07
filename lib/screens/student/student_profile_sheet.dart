// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 요일별 첫 수업 변환 함수를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 학생 프로필 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 공통 색상·패널(WhitePanel, keepWords)을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 시트 공용 조각(showAppSheet, SheetHandle)을 가져온다
import 'package:dorm_mate/ui/detail_widgets.dart';
// 프로필 표시 조각(ProfileHeaderRow, PatternTiles 등)을 가져온다
import 'package:dorm_mate/ui/profile_widgets.dart';

/// 학생 한 명의 프로필(생활패턴·요일별 첫 수업·생활습관)을 아래에서 올라오는 모달로 보여준다.
/// 신청 현황에서 학생 카드를 눌렀을 때 쓴다.
Future<void> showStudentProfileSheet(BuildContext context, Roommate student) {
  // 앱 공용 바텀시트를 띄운다
  return showAppSheet(
    // 시트를 띄울 화면
    context,
    // 끌어서 높이를 바꿀 수 있는 시트
    (_) => DraggableScrollableSheet(
      // 내용만큼만 차지
      expand: false,
      // 처음 높이: 화면의 80%
      initialChildSize: 0.8,
      // 최소 높이: 45%
      minChildSize: 0.45,
      // 최대 높이: 92%
      maxChildSize: 0.92,
      // 시트 안 내용 (스크롤 목록)
      builder: (_, controller) => ListView(
        // 시트 끌기와 스크롤을 연결
        controller: controller,
        // 안쪽 여백
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        // 목록 항목들
        children: [
          // 맨 위 손잡이 막대
          const SheetHandle(),
          // 간격
          const SizedBox(height: 14),
          // 닉네임·동·흡연 여부 카드
          WhitePanel(
            // 안쪽 여백
            padding: const EdgeInsets.all(16),
            // 이름 줄
            child: ProfileHeaderRow(
              // 닉네임 (실명 대신)
              name: student.displayName,
              // 동, 흡연 여부 알약 표시
              pills: [student.dorm, student.smoking == 'O' ? '흡연' : '비흡연'],
            ),
          ),
          // 간격
          const SizedBox(height: 12),
          // 생활패턴 카드
          _PatternCard(student: student),
          // 간격
          const SizedBox(height: 12),
          // 생활습관 카드
          WhitePanel(
            // 안쪽 여백
            padding: const EdgeInsets.all(16),
            // 세로로 쌓기
            child: Column(
              // 왼쪽 정렬
              crossAxisAlignment: CrossAxisAlignment.start,
              // 내용
              children: [
                // 소제목
                const SectionTitle('생활습관'),
                // 간격
                const SizedBox(height: 10),
                // 습관 6칸
                HabitGrid(student: student),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 생활패턴 카드: 취침·기상·체류 타일, 체류 패턴 한 줄, 요일별 첫 수업
class _PatternCard extends StatelessWidget {
  // 보여줄 학생
  final Roommate student;

  // 생성자
  const _PatternCard({required this.student});

  // 카드를 그린다
  @override
  Widget build(BuildContext context) {
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.all(16),
      // 세로로 쌓기
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 소제목
          const SectionTitle('생활패턴'),
          // 간격
          const SizedBox(height: 10),
          // 취침·기상·체류 타일
          PatternTiles(student: student),
          // AI가 쓴 체류 패턴 설명이 있을 때만
          if (student.staySummary.isNotEmpty) ...[
            // 간격
            const SizedBox(height: 8),
            // 설명 글자
            Text(
              // 단어 중간에서 줄이 바뀌지 않게 처리한 설명
              keepWords(student.staySummary),
              // 작은 회색 글자
              style: const TextStyle(
                // 크기 13
                fontSize: 13,
                // 회색
                color: AppColors.muted,
                // 줄 간격
                height: 1.4,
              ),
            ),
          ],
          // 간격
          const SizedBox(height: 14),
          // 요일별 첫 수업 제목
          const Text(
            // 제목 글자
            '요일별 첫 수업',
            // 작은 회색 글자
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          // 간격
          const SizedBox(height: 8),
          // 월~금 첫 수업 5칸
          WeekdayClassRow(classes: firstClassesFromSummary(student.firstClass)),
        ],
      ),
    );
  }
}
