import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 상세 시트에서 같이 쓰는 조각들.
/// 학생 추천 상세(recommendation_detail_sheet)와 관리자 두 학생 비교(teacher_pair_detail_sheet),
/// 학생 프로필 시트, 추천 결과 카드가 함께 쓴다.

/// 아래에서 올라오는 시트를 이 앱 모양(연한 회색 배경, 위쪽 둥근 모서리)으로 연다
Future<void> showAppSheet(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: builder,
  );
}

/// 시트 맨 위의 작은 손잡이 막대
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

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

/// 'N위' 배지 (1위는 진한 파랑). [prefix]를 주면 '추천 N위'처럼 앞에 붙인다
class RankBadge extends StatelessWidget {
  final int rank;
  final String prefix;

  const RankBadge({super.key, required this.rank, this.prefix = ''});

  @override
  Widget build(BuildContext context) {
    final top = rank == 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: top ? AppColors.blue : AppColors.lightBlue,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$prefix$rank위',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: top ? Colors.white : AppColors.blue,
        ),
      ),
    );
  }
}

/// 상세 시트 머리: 점수 게이지 · 순위 배지 · 제목 · 한 줄 설명 · (오른쪽 버튼)
class ScoreHeader extends StatelessWidget {
  final double score;
  final Widget badge;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const ScoreHeader({
    super.key,
    required this.score,
    required this.badge,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ScoreRing(score: score, size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                badge,
                const SizedBox(height: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 점수 구성: 생활패턴 70% + 생활습관 30% 막대 두 개
class ScoreBreakdown extends StatelessWidget {
  final double patternScore;
  final double habitScore;

  const ScoreBreakdown({
    super.key,
    required this.patternScore,
    required this.habitScore,
  });

  @override
  Widget build(BuildContext context) {
    return WhitePanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        children: [
          _ScoreBar(label: '생활패턴', weight: '70%', score: patternScore),
          const SizedBox(height: 12),
          _ScoreBar(label: '생활습관', weight: '30%', score: habitScore),
        ],
      ),
    );
  }
}

/// 점수 막대 한 줄: 항목 · 반영 비율 · 점수
class _ScoreBar extends StatelessWidget {
  final String label;
  final String weight;
  final double score;

  const _ScoreBar({
    required this.label,
    required this.weight,
    required this.score,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '반영 $weight',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            const Spacer(),
            Text(
              '${score.toStringAsFixed(0)}점',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.blue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: AppColors.lightBlue,
            color: AppColors.blue,
          ),
        ),
      ],
    );
  }
}

/// 아이콘과 제목이 있는 색 상자 (AI 추천 이유·코멘트, 주의할 점).
/// 줄이 여러 개면 앞에 '·'를 붙인다
class NoteCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final Color background;
  final List<String> lines;

  const NoteCard({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    required this.background,
    required this.lines,
  });

  /// AI 추천 이유·코멘트 (파란 상자)
  const NoteCard.ai({super.key, required this.title, required this.lines})
    : icon = Icons.auto_awesome_rounded,
      color = AppColors.blue,
      background = AppColors.lightBlue;

  /// 주의할 점 (노란 상자)
  const NoteCard.caution({super.key, required this.title, required this.lines})
    : icon = Icons.tips_and_updates_outlined,
      color = AppColors.caution,
      background = AppColors.warning;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      keepWords(lines.length > 1 ? '· $line' : line),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.text,
                        height: 1.45,
                      ),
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

/// 비교표 안의 작은 파란 소제목 (생활패턴, 생활습관, 그 밖에)
class CompareSectionLabel extends StatelessWidget {
  final String text;

  const CompareSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.blue,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// 요일별 첫 수업 비교: '요일별 첫 수업' 제목 아래 월~금 칸 (칸마다 윗줄 [top], 아랫줄 [bottom])
class WeekdayCompare extends StatelessWidget {
  final String title;
  final List<String> top;
  final List<String> bottom;

  const WeekdayCompare({
    super.key,
    required this.title,
    required this.top,
    required this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    String at(List<String> list, int i) => i < list.length ? list[i] : '-';
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: _DayCell(
                    day: weekdayShort[i],
                    top: at(top, i),
                    bottom: at(bottom, i),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 요일 한 칸: 요일 · 윗줄 · 아랫줄 (두 값이 같으면 칸을 파랗게, 아랫줄은 늘 파랑)
class _DayCell extends StatelessWidget {
  final String day;
  final String top;
  final String bottom;

  const _DayCell({required this.day, required this.top, required this.bottom});

  @override
  Widget build(BuildContext context) {
    final same = top == bottom;
    TextStyle style(bool isBottom) => TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: same || isBottom ? AppColors.blue : AppColors.text,
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: BoxDecoration(
        color: same ? AppColors.lightBlue : AppColors.background,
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
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(top, style: style(false)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(bottom, style: style(true)),
          ),
        ],
      ),
    );
  }
}
