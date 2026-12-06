import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 추천 후보 한 명의 상세 정보를 아래에서 올라오는 시트로 보여준다.
///
/// [isLiked]는 지금 신청한 상태인지 묻는 함수, [onToggleLike]는 신청/취소를 실제로 하는 함수다.
/// (신청 상태는 결과 화면이 관리하고, 시트는 바뀐 상태를 다시 읽어서 그린다)
Future<void> showRecommendationDetail(
  BuildContext context, {
  required AiRecommendation item,
  required int rank,
  required RegisteredUserProfile me,
  required String myStayLabel,
  required bool Function() isLiked,
  required Future<void> Function() onToggleLike,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _RecommendationDetailSheet(
      item: item,
      rank: rank,
      me: me,
      myStayLabel: myStayLabel,
      isLiked: isLiked,
      onToggleLike: onToggleLike,
    ),
  );
}

class _RecommendationDetailSheet extends StatefulWidget {
  final AiRecommendation item;
  final int rank;
  final RegisteredUserProfile me;
  final String myStayLabel;
  final bool Function() isLiked;
  final Future<void> Function() onToggleLike;

  const _RecommendationDetailSheet({
    required this.item,
    required this.rank,
    required this.me,
    required this.myStayLabel,
    required this.isLiked,
    required this.onToggleLike,
  });

  @override
  State<_RecommendationDetailSheet> createState() =>
      _RecommendationDetailSheetState();
}

class _RecommendationDetailSheetState
    extends State<_RecommendationDetailSheet> {
  bool _busy = false;

  Future<void> _toggleLike() async {
    setState(() => _busy = true);
    await widget.onToggleLike();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          const _SheetHandle(),
          const SizedBox(height: 14),
          _Header(
            item: item,
            rank: widget.rank,
            liked: widget.isLiked(),
            busy: _busy,
            onToggleLike: _toggleLike,
          ),
          const SizedBox(height: 14),
          _ScoreBreakdown(item: item),
          const SizedBox(height: 12),
          _NoteCard(
            icon: Icons.auto_awesome_rounded,
            title: 'AI 추천 이유',
            color: AppColors.blue,
            background: AppColors.lightBlue,
            lines: [item.reason],
          ),
          if (item.warnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            _NoteCard(
              icon: Icons.tips_and_updates_outlined,
              title: '미리 이야기해 볼 부분',
              color: AppColors.caution,
              background: AppColors.warning,
              lines: item.warnings,
            ),
          ],
          const SizedBox(height: 12),
          _ComparisonCard(
            me: widget.me,
            myStayLabel: widget.myStayLabel,
            partner: item.profile,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 머리: 점수 게이지 · 이름 · 신청 버튼

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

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

class _Header extends StatelessWidget {
  final AiRecommendation item;
  final int rank;
  final bool liked;
  final bool busy;
  final VoidCallback onToggleLike;

  const _Header({
    required this.item,
    required this.rank,
    required this.liked,
    required this.busy,
    required this.onToggleLike,
  });

  @override
  Widget build(BuildContext context) {
    final p = item.profile;
    return WhitePanel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ScoreRing(score: item.totalScore, size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RankChip(rank: rank),
                const SizedBox(height: 6),
                Text(
                  p.displayName,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${p.dorm} · ${p.smoking == 'O' ? '흡연' : '비흡연'} · '
                  '궁합 ${item.totalScore.toStringAsFixed(1)}점',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          _LikeButton(liked: liked, busy: busy, onPressed: onToggleLike),
        ],
      ),
    );
  }
}

class _RankChip extends StatelessWidget {
  final int rank;

  const _RankChip({required this.rank});

  @override
  Widget build(BuildContext context) {
    final top = rank == 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: top ? AppColors.blue : AppColors.lightBlue,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        top ? '추천 1위' : '추천 $rank위',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: top ? Colors.white : AppColors.blue,
        ),
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  final bool liked;
  final bool busy;
  final VoidCallback onPressed;

  const _LikeButton({
    required this.liked,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          onPressed: busy ? null : onPressed,
          style: IconButton.styleFrom(
            backgroundColor: liked
                ? AppColors.dangerLight
                : AppColors.background,
          ),
          icon: AnimatedScale(
            scale: liked ? 1.15 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            child: Icon(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: liked ? AppColors.danger : AppColors.muted,
            ),
          ),
        ),
        Text(
          liked ? '신청함' : '신청',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: liked ? AppColors.danger : AppColors.muted,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 점수 구성: 생활패턴 70% + 생활습관 30%

class _ScoreBreakdown extends StatelessWidget {
  final AiRecommendation item;

  const _ScoreBreakdown({required this.item});

  @override
  Widget build(BuildContext context) {
    return WhitePanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        children: [
          _ScoreBar(label: '생활패턴', weight: '70%', score: item.patternScore),
          const SizedBox(height: 12),
          _ScoreBar(label: '생활습관', weight: '30%', score: item.habitScore),
        ],
      ),
    );
  }
}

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
            Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '반영 $weight',
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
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

// ---------------------------------------------------------------- 추천 이유 · 주의할 점

class _NoteCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final Color background;
  final List<String> lines;

  const _NoteCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.background,
    required this.lines,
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
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      keepWords(lines.length > 1 ? '· $line' : line),
                      textAlign: TextAlign.left,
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

// ---------------------------------------------------------------- 나와 상대 비교표

class _ComparisonCard extends StatelessWidget {
  final RegisteredUserProfile me;
  final String myStayLabel;
  final Roommate partner;

  const _ComparisonCard({
    required this.me,
    required this.myStayLabel,
    required this.partner,
  });

  @override
  Widget build(BuildContext context) {
    final p = partner;
    return WhitePanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CompareHeader(partnerName: p.displayName),
          const _SectionLabel('생활패턴'),
          _CompareRow(label: '취침', mine: me.sleep, theirs: p.sleep),
          _CompareRow(label: '기상', mine: me.wake, theirs: p.wake),
          _CompareRow(
            label: '체류',
            mine: Roommate.shortStay(myStayLabel),
            theirs: Roommate.shortStay(p.stayLabel),
          ),
          _WeekdayClassTable(
            partnerName: p.displayName,
            mine: [for (final v in me.dailyFirstClasses) firstClassLabel(v)],
            theirs: firstClassesFromSummary(p.firstClass),
          ),
          const _SectionLabel('생활습관'),
          _CompareRow(
            label: '음주',
            mine: '주 ${me.drinkingPerWeek}회',
            theirs: '주 ${p.drinkingPerWeek}회',
          ),
          _CompareRow(
            label: '청소',
            mine: '주 ${me.cleaningPerWeek}회',
            theirs: '주 ${p.cleaningPerWeek}회',
          ),
          _CompareRow(
            label: '방 안 식사',
            mine: roomOptionLabel(me.eatInRoom),
            theirs: roomOptionLabel(p.eatInRoom),
          ),
          _CompareRow(
            label: '방 안 통화',
            mine: roomOptionLabel(me.callInRoom),
            theirs: roomOptionLabel(p.callInRoom),
          ),
          _CompareRow(
            label: '잠귀',
            mine: lightSleeperLabel(me.lightSleeper),
            theirs: lightSleeperLabel(p.lightSleeper),
          ),
          _CompareRow(
            label: '코골이',
            mine: snoringLabel(me.snoring),
            theirs: snoringLabel(p.snoring),
            last: true,
          ),
        ],
      ),
    );
  }
}

/// 비교표 맨 위: 나 / 상대 이름
class _CompareHeader extends StatelessWidget {
  final String partnerName;

  const _CompareHeader({required this.partnerName});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w800,
      color: AppColors.muted,
    );
    return Row(
      children: [
        const Expanded(
          child: Text(
            '나와 비교',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
        ),
        const SizedBox(
          width: _CompareRow.valueWidth,
          child: Text('나', textAlign: TextAlign.center, style: style),
        ),
        SizedBox(
          width: _CompareRow.valueWidth,
          child: Text(
            partnerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: style.copyWith(color: AppColors.blue),
          ),
        ),
        const SizedBox(width: _CompareRow.markWidth),
      ],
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
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// 비교 한 줄: 항목 · 나 · 상대 · (같으면 체크)
class _CompareRow extends StatelessWidget {
  static const valueWidth = 92.0;
  static const markWidth = 22.0;

  final String label;
  final String mine;
  final String theirs;

  /// 표의 마지막 줄이면 아래 구분선을 그리지 않는다
  final bool last;

  const _CompareRow({
    required this.label,
    required this.mine,
    required this.theirs,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final same = mine == theirs;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
          ),
          _value(mine, same),
          _value(theirs, same),
          SizedBox(
            width: markWidth,
            child: same
                ? const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.blue,
                  )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _value(String text, bool same) => SizedBox(
    width: valueWidth,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: same ? AppColors.blue : AppColors.text,
      ),
    ),
  );
}

/// 요일별 첫 수업: 월~금을 한 줄씩 나와 상대로 나란히 (같은 요일이 같으면 파랗게)
class _WeekdayClassTable extends StatelessWidget {
  final String partnerName;
  final List<String> mine;
  final List<String> theirs;

  const _WeekdayClassTable({
    required this.partnerName,
    required this.mine,
    required this.theirs,
  });

  @override
  Widget build(BuildContext context) {
    String at(List<String> list, int i) => i < list.length ? list[i] : '-';
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 칸마다 윗줄이 나, 아랫줄(파랑)이 상대
          Row(
            children: [
              const Text(
                '요일별 첫 수업',
                style: TextStyle(fontSize: 13.5, color: AppColors.muted),
              ),
              const Spacer(),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: '윗줄 나 · 아랫줄 '),
                      TextSpan(
                        text: partnerName,
                        style: const TextStyle(color: AppColors.blue),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: _DayCell(
                    day: weekdayShort[i],
                    mine: at(mine, i),
                    theirs: at(theirs, i),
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
  final String mine;
  final String theirs;

  const _DayCell({required this.day, required this.mine, required this.theirs});

  @override
  Widget build(BuildContext context) {
    final same = mine == theirs;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8),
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
          Text(mine, style: _style(same, mine: true)),
          Text(theirs, style: _style(same, mine: false)),
        ],
      ),
    );
  }

  TextStyle _style(bool same, {required bool mine}) => TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: same || !mine ? AppColors.blue : AppColors.text,
  );
}
