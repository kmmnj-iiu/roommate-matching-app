import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// AI 일괄 매칭 결과 확인 → 확정할 쌍 선택 → 저장
/// 학생 추천 TOP 5처럼 그룹마다 점수 순위 카드로 보여주고, 카드를 누르면
/// AI 코멘트와 두 학생 정보 비교가 아래에서 올라오는 시트로 열린다.
/// 확정에 성공하면 true를 돌려주며 닫힌다 (대시보드가 새로고침)
class TeacherResultPage extends StatefulWidget {
  final TeacherMatchResult result;

  const TeacherResultPage({super.key, required this.result});

  @override
  State<TeacherResultPage> createState() => _TeacherResultPageState();
}

class _TeacherResultPageState extends State<TeacherResultPage> {
  bool _saving = false;

  List<TeacherPair> get _selected =>
      widget.result.allPairs.where((p) => p.selected).toList();

  Future<void> _confirm() async {
    final selected = _selected;
    if (selected.isEmpty) return;

    // 확인 창 없이 바로 저장한다 (하단 버튼에 쌍 수가 이미 보인다)
    setState(() => _saving = true);
    try {
      final summary = await TeacherMatchingService.confirmPairs(selected);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) =>
            _DoneDialog(saved: summary.saved, skipped: summary.skipped.length),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '저장에 실패했어요: ${TeacherMatchingService.friendlyError(e)}',
          ),
        ),
      );
    }
  }

  void _toggle(TeacherPair p, bool value) {
    if (_saving) return;
    setState(() => p.selected = value);
  }

  void _openDetail(TeacherPair p, int rank) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PairDetailSheet(pair: p, rank: rank),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final all = r.allPairs;
    final avg = all.isEmpty
        ? 0.0
        : all.map((p) => p.score).reduce((a, b) => a + b) / all.length;
    final selectedCount = _selected.length;

    // 저장하는 동안에는 뒤로 가기를 막는다 (진행 표시는 하단 버튼에)
    return PopScope(
      canPop: !_saving,
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(titleSpacing: 8, title: const AppBrandTitle()),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  '${all.length}쌍 배정 · 평균 궁합 ${avg.toStringAsFixed(1)}점',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '카드를 누르면 자세히 볼 수 있어요.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                for (final g in r.groups)
                  if (g.pairs.isNotEmpty)
                    _section(title: g.groupKey, pairs: g.pairs),
                if (r.crossGroupPairs.isNotEmpty)
                  _section(
                    title: '남은 학생끼리 (같은 동)',
                    note: '조건이 같은 짝이 없어 같은 동의 남은 학생끼리 맞췄어요.',
                    pairs: r.crossGroupPairs,
                  ),
                if (r.leftovers.isNotEmpty) _leftoverPanel(r.leftovers),
              ],
            ),
            bottomNavigationBar: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: (_saving || selectedCount == 0) ? null : _confirm,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_rounded),
                  label: Text(_saving ? '저장 중...' : '선택한 $selectedCount쌍 확정하기'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 그룹 하나: 제목 + 점수 높은 순 순위 카드
  Widget _section({
    required String title,
    required List<TeacherPair> pairs,
    String? note,
  }) {
    final ranked = [...pairs]..sort((x, y) => y.score.compareTo(x.score));
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${ranked.length}쌍',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(
              note,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 10),
          for (final (i, p) in ranked.indexed) ...[
            _PairRankCard(
              rank: i + 1,
              pair: p,
              enabled: !_saving,
              onTap: () => _openDetail(p, i + 1),
              onSelected: (v) => _toggle(p, v),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _leftoverPanel(List<TeacherStudent> leftovers) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '짝을 찾지 못한 학생 ${leftovers.length}명',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            '같은 동에 남은 학생이 없어 자동 배정하지 못했어요. 생활관에서 직접 배정해 주세요.',
            style: TextStyle(fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in leftovers)
                InfoPill(text: '${s.name} · ${s.groupKey}'),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 순위 카드

/// 매칭 순위 한 줄 카드: 점수 게이지 · 순위 · 두 학생 이름 · 한 줄 요약 · 확정 체크.
/// 자세한 코멘트와 비교는 카드를 눌러서 보는 시트에 둔다.
class _PairRankCard extends StatelessWidget {
  final int rank;
  final TeacherPair pair;
  final bool enabled;
  final VoidCallback onTap;
  final ValueChanged<bool> onSelected;

  const _PairRankCard({
    required this.rank,
    required this.pair,
    required this.enabled,
    required this.onTap,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final p = pair;
    final top = rank == 1;
    final hasWarning = p.warning != null;

    return Material(
      color: p.selected ? Colors.white : AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: top && p.selected ? AppColors.blue : AppColors.border,
          width: top && p.selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              Opacity(
                opacity: p.selected ? 1 : 0.45,
                child: ScoreRing(score: p.score),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _RankBadge(rank: rank),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${p.a.name} · ${p.b.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasWarning
                          ? '⚠ ${p.warning}'
                          : '생활패턴 ${p.patternScore.toStringAsFixed(0)} · '
                                '생활습관 ${p.habitScore.toStringAsFixed(0)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: hasWarning
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: hasWarning ? AppColors.caution : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '눌러서 AI 코멘트 · 두 학생 비교 보기',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: AppColors.blue),
                    ),
                  ],
                ),
              ),
              Checkbox(
                value: p.selected,
                activeColor: AppColors.blue,
                onChanged: enabled ? (v) => onSelected(v ?? false) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 'N위' 배지 (1위는 진한 파랑)
class _RankBadge extends StatelessWidget {
  final int rank;

  const _RankBadge({required this.rank});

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
        '$rank위',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: top ? Colors.white : AppColors.blue,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 상세 시트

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
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 14),
          WhitePanel(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ScoreRing(score: p.score, size: 72),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RankBadge(rank: rank),
                      const SizedBox(height: 6),
                      Text(
                        '${p.a.name} · ${p.b.name}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${p.a.groupKey} · 궁합 ${p.score.toStringAsFixed(1)}점',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          WhitePanel(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              children: [
                _ScoreBar(label: '생활패턴', weight: '70%', score: p.patternScore),
                const SizedBox(height: 12),
                _ScoreBar(label: '생활습관', weight: '30%', score: p.habitScore),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _NoteCard(
            icon: Icons.auto_awesome_rounded,
            title: 'AI 매칭 코멘트',
            color: AppColors.blue,
            background: AppColors.lightBlue,
            text: p.reason.isEmpty ? 'AI 코멘트가 없어요.' : p.reason,
          ),
          if (p.warning != null) ...[
            const SizedBox(height: 10),
            _NoteCard(
              icon: Icons.tips_and_updates_outlined,
              title: '주의할 점',
              color: AppColors.caution,
              background: AppColors.warning,
              text: p.warning!,
            ),
          ],
          const SizedBox(height: 12),
          _ComparisonCard(a: p.a, b: p.b),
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
                  fontSize: 13.5,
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
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ),
            const Spacer(),
            Text(
              '${score.toStringAsFixed(0)}점',
              style: const TextStyle(
                fontSize: 13.5,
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

/// 아이콘과 제목이 있는 색 상자 (AI 코멘트, 주의할 점)
class _NoteCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final Color background;
  final String text;

  const _NoteCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.background,
    required this.text,
  });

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
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  keepWords(text),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.text,
                    height: 1.45,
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
          const _SectionLabel('생활패턴'),
          for (final (label, l, r) in pattern)
            _CompareRow(label: label, left: l, right: r),
          _WeekdayCompare(
            left: firstClassesFromSummary(x.firstClass),
            right: firstClassesFromSummary(y.firstClass),
          ),
          const _SectionLabel('생활습관'),
          for (final (label, l, r) in habits)
            _CompareRow(label: label, left: l, right: r),
          const _SectionLabel('그 밖에'),
          _CompareRow(label: '매칭 방식', left: pref(a), right: pref(b)),
          _CompareRow(label: '중요 습관', left: top3(a), right: top3(b)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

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
        ),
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

/// 요일별 첫 수업: 칸마다 윗줄 A, 아랫줄 B (같은 요일 같으면 파랗게)
class _WeekdayCompare extends StatelessWidget {
  final List<String> left;
  final List<String> right;

  const _WeekdayCompare({required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    String at(List<String> list, int i) => i < list.length ? list[i] : '-';
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '요일별 첫 수업 (윗줄 왼쪽 학생 · 아랫줄 오른쪽 학생)',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: _DayCell(
                    day: weekdayShort[i],
                    top: at(left, i),
                    bottom: at(right, i),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final String day;
  final String top;
  final String bottom;

  const _DayCell({required this.day, required this.top, required this.bottom});

  @override
  Widget build(BuildContext context) {
    final same = top == bottom;
    TextStyle style(bool isBottom) => TextStyle(
      fontSize: 11,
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

// ---------------------------------------------------------------- 확정 완료

/// 확정 완료 창: 체크 아이콘 · 확정한 쌍 수 · (있으면) 건너뛴 쌍 수 · 확인
class _DoneDialog extends StatelessWidget {
  final int saved;
  final int skipped;

  const _DoneDialog({required this.saved, required this.skipped});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: 260,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.lightBlue,
                child: Icon(
                  Icons.check_rounded,
                  size: 24,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$saved쌍 확정 완료',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              if (skipped > 0) ...[
                const SizedBox(height: 4),
                Text(
                  '이미 확정된 $skipped쌍은 건너뛰었어요',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  '확인',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
