// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 표기 함수·요일 이름을 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 공통 색상·InfoPill을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 프로필을 보여주는 조각들 (학생 프로필 모달과 대시보드의 내 프로필 카드가 함께 쓴다)

/// 이니셜 원 · 이름 · 정보 알약 · (오른쪽) 추가 버튼
class ProfileHeaderRow extends StatelessWidget {
  // 이름
  final String name;
  // 알약으로 보여줄 정보들
  final List<String> pills;
  // 오른쪽 끝 위젯 (없을 수 있음)
  final Widget? trailing;
  // 원 반지름
  final double avatarRadius;

  // 생성자
  const ProfileHeaderRow({
    // 위젯 키
    super.key,
    // 이름
    required this.name,
    // 알약 (기본 없음)
    this.pills = const [],
    // 오른쪽 위젯
    this.trailing,
    // 원 반지름 (기본 28)
    this.avatarRadius = 28,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가로 배치
    return Row(
      // 내용
      children: [
        // 이름 첫 글자 원
        CircleAvatar(
          // 반지름
          radius: avatarRadius,
          // 연한 파랑 배경
          backgroundColor: AppColors.lightBlue,
          // 첫 글자
          child: Text(
            // 이름 첫 글자 (없으면 '?')
            name.isNotEmpty ? name[0] : '?',
            // 글자 모양
            style: TextStyle(
              // 원 크기에 맞춘 글자 크기
              fontSize: avatarRadius * 0.78,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 파랑
              color: AppColors.blue,
            ),
          ),
        ),
        // 간격
        const SizedBox(width: 14),
        // 남는 너비
        Expanded(
          // 이름 + 알약 세로 배치
          child: Column(
            // 왼쪽 정렬
            crossAxisAlignment: CrossAxisAlignment.start,
            // 내용
            children: [
              // 이름
              Text(
                // 글자
                name,
                // 한 줄
                maxLines: 1,
                // 넘치면 ...
                overflow: TextOverflow.ellipsis,
                // 글자 모양
                style: const TextStyle(
                  // 크기 18
                  fontSize: 18,
                  // 아주 굵게
                  fontWeight: FontWeight.w800,
                  // 기본 글자색
                  color: AppColors.text,
                ),
              ),
              // 알약이 있으면
              if (pills.isNotEmpty) ...[
                // 간격
                const SizedBox(height: 6),
                // 넘치면 다음 줄로
                Wrap(
                  // 가로 간격
                  spacing: 6,
                  // 줄 간격
                  runSpacing: 6,
                  // 알약들
                  children: [for (final p in pills) InfoPill(text: p)],
                ),
              ],
            ],
          ),
        ),
        // 오른쪽 위젯이 있으면 넣는다 (null이면 빠짐)
        ?trailing,
      ],
    );
  }
}

/// 섹션 제목 (생활패턴, 생활습관 등)
class SectionTitle extends StatelessWidget {
  // 제목 글자
  final String text;

  // 생성자
  const SectionTitle(this.text, {super.key});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 글자
    return Text(
      // 제목
      text,
      // 글자 모양
      style: const TextStyle(
        // 크기 15
        fontSize: 15,
        // 아주 굵게
        fontWeight: FontWeight.w800,
        // 기본 글자색
        color: AppColors.text,
      ),
    );
  }
}

/// 아이콘 · 항목 이름 · 값 (회색 바탕 작은 상자)
class StatTile extends StatelessWidget {
  // 아이콘
  final IconData icon;
  // 항목 이름
  final String label;
  // 값
  final String value;

  // 생성자
  const StatTile({
    // 위젯 키
    super.key,
    // 아이콘
    required this.icon,
    // 이름
    required this.label,
    // 값
    required this.value,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      // 꾸미기
      decoration: BoxDecoration(
        // 회색 바탕
        color: AppColors.background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(12),
      ),
      // 가로 배치
      child: Row(
        // 내용
        children: [
          // 아이콘 (파랑)
          Icon(icon, size: 18, color: AppColors.blue),
          // 간격
          const SizedBox(width: 8),
          // 남는 너비
          Expanded(
            // 이름 + 값 세로 배치
            child: Column(
              // 왼쪽 정렬
              crossAxisAlignment: CrossAxisAlignment.start,
              // 세로 가운데
              mainAxisAlignment: MainAxisAlignment.center,
              // 내용
              children: [
                // 항목 이름
                Text(
                  // 글자
                  label,
                  // 한 줄
                  maxLines: 1,
                  // 넘치면 ...
                  overflow: TextOverflow.ellipsis,
                  // 크기 12, 회색
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                // 값
                Text(
                  // 글자
                  value,
                  // 한 줄
                  maxLines: 1,
                  // 넘치면 ...
                  overflow: TextOverflow.ellipsis,
                  // 글자 모양
                  style: const TextStyle(
                    // 크기 15
                    fontSize: 15,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 기본 글자색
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
  // 학생
  final Roommate student;
  // 체류 표기를 바꿀 때 쓰는 글자
  final String? stayText;

  // 생성자
  const PatternTiles({super.key, required this.student, this.stayText});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final s = student;
    // 가로 배치
    return Row(
      // 타일 3개
      children: [
        // 같은 너비
        Expanded(
          // 취침 타일
          child: StatTile(
            // 달 아이콘
            icon: Icons.bedtime_outlined,
            // 이름
            label: '취침',
            // 값
            value: s.sleep,
          ),
        ),
        // 간격
        const SizedBox(width: 8),
        // 같은 너비
        Expanded(
          // 기상 타일
          child: StatTile(
            // 해 아이콘
            icon: Icons.wb_sunny_outlined,
            // 이름
            label: '기상',
            // 값
            value: s.wake,
          ),
        ),
        // 간격
        const SizedBox(width: 8),
        // 같은 너비
        Expanded(
          // 체류 타일
          child: StatTile(
            // 집 아이콘
            icon: Icons.home_outlined,
            // 이름
            label: '기숙사 체류',
            // 바꾼 표기가 있으면 그것, 없으면 짧은 체류 표기
            value: stayText ?? Roommate.shortStay(s.stayLabel),
          ),
        ),
      ],
    );
  }
}

/// 요일별 첫 수업 5칸 (수업이 있는 요일은 파랗게)
class WeekdayClassRow extends StatelessWidget {
  // 요일별 값
  final List<String> classes; // 월~금, '없음'·'-'은 수업 없음

  // 생성자
  const WeekdayClassRow({super.key, required this.classes});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가로 배치
    return Row(
      // 칸들
      children: [
        // 최대 5칸
        for (var i = 0; i < classes.length && i < 5; i++)
          // 같은 너비
          Expanded(
            // 요일 칸
            child: _DayChip(day: weekdayShort[i], value: classes[i]),
          ),
      ],
    );
  }
}

// 요일 한 칸 (요일 이름 + 시각)
class _DayChip extends StatelessWidget {
  // 요일 이름
  final String day;
  // 시각 또는 '없음'
  final String value;

  // 생성자
  const _DayChip({required this.day, required this.value});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 수업이 있는지
    final hasClass = value != '없음' && value != '-';
    // 칸 상자
    return Container(
      // 칸 사이 간격
      margin: const EdgeInsets.symmetric(horizontal: 2),
      // 위아래 여백
      padding: const EdgeInsets.symmetric(vertical: 8),
      // 꾸미기
      decoration: BoxDecoration(
        // 수업 있으면 연한 파랑, 없으면 회색
        color: hasClass ? AppColors.lightBlue : AppColors.background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(10),
      ),
      // 세로 배치
      child: Column(
        // 내용
        children: [
          // 요일 이름
          Text(
            // 글자
            day,
            // 글자 모양
            style: const TextStyle(
              // 크기 12
              fontSize: 12,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
            ),
          ),
          // 간격
          const SizedBox(height: 3),
          // 시각
          Text(
            // 글자
            value,
            // 글자 모양
            style: TextStyle(
              // 크기 12
              fontSize: 12,
              // 굵게
              fontWeight: FontWeight.w700,
              // 수업 있으면 파랑, 없으면 회색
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
  // 학생
  final Roommate student;

  // 생성자
  const HabitGrid({super.key, required this.student});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final s = student;
    // (아이콘, 이름, 값) 6개
    final habits = [
      // 음주
      (Icons.local_bar_outlined, '음주', '주 ${s.drinkingPerWeek}회'),
      // 청소
      (Icons.cleaning_services_outlined, '청소', '주 ${s.cleaningPerWeek}회'),
      // 방 안 식사
      (Icons.restaurant_outlined, '방 안 식사', roomOptionLabel(s.eatInRoom)),
      // 방 안 통화
      (Icons.call_outlined, '방 안 통화', roomOptionLabel(s.callInRoom)),
      // 잠귀
      (Icons.hearing_outlined, '잠귀', lightSleeperLabel(s.lightSleeper)),
      // 코골이
      (Icons.airline_seat_flat_outlined, '코골이', snoringLabel(s.snoring)),
    ];
    // 높이를 비율로 고정하지 않고 글자 크기에 맞춰 늘어나게 (글자를 크게 쓰는 폰에서 넘치지 않도록)
    return Column(
      // 두 개씩 한 줄
      children: [
        // 0, 2, 4번째에서 줄 시작
        for (var i = 0; i < habits.length; i += 2) ...[
          // 첫 줄이 아니면 위 간격
          if (i > 0) const SizedBox(height: 8),
          // 한 줄
          Row(
            // 두 칸
            children: [
              // i, i+1번째 항목마다
              for (final (icon, label, value) in habits.sublist(i, i + 2)) ...[
                // 두 번째 칸 앞에만 간격
                if (label != habits[i].$2) const SizedBox(width: 8),
                // 같은 너비
                Expanded(
                  // 타일
                  child: StatTile(icon: icon, label: label, value: value),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// 생활습관 중요도 순위 (1~3위는 파랗게 강조)
class PriorityChips extends StatelessWidget {
  // 중요도 순서
  final List<String> priorities;

  // 생성자
  const PriorityChips({super.key, required this.priorities});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 넘치면 다음 줄로
    return Wrap(
      // 가로 간격
      spacing: 6,
      // 줄 간격
      runSpacing: 6,
      // 칩들
      children: [
        // 순위마다
        for (var i = 0; i < priorities.length; i++)
          // 칩 상자
          Container(
            // 안쪽 여백
            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
            // 꾸미기
            decoration: BoxDecoration(
              // 1~3위 연한 파랑, 나머지 회색
              color: i < 3 ? AppColors.lightBlue : AppColors.background,
              // 완전히 둥글게
              borderRadius: BorderRadius.circular(99),
            ),
            // 번호 + 이름
            child: Row(
              // 내용만큼
              mainAxisSize: MainAxisSize.min,
              // 내용
              children: [
                // 순위 번호 원
                CircleAvatar(
                  // 반지름 9
                  radius: 9,
                  // 1~3위 파랑, 나머지 회색
                  backgroundColor: i < 3 ? AppColors.blue : AppColors.border,
                  // 번호
                  child: Text(
                    // 1부터
                    '${i + 1}',
                    // 글자 모양
                    style: TextStyle(
                      // 크기 11
                      fontSize: 11,
                      // 아주 굵게
                      fontWeight: FontWeight.w800,
                      // 1~3위 흰색, 나머지 회색
                      color: i < 3 ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
                // 간격
                const SizedBox(width: 6),
                // 항목 이름
                Text(
                  // 글자
                  priorities[i],
                  // 글자 모양
                  style: TextStyle(
                    // 크기 13
                    fontSize: 13,
                    // 굵게
                    fontWeight: FontWeight.w700,
                    // 1~3위 파랑, 나머지 회색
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
