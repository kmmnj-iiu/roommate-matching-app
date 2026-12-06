import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/ui/profile_widgets.dart';

/// 학생 한 명의 프로필(생활패턴·요일별 첫 수업·생활습관)을 아래에서 올라오는 모달로 보여준다.
/// 신청 현황에서 학생 카드를 눌렀을 때 쓴다.
Future<void> showStudentProfileSheet(BuildContext context, Roommate student) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          const _Handle(),
          const SizedBox(height: 14),
          WhitePanel(
            padding: const EdgeInsets.all(16),
            child: ProfileHeaderRow(
              name: student.displayName,
              pills: [student.dorm, student.smoking == 'O' ? '흡연' : '비흡연'],
            ),
          ),
          const SizedBox(height: 12),
          _PatternCard(student: student),
          const SizedBox(height: 12),
          WhitePanel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('생활습관'),
                const SizedBox(height: 10),
                HabitGrid(student: student),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

/// 생활패턴 카드: 취침·기상·체류 타일, 체류 패턴 한 줄, 요일별 첫 수업
class _PatternCard extends StatelessWidget {
  final Roommate student;

  const _PatternCard({required this.student});

  @override
  Widget build(BuildContext context) {
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('생활패턴'),
          const SizedBox(height: 10),
          PatternTiles(student: student),
          if (student.staySummary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              keepWords(student.staySummary),
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            '요일별 첫 수업',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          WeekdayClassRow(classes: firstClassesFromSummary(student.firstClass)),
        ],
      ),
    );
  }
}
