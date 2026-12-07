import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/teacher/teacher_pair_detail_sheet.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/ui/detail_widgets.dart';
import 'package:dorm_mate/models/teacher_models.dart';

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
      showAppSnack(context, '저장하지 못했어요. ${friendlyError(e)}');
    }
  }

  void _toggle(TeacherPair p, bool value) {
    if (_saving) return;
    setState(() => p.selected = value);
  }

  void _openDetail(TeacherPair p, int rank) {
    showPairDetail(context, pair: p, rank: rank);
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
                  '${all.length}쌍 배정 · 평균 ${avg.toStringAsFixed(1)}점',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '카드를 누르면 자세히 볼 수 있어요.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                for (final g in r.groups)
                  if (g.pairs.isNotEmpty)
                    _section(title: g.groupKey, pairs: g.pairs),
                if (r.crossGroupPairs.isNotEmpty)
                  _section(
                    title: '남은 학생끼리 (같은 동)',
                    note: '흡연 여부가 달라도 같은 동끼리 맞췄어요.',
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
                    fontSize: 17,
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
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            '직접 배정해 주세요.',
            style: TextStyle(fontSize: 13, height: 1.45),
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
                        RankBadge(rank: rank),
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
                        fontSize: 13,
                        fontWeight: hasWarning
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: hasWarning ? AppColors.caution : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '눌러서 자세히 보기',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: AppColors.blue),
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
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              if (skipped > 0) ...[
                const SizedBox(height: 4),
                Text(
                  '이미 확정된 $skipped쌍은 건너뛰었어요',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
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
