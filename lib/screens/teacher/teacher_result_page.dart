import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// AI 일괄 매칭 결과 확인 → 확정할 쌍 선택 → 저장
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

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true, // 작은 화면·큰 글씨에서도 내용이 잘리지 않게
        title: const Text(
          '룸메이트 배정 확정',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '선택한 ${selected.length}쌍(${selected.length * 2}명)을 룸메이트로 확정할까요?\n\n'
          '• 학생 앱에 바로 매칭 완료로 표시되고, 쪽지로 배정 안내가 전달돼요.\n'
          '• 두 학생의 다른 룸메이트 신청은 자동으로 종료돼요.\n'
          '• 그 사이 학생이 직접 확정한 쌍은 건너뛰어요.',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('확정'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _saving = true);
    try {
      final summary = await TeacherMatchingService.confirmPairs(selected);
      if (!mounted) return;
      final skippedText = summary.skipped.isEmpty
          ? ''
          : '\n이미 확정되어 건너뛴 쌍: ${summary.skipped.join(', ')}';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true, // 작은 화면·큰 글씨에서도 내용이 잘리지 않게
          title: const Text(
            '배정 완료',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text('${summary.saved}쌍을 룸메이트로 확정했어요.$skippedText'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('확인'),
            ),
          ],
        ),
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

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final all = r.allPairs;
    final avg = all.isEmpty
        ? 0.0
        : all.map((p) => p.score).reduce((a, b) => a + b) / all.length;

    // 확정 저장 중에는 뒤로 가기로 벗어나지 않게 막는다
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 8,
          title: const Text(
            'AI 최적 매칭 결과',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              '${all.length}쌍 배정 · 평균 궁합 ${avg.toStringAsFixed(1)}점',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '그룹마다 궁합 점수의 합이 가장 큰 조합이에요. 확정하지 않을 쌍은 체크를 해제하세요.'
              '${r.leftovers.isEmpty ? '' : ' 짝을 찾지 못한 학생 ${r.leftovers.length}명은 맨 아래에 있어요.'}',
              style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            for (final g in r.groups)
              if (g.pairs.isNotEmpty) ...[
                _sectionHeader(g.groupKey, 'AI 점수'),
                for (final p in g.pairs) _pairCard(p),
                const SizedBox(height: 10),
              ],
            if (r.crossGroupPairs.isNotEmpty) ...[
              _sectionHeader(
                '남은 학생끼리 (같은 동)',
                'AI 점수',
                note: '조건이 같은 짝이 없어 같은 동의 남은 학생끼리 맞췄어요.',
              ),
              for (final p in r.crossGroupPairs) _pairCard(p),
              const SizedBox(height: 10),
            ],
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
              onPressed: (_saving || _selected.isEmpty) ? null : _confirm,
              icon: const Icon(Icons.check_circle_rounded),
              label: Text(
                _saving ? '저장 중...' : '선택한 ${_selected.length}쌍 확정하기',
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, String badge, {String? note}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 제목이 길면 줄을 바꾸고, 배지는 오른쪽에 그대로 둔다
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.blue,
                  ),
                ),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(
              note,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pairCard(TeacherPair p) {
    final score = p.score;
    final scoreColor = score >= 80
        ? AppColors.blue
        : score >= 65
        ? AppColors.caution
        : AppColors.danger;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: WhitePanel(
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: p.selected,
              activeColor: AppColors.blue,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => p.selected = v ?? false),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p.a.label}  ·  ${p.b.label}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${score.toStringAsFixed(1)}점',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: scoreColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '생활패턴 ${p.patternScore.toStringAsFixed(1)}점 × 70%  +  '
                    '생활습관 ${p.habitScore.toStringAsFixed(1)}점 × 30%',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.reason,
                    style: const TextStyle(fontSize: 13.5, height: 1.45),
                  ),
                  if (p.warning != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      p.warning!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.caution,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  // 두 학생의 전체 정보는 접어 두고 필요할 때 펼친다
                  FoldableCard(
                    inline: true,
                    title: '두 학생 정보 비교',
                    summary:
                        '취침 ${p.a.profile.sleep} / ${p.b.profile.sleep} · '
                        '체류 ${p.a.profile.stayLabel} / ${p.b.profile.stayLabel}',
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _studentBox(p.a)),
                        const SizedBox(width: 8),
                        Expanded(child: _studentBox(p.b)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _studentBox(TeacherStudent s) {
    final r = s.profile;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      // AI가 비교한 모든 항목을 그대로 보여준다
      child: Text(
        '${s.name} (${s.id})${s.wantsAuto ? '\n자동 매칭 희망' : ''}\n'
        '취침 ${r.sleep} · 기상 ${r.wake}\n'
        '첫 수업 ${r.firstClass}\n'
        '체류 ${r.stayLabel}\n'
        '음주 주${r.drinkingPerWeek}회 · 청소 주${r.cleaningPerWeek}회\n'
        '방 안 식사 ${roomOptionLabel(r.eatInRoom)} · 통화 ${roomOptionLabel(r.callInRoom)}\n'
        '잠귀 ${lightSleeperLabel(r.lightSleeper)} · 코골이 ${snoringLabel(r.snoring)}\n'
        '중요 습관: ${s.priorities.take(3).join(' > ')}',
        style: const TextStyle(fontSize: 11.5, height: 1.5),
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
                InfoPill(text: '${s.label} · ${s.groupKey}'),
            ],
          ),
        ],
      ),
    );
  }
}
