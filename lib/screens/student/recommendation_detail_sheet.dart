// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 표기 함수들을 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 내 프로필 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 공통 색상·패널을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 상세 시트 공용 조각을 가져온다
import 'package:dorm_mate/ui/detail_widgets.dart';
// 추천 결과 모델을 가져온다
import 'package:dorm_mate/models/recommendation.dart';

/// 추천 후보 한 명의 상세 정보를 아래에서 올라오는 시트로 보여준다.
///
/// [isLiked]는 지금 신청한 상태인지 묻는 함수, [onToggleLike]는 신청/취소를 실제로 하는 함수다.
/// (신청 상태는 결과 화면이 관리하고, 시트는 바뀐 상태를 다시 읽어서 그린다)
Future<void> showRecommendationDetail(
  // 시트를 띄울 화면
  BuildContext context, {
  // 추천 항목
  required AiRecommendation item,
  // 순위
  required int rank,
  // 내 프로필
  required RegisteredUserProfile me,
  // 내 체류 표시
  required String myStayLabel,
  // 신청했는지 묻는 함수
  required bool Function() isLiked,
  // 신청/취소 함수
  required Future<void> Function() onToggleLike,
}) {
  // 공용 바텀시트
  return showAppSheet(
    // 화면
    context,
    // 시트 내용
    (_) => _RecommendationDetailSheet(
      // 항목
      item: item,
      // 순위
      rank: rank,
      // 나
      me: me,
      // 내 체류
      myStayLabel: myStayLabel,
      // 신청 여부
      isLiked: isLiked,
      // 신청/취소
      onToggleLike: onToggleLike,
    ),
  );
}

// 추천 상세 시트 (하트 버튼 진행 상태를 가져서 StatefulWidget)
class _RecommendationDetailSheet extends StatefulWidget {
  // 항목
  final AiRecommendation item;
  // 순위
  final int rank;
  // 나
  final RegisteredUserProfile me;
  // 내 체류
  final String myStayLabel;
  // 신청 여부
  final bool Function() isLiked;
  // 신청/취소
  final Future<void> Function() onToggleLike;

  // 생성자
  const _RecommendationDetailSheet({
    // 항목
    required this.item,
    // 순위
    required this.rank,
    // 나
    required this.me,
    // 내 체류
    required this.myStayLabel,
    // 신청 여부
    required this.isLiked,
    // 신청/취소
    required this.onToggleLike,
  });

  // 상태 객체를 만든다
  @override
  State<_RecommendationDetailSheet> createState() =>
      // 상태
      _RecommendationDetailSheetState();
}

// 시트 상태
class _RecommendationDetailSheetState
    extends State<_RecommendationDetailSheet> {
  // 신청 처리 중인지
  bool _busy = false;

  // 하트를 눌렀을 때
  Future<void> _toggleLike() async {
    // 처리 중 표시
    setState(() => _busy = true);
    // 실제 신청/취소 (결과 화면이 처리)
    await widget.onToggleLike();
    // 끝나면 처리 중 해제 (바뀐 신청 상태도 다시 그린다)
    if (mounted) setState(() => _busy = false);
  }

  // 시트를 그린다
  @override
  Widget build(BuildContext context) {
    // 추천 항목
    final item = widget.item;
    // 끌어서 높이를 바꾸는 시트
    return DraggableScrollableSheet(
      // 내용만큼만
      expand: false,
      // 처음 90%
      initialChildSize: 0.9,
      // 최소 50%
      minChildSize: 0.5,
      // 최대 95%
      maxChildSize: 0.95,
      // 스크롤 목록
      builder: (_, scrollController) => ListView(
        // 시트 끌기와 연결
        controller: scrollController,
        // 여백
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        // 내용
        children: [
          // 손잡이
          const SheetHandle(),
          // 간격
          const SizedBox(height: 14),
          // 점수 게이지 + 이름 + 하트
          ScoreHeader(
            // 종합 점수
            score: item.totalScore,
            // '추천 n위' 배지
            badge: RankBadge(rank: widget.rank, prefix: '추천 '),
            // 닉네임
            title: item.profile.displayName,
            // 동 · 흡연 · 점수 (두 글자를 이어 붙임)
            subtitle:
                '${item.profile.dorm} · ${item.profile.smoking == 'O' ? '흡연' : '비흡연'} · '
                '궁합 ${item.totalScore.toStringAsFixed(1)}점',
            // 오른쪽 하트 버튼
            trailing: _LikeButton(
              // 지금 신청 상태
              liked: widget.isLiked(),
              // 처리 중
              busy: _busy,
              // 누르면
              onPressed: _toggleLike,
            ),
          ),
          // 간격
          const SizedBox(height: 14),
          // 생활패턴·생활습관 점수 막대
          ScoreBreakdown(
            // 생활패턴
            patternScore: item.patternScore,
            // 생활습관
            habitScore: item.habitScore,
          ),
          // 간격
          const SizedBox(height: 12),
          // AI 추천 이유 카드
          NoteCard.ai(title: 'AI 추천 이유', lines: [item.reason]),
          // 주의사항이 있으면
          if (item.warnings.isNotEmpty) ...[
            // 간격
            const SizedBox(height: 10),
            // 주의 카드
            NoteCard.caution(title: '미리 이야기해 볼 부분', lines: item.warnings),
          ],
          // 간격
          const SizedBox(height: 12),
          // 나와 상대 비교표
          _ComparisonCard(
            // 나
            me: widget.me,
            // 내 체류
            myStayLabel: widget.myStayLabel,
            // 상대
            partner: item.profile,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 신청 버튼 (하트)

// 하트 버튼 + 아래 글자
class _LikeButton extends StatelessWidget {
  // 신청했는지
  final bool liked;
  // 처리 중인지
  final bool busy;
  // 누름 처리
  final VoidCallback onPressed;

  // 생성자
  const _LikeButton({
    // 신청 여부
    required this.liked,
    // 처리 중
    required this.busy,
    // 누름 처리
    required this.onPressed,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 내용만큼만
      mainAxisSize: MainAxisSize.min,
      // 내용
      children: [
        // 연한 배경 아이콘 버튼
        IconButton.filledTonal(
          // 처리 중이면 비활성
          onPressed: busy ? null : onPressed,
          // 버튼 색
          style: IconButton.styleFrom(
            // 신청했으면 연한 빨강, 아니면 회색
            backgroundColor: liked
                ? AppColors.dangerLight
                : AppColors.background,
          ),
          // 크기가 바뀌는 애니메이션
          icon: AnimatedScale(
            // 신청하면 조금 커진다
            scale: liked ? 1.15 : 1,
            // 0.18초
            duration: const Duration(milliseconds: 180),
            // 살짝 튀는 움직임
            curve: Curves.easeOutBack,
            // 하트 아이콘
            child: Icon(
              // 꽉 찬 하트 / 빈 하트
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              // 빨강 / 회색
              color: liked ? AppColors.danger : AppColors.muted,
            ),
          ),
        ),
        // 아래 글자
        Text(
          // 신청함 / 신청
          liked ? '신청함' : '신청',
          // 글자 모양
          style: TextStyle(
            // 크기 11
            fontSize: 11,
            // 굵게
            fontWeight: FontWeight.w700,
            // 빨강 / 회색
            color: liked ? AppColors.danger : AppColors.muted,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 나와 상대 비교표

// 나와 상대 비교 카드
class _ComparisonCard extends StatelessWidget {
  // 나
  final RegisteredUserProfile me;
  // 내 체류
  final String myStayLabel;
  // 상대
  final Roommate partner;

  // 생성자
  const _ComparisonCard({
    // 나
    required this.me,
    // 내 체류
    required this.myStayLabel,
    // 상대
    required this.partner,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final p = partner;
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      // 세로 배치
      child: Column(
        // 가로 꽉
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // 내용
        children: [
          // 머리줄: 나 / 상대 이름
          _CompareHeader(partnerName: p.displayName),
          // 소제목
          const CompareSectionLabel('생활패턴'),
          // 취침 비교
          _CompareRow(label: '취침', mine: me.sleep, theirs: p.sleep),
          // 기상 비교
          _CompareRow(label: '기상', mine: me.wake, theirs: p.wake),
          // 체류 비교
          _CompareRow(
            // 항목
            label: '체류',
            // 내 체류 (짧게)
            mine: Roommate.shortStay(myStayLabel),
            // 상대 체류 (짧게)
            theirs: Roommate.shortStay(p.stayLabel),
          ),
          // 요일별 첫 수업 표
          WeekdayCompare(
            // 표 제목
            title: '요일별 첫 수업',
            // 윗줄: 나
            top: [for (final v in me.dailyFirstClasses) firstClassLabel(v)],
            // 아랫줄: 상대
            bottom: firstClassesFromSummary(p.firstClass),
          ),
          // 소제목
          const CompareSectionLabel('생활습관'),
          // 음주 비교
          _CompareRow(
            // 항목
            label: '음주',
            // 나
            mine: '주 ${me.drinkingPerWeek}회',
            // 상대
            theirs: '주 ${p.drinkingPerWeek}회',
          ),
          // 청소 비교
          _CompareRow(
            // 항목
            label: '청소',
            // 나
            mine: '주 ${me.cleaningPerWeek}회',
            // 상대
            theirs: '주 ${p.cleaningPerWeek}회',
          ),
          // 방 안 식사 비교
          _CompareRow(
            // 항목
            label: '방 안 식사',
            // 나
            mine: roomOptionLabel(me.eatInRoom),
            // 상대
            theirs: roomOptionLabel(p.eatInRoom),
          ),
          // 방 안 통화 비교
          _CompareRow(
            // 항목
            label: '방 안 통화',
            // 나
            mine: roomOptionLabel(me.callInRoom),
            // 상대
            theirs: roomOptionLabel(p.callInRoom),
          ),
          // 잠귀 비교
          _CompareRow(
            // 항목
            label: '잠귀',
            // 나
            mine: lightSleeperLabel(me.lightSleeper),
            // 상대
            theirs: lightSleeperLabel(p.lightSleeper),
          ),
          // 코골이 비교 (마지막 줄)
          _CompareRow(
            // 항목
            label: '코골이',
            // 나
            mine: snoringLabel(me.snoring),
            // 상대
            theirs: snoringLabel(p.snoring),
            // 마지막 줄 (아래 선 없음)
            last: true,
          ),
        ],
      ),
    );
  }
}

/// 비교표 맨 위: 나 / 상대 이름
class _CompareHeader extends StatelessWidget {
  // 상대 닉네임
  final String partnerName;

  // 생성자
  const _CompareHeader({required this.partnerName});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 머리줄 글자 모양
    const style = TextStyle(
      // 크기 13
      fontSize: 13,
      // 아주 굵게
      fontWeight: FontWeight.w800,
      // 회색
      color: AppColors.muted,
    );
    // 가로 배치
    return Row(
      // 내용
      children: [
        // 남는 너비
        const Expanded(
          // 카드 제목
          child: Text(
            // 글자
            '나와 비교',
            // 글자 모양
            style: TextStyle(
              // 크기 17
              fontSize: 17,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
            ),
          ),
        ),
        // '나' 칸 (값 칸과 같은 너비)
        const SizedBox(
          // 너비
          width: _CompareRow.valueWidth,
          // 글자
          child: Text('나', textAlign: TextAlign.center, style: style),
        ),
        // 상대 이름 칸
        SizedBox(
          // 너비
          width: _CompareRow.valueWidth,
          // 상대 닉네임
          child: Text(
            // 글자
            partnerName,
            // 한 줄
            maxLines: 1,
            // 넘치면 ...
            overflow: TextOverflow.ellipsis,
            // 가운데 정렬
            textAlign: TextAlign.center,
            // 파란 글자
            style: style.copyWith(color: AppColors.blue),
          ),
        ),
        // 체크 표시 칸 자리
        const SizedBox(width: _CompareRow.markWidth),
      ],
    );
  }
}

/// 비교 한 줄: 항목 · 나 · 상대 · (같으면 체크)
class _CompareRow extends StatelessWidget {
  // 값 칸 너비
  static const valueWidth = 92.0;
  // 체크 칸 너비
  static const markWidth = 22.0;

  // 항목 이름
  final String label;
  // 내 값
  final String mine;
  // 상대 값
  final String theirs;

  /// 표의 마지막 줄이면 아래 구분선을 그리지 않는다
  final bool last;

  // 생성자
  const _CompareRow({
    // 항목
    required this.label,
    // 내 값
    required this.mine,
    // 상대 값
    required this.theirs,
    // 마지막 줄 (기본 아님)
    this.last = false,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 두 값이 같은지
    final same = mine == theirs;
    // 줄 상자
    return Container(
      // 위아래 여백
      padding: const EdgeInsets.symmetric(vertical: 8),
      // 마지막 줄은 선 없음, 아니면 아래 선
      decoration: last
          ? null
          : const BoxDecoration(
              // 아래쪽 연한 선
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
      // 가로 배치
      child: Row(
        // 칸들
        children: [
          // 남는 너비
          Expanded(
            // 항목 이름
            child: Text(
              // 글자
              label,
              // 크기 14, 회색
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ),
          // 내 값 칸
          _value(mine, same),
          // 상대 값 칸
          _value(theirs, same),
          // 체크 칸
          SizedBox(
            // 너비
            width: markWidth,
            // 같으면 체크 아이콘
            child: same
                ? const Icon(
                    // 체크 원
                    Icons.check_circle_rounded,
                    // 크기
                    size: 16,
                    // 파랑
                    color: AppColors.blue,
                  )
                // 다르면 비움
                : null,
          ),
        ],
      ),
    );
  }

  // 값 칸 하나
  Widget _value(String text, bool same) => SizedBox(
    // 고정 너비
    width: valueWidth,
    // 값 글자
    child: Text(
      // 글자
      text,
      // 가운데 정렬
      textAlign: TextAlign.center,
      // 글자 모양
      style: TextStyle(
        // 크기 14
        fontSize: 14,
        // 굵게
        fontWeight: FontWeight.w700,
        // 같으면 파랑, 다르면 기본색
        color: same ? AppColors.blue : AppColors.text,
      ),
    ),
  );
}
