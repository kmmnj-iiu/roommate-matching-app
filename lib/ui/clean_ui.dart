import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';


class AppColors {
  AppColors._();

  static const blue = Color(0xFF2563EB);
  static const lightBlue = Color(0xFFEFF6FF);
  static const background = Color(0xFFF7F8FA);
  static const text = Color(0xFF172033);
  static const muted = Color(0xFF667085);
  static const border = Color(0xFFE4E7EC);
  static const teal = Color(0xFF0F766E);
  static const warning = Color(0xFFFFF4E5);
}

class WhitePanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const WhitePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

class ChoiceTiles<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const ChoiceTiles({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.entries.map((entry) {
        final selected = value == entry.key;

        return ChoiceChip(
          label: Text(entry.value),
          selected: selected,
          showCheckmark: true,
          checkmarkColor: AppColors.blue,
          selectedColor: AppColors.lightBlue,
          backgroundColor: Colors.white,
          labelStyle: TextStyle(
            color: selected ? AppColors.blue : AppColors.text,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          side: BorderSide(
            color: selected ? AppColors.blue : AppColors.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          onSelected: (_) => onChanged(entry.key),
        );
      }).toList(),
    );
  }
}

class InfoPill extends StatelessWidget {
  final String text;

  const InfoPill({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 학생의 생활 정보(취침·기상·체류·생활습관)를 알약 모양으로 나열한다 (여러 화면 공용).
/// [leading]은 앞에 붙일 항목(학번·동 등), [stayText]는 체류 표시를 바꿀 때 쓴다.
class ProfilePills extends StatelessWidget {
  final Roommate profile;
  final List<String> leading;
  final String? stayText;
  final double spacing;

  const ProfilePills({
    super.key,
    required this.profile,
    this.leading = const [],
    this.stayText,
    this.spacing = 6,
  });

  @override
  Widget build(BuildContext context) {
    final r = profile;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final text in leading) InfoPill(text: text),
        InfoPill(text: '취침 ${r.sleep}'),
        InfoPill(text: '기상 ${r.wake}'),
        InfoPill(text: '체류 ${stayText ?? r.stayLabel}'),
        InfoPill(text: '음주 주 ${r.drinkingPerWeek}회'),
        InfoPill(text: '청소 주 ${r.cleaningPerWeek}회'),
        InfoPill(text: '식사 ${r.eatInRoom}'),
        InfoPill(text: '통화 ${r.callInRoom}'),
        InfoPill(text: '잠귀예민 ${r.lightSleeper}'),
        InfoPill(text: '코골이 ${r.snoring}'),
      ],
    );
  }
}
