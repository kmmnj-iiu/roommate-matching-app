import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/ui/detail_widgets.dart';
import 'package:dorm_mate/models/recommendation.dart';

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
  return showAppSheet(
    context,
    (_) => _RecommendationDetailSheet(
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
          const SheetHandle(),
          const SizedBox(height: 14),
          ScoreHeader(
            score: item.totalScore,
            badge: RankBadge(rank: widget.rank, prefix: '추천 '),
            title: item.profile.displayName,
            subtitle:
                '${item.profile.dorm} · ${item.profile.smoking == 'O' ? '흡연' : '비흡연'} · '
                '궁합 ${item.totalScore.toStringAsFixed(1)}점',
            trailing: _LikeButton(
              liked: widget.isLiked(),
              busy: _busy,
              onPressed: _toggleLike,
            ),
          ),
          const SizedBox(height: 14),
          ScoreBreakdown(
            patternScore: item.patternScore,
            habitScore: item.habitScore,
          ),
          const SizedBox(height: 12),
          NoteCard.ai(title: 'AI 추천 이유', lines: [item.reason]),
          if (item.warnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            NoteCard.caution(title: '미리 이야기해 볼 부분', lines: item.warnings),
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

// ---------------------------------------------------------------- 신청 버튼 (하트)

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
          const CompareSectionLabel('생활패턴'),
          _CompareRow(label: '취침', mine: me.sleep, theirs: p.sleep),
          _CompareRow(label: '기상', mine: me.wake, theirs: p.wake),
          _CompareRow(
            label: '체류',
            mine: Roommate.shortStay(myStayLabel),
            theirs: Roommate.shortStay(p.stayLabel),
          ),
          WeekdayCompare(
            title: '요일별 첫 수업',
            top: [for (final v in me.dailyFirstClasses) firstClassLabel(v)],
            bottom: firstClassesFromSummary(p.firstClass),
          ),
          const CompareSectionLabel('생활습관'),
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
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: AppColors.muted,
    );
    return Row(
      children: [
        const Expanded(
          child: Text(
            '나와 비교',
            style: TextStyle(
              fontSize: 17,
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
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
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
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: same ? AppColors.blue : AppColors.text,
      ),
    ),
  );
}
