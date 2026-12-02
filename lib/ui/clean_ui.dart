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
  static const warning = Color(0xFFFFF4E5); // 주의 박스 배경

  static const danger = Color(0xFFE53935); // 오류·거절·하트 (빨강)
  static const dangerLight = Color(0xFFFFEFEF); // 하트 배경
  static const caution = Color(0xFFF57C00); // 주의 문구·대기 상태 (주황)
  static const cautionLight = Color(0xFFFFF8E1); // 대기 상태 배지 배경
  static const notice = Color(0xFFFF8F00); // 알림 아이콘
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


/// 노란 주의 박스 (마감 안내, 오류 안내 등). 글자 크기·여백만 화면에 맞게 바꿔 쓴다
class WarningBanner extends StatelessWidget {
  final String text;
  final double fontSize;
  final double padding;
  final double radius;
  final double? lineHeight;

  const WarningBanner(
    this.text, {
    super.key,
    this.fontSize = 13.5,
    this.padding = 14,
    this.radius = 14,
    this.lineHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.warning,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
          height: lineHeight,
        ),
      ),
    );
  }
}
