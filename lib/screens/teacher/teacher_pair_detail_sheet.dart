import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/ui/detail_widgets.dart';
import 'package:dorm_mate/models/teacher_models.dart';

/// AI 일괄 매칭 결과의 한 쌍을 아래에서 올라오는 시트로 보여준다
/// (점수 게이지와 구성, AI 코멘트, 주의할 점, 두 학생 정보 비교)
Future<void> showPairDetail(
  BuildContext context, {
  required TeacherPair pair,
  required int rank,
}) {
  return showAppSheet(context, (_) => _PairDetailSheet(pair: pair, rank: rank));
}

/// 한 쌍의 상세: 점수 게이지와 구성, AI 코멘트, 주의사항, 두 학생 정보 비교
class _PairDetailSheet extends StatelessWidget {
  final TeacherPair pair;
  final int rank;

  const _PairDetailSheet({required this.pair, required this.rank});

  @override
  Widget build(BuildContext context) {
    final p = pair;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          ScoreHeader(
            score: p.score,
            badge: RankBadge(rank: rank),
            title: '${p.a.name} · ${p.b.name}',
            subtitle: '${p.a.groupKey} · 궁합 ${p.score.toStringAsFixed(1)}점',
          ),
          const SizedBox(height: 12),
          ScoreBreakdown(
            patternScore: p.patternScore,
            habitScore: p.habitScore,
          ),
          const SizedBox(height: 12),
          NoteCard.ai(
            title: 'AI 매칭 코멘트',
            lines: [p.reason.isEmpty ? 'AI 코멘트가 없어요.' : p.reason],
          ),
          if (p.warning != null) ...[
            const SizedBox(height: 10),
            NoteCard.caution(title: '주의할 점', lines: [p.warning!]),
          ],
          const SizedBox(height: 12),
          _ComparisonCard(a: p.a, b: p.b),
        ],
      ),
    );
  }
}

/// 두 학생 정보 비교표: 항목 · A · B (같으면 파랗게)
class _ComparisonCard extends StatelessWidget {
  final TeacherStudent a;
  final TeacherStudent b;

  const _ComparisonCard({required this.a, required this.b});

  @override
  Widget build(BuildContext context) {
    final x = a.profile;
    final y = b.profile;
    String pref(TeacherStudent s) => s.wantsAuto ? '자동 희망' : '직접 선택';
    String top3(TeacherStudent s) => s.priorities.take(3).join(' > ');

    final pattern = [
      ('취침', x.sleep, y.sleep),
      ('기상', x.wake, y.wake),
      ('체류', Roommate.shortStay(x.stayLabel), Roommate.shortStay(y.stayLabel)),
    ];
    final habits = [
      ('음주', '주 ${x.drinkingPerWeek}회', '주 ${y.drinkingPerWeek}회'),
      ('청소', '주 ${x.cleaningPerWeek}회', '주 ${y.cleaningPerWeek}회'),
      ('방 안 식사', roomOptionLabel(x.eatInRoom), roomOptionLabel(y.eatInRoom)),
      ('방 안 통화', roomOptionLabel(x.callInRoom), roomOptionLabel(y.callInRoom)),
      (
        '잠귀',
        lightSleeperLabel(x.lightSleeper),
        lightSleeperLabel(y.lightSleeper),
      ),
      ('코골이', snoringLabel(x.snoring), snoringLabel(y.snoring)),
    ];

    return WhitePanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CompareRow(
            label: '두 학생 비교',
            left: a.name,
            right: b.name,
            leftSub: a.id,
            rightSub: b.id,
            header: true,
          ),
          const CompareSectionLabel('생활패턴'),
          for (final (label, l, r) in pattern)
            _CompareRow(label: label, left: l, right: r),
          WeekdayCompare(
            title: '요일별 첫 수업 (위: 왼쪽 학생, 아래: 오른쪽 학생)',
            top: firstClassesFromSummary(x.firstClass),
            bottom: firstClassesFromSummary(y.firstClass),
          ),
          const CompareSectionLabel('생활습관'),
          for (final (label, l, r) in habits)
            _CompareRow(label: label, left: l, right: r),
          const CompareSectionLabel('그 밖에'),
          _CompareRow(label: '매칭 방식', left: pref(a), right: pref(b)),
          _CompareRow(label: '중요 습관', left: top3(a), right: top3(b)),
        ],
      ),
    );
  }
}

/// 비교 한 줄: 항목 · A 값 · B 값 (같으면 파랗게)
class _CompareRow extends StatelessWidget {
  final String label;
  final String left;
  final String right;
  final bool header;
  final String? leftSub; // 값 아래 작은 글씨 (머리줄의 학번)
  final String? rightSub;

  const _CompareRow({
    required this.label,
    required this.left,
    required this.right,
    this.header = false,
    this.leftSub,
    this.rightSub,
  });

  @override
  Widget build(BuildContext context) {
    final same = !header && left == right;
    TextStyle valueStyle(bool isRight) => TextStyle(
      fontSize: 13,
      fontWeight: header ? FontWeight.w800 : FontWeight.w700,
      color: header
          ? (isRight ? AppColors.blue : AppColors.text)
          : (same ? AppColors.blue : AppColors.text),
    );

    Widget value(String text, String? sub, bool isRight) => Column(
      children: [
        Text(text, textAlign: TextAlign.center, style: valueStyle(isRight)),
        if (sub != null)
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(vertical: header ? 2 : 8),
      decoration: header
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: header ? 16 : 13,
                fontWeight: header ? FontWeight.w800 : FontWeight.w500,
                color: header ? AppColors.text : AppColors.muted,
              ),
            ),
          ),
          Expanded(flex: 5, child: value(left, leftSub, false)),
          Expanded(flex: 5, child: value(right, rightSub, true)),
        ],
      ),
    );
  }
}
