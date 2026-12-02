import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 한 명의 프로필(생활패턴·요일별 첫 수업·생활습관)을 아래에서 올라오는 모달로 보여준다.
/// 신청 현황 카드에서 학생 프로필을 눌렀을 때 쓴다.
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
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          const _Handle(),
          const SizedBox(height: 14),
          _ProfileHeader(student: student),
          const SizedBox(height: 12),
          _PatternCard(student: student),
          const SizedBox(height: 12),
          _HabitCard(student: student),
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

// ---------------------------------------------------------------- 머리: 이름 · 동 · 흡연

class _ProfileHeader extends StatelessWidget {
  final Roommate student;

  const _ProfileHeader({required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.lightBlue,
            child: Text(
              s.name.isNotEmpty ? s.name[0] : '?',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.blue,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    InfoPill(text: s.dorm),
                    InfoPill(text: s.smoking == 'O' ? '흡연' : '비흡연'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 생활패턴: 취침 · 기상 · 체류 · 요일별 첫 수업

class _PatternCard extends StatelessWidget {
  final Roommate student;

  const _PatternCard({required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    final classes = firstClassesFromSummary(s.firstClass);
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('생활패턴'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.bedtime_outlined,
                  label: '취침',
                  value: s.sleep,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  icon: Icons.wb_sunny_outlined,
                  label: '기상',
                  value: s.wake,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  icon: Icons.home_outlined,
                  label: '기숙사 체류',
                  value: Roommate.shortStay(s.stayLabel),
                ),
              ),
            ],
          ),
          if (s.staySummary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              keepWords(s.staySummary),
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
          Row(
            children: [
              for (var i = 0; i < classes.length; i++)
                Expanded(
                  child: _DayChip(day: weekdayShort[i], value: classes[i]),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 생활습관: 아이콘 타일 2열

class _HabitCard extends StatelessWidget {
  final Roommate student;

  const _HabitCard({required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    final habits = [
      (Icons.local_bar_outlined, '음주', '주 ${s.drinkingPerWeek}회'),
      (Icons.cleaning_services_outlined, '청소', '주 ${s.cleaningPerWeek}회'),
      (Icons.restaurant_outlined, '방 안 식사', roomOptionLabel(s.eatInRoom)),
      (Icons.call_outlined, '방 안 통화', roomOptionLabel(s.callInRoom)),
      (Icons.hearing_outlined, '잠귀', lightSleeperLabel(s.lightSleeper)),
      (Icons.airline_seat_flat_outlined, '코골이', snoringLabel(s.snoring)),
    ];
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('생활습관'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.6,
            children: [
              for (final (icon, label, value) in habits)
                _StatTile(icon: icon, label: label, value: value),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 작은 조각들

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: AppColors.text,
      ),
    );
  }
}

/// 아이콘 · 항목 이름 · 값 (회색 바탕 작은 상자)
class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 요일 한 칸: 요일 이름 + 첫 수업 시각 (수업이 없으면 흐리게)
class _DayChip extends StatelessWidget {
  final String day;
  final String value;

  const _DayChip({required this.day, required this.value});

  @override
  Widget build(BuildContext context) {
    final hasClass = value != '없음' && value != '-';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: hasClass ? AppColors.lightBlue : AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            day,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: hasClass ? AppColors.blue : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
