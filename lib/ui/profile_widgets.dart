import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 프로필을 보여주는 조각들 (학생 프로필 모달과 대시보드의 내 프로필 카드가 함께 쓴다)

/// 이니셜 원 · 이름 · 정보 알약 · (오른쪽) 추가 버튼
class ProfileHeaderRow extends StatelessWidget {
  final String name;
  final List<String> pills;
  final Widget? trailing;
  final double avatarRadius;

  const ProfileHeaderRow({
    super.key,
    required this.name,
    this.pills = const [],
    this.trailing,
    this.avatarRadius = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: avatarRadius,
          backgroundColor: AppColors.lightBlue,
          child: Text(
            name.isNotEmpty ? name[0] : '?',
            style: TextStyle(
              fontSize: avatarRadius * 0.78,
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
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              if (pills.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final p in pills) InfoPill(text: p)],
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// 섹션 제목 (생활패턴, 생활습관 등)
class SectionTitle extends StatelessWidget {
  final String text;

  const SectionTitle(this.text, {super.key});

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
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const StatTile({
    super.key,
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

/// 생활패턴 타일 3개: 취침 · 기상 · 기숙사 체류 ([stayText]로 체류 표기를 바꿀 수 있다)
class PatternTiles extends StatelessWidget {
  final Roommate student;
  final String? stayText;

  const PatternTiles({super.key, required this.student, this.stayText});

  @override
  Widget build(BuildContext context) {
    final s = student;
    return Row(
      children: [
        Expanded(
          child: StatTile(
            icon: Icons.bedtime_outlined,
            label: '취침',
            value: s.sleep,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            icon: Icons.wb_sunny_outlined,
            label: '기상',
            value: s.wake,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            icon: Icons.home_outlined,
            label: '기숙사 체류',
            value: stayText ?? Roommate.shortStay(s.stayLabel),
          ),
        ),
      ],
    );
  }
}

/// 요일별 첫 수업 5칸 (수업이 있는 요일은 파랗게)
class WeekdayClassRow extends StatelessWidget {
  final List<String> classes; // 월~금, '없음'·'-'은 수업 없음

  const WeekdayClassRow({super.key, required this.classes});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < classes.length && i < 5; i++)
          Expanded(
            child: _DayChip(day: weekdayShort[i], value: classes[i]),
          ),
      ],
    );
  }
}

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

/// 생활습관 6가지를 아이콘 타일 2열로
class HabitGrid extends StatelessWidget {
  final Roommate student;

  const HabitGrid({super.key, required this.student});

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
    // 높이를 비율로 고정하지 않고 글자 크기에 맞춰 늘어나게 (글자를 크게 쓰는 폰에서 넘치지 않도록)
    return Column(
      children: [
        for (var i = 0; i < habits.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _tile(habits[i])),
              const SizedBox(width: 8),
              Expanded(child: _tile(habits[i + 1])),
            ],
          ),
        ],
      ],
    );
  }

  Widget _tile((IconData, String, String) habit) {
    final (icon, label, value) = habit;
    return StatTile(icon: icon, label: label, value: value);
  }
}

/// 생활습관 중요도 순위 (1~3위는 파랗게 강조)
class PriorityChips extends StatelessWidget {
  final List<String> priorities;

  const PriorityChips({super.key, required this.priorities});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < priorities.length; i++)
          Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
            decoration: BoxDecoration(
              color: i < 3 ? AppColors.lightBlue : AppColors.background,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 9,
                  backgroundColor: i < 3 ? AppColors.blue : AppColors.border,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: i < 3 ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  priorities[i],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: i < 3 ? AppColors.blue : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
