// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 요일 이름(weekdayShort)을 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 상세 시트에서 같이 쓰는 조각들.
/// 학생 추천 상세(recommendation_detail_sheet)와 관리자 두 학생 비교(teacher_pair_detail_sheet),
/// 학생 프로필 시트, 추천 결과 카드가 함께 쓴다.

/// 아래에서 올라오는 시트를 이 앱 모양(연한 회색 배경, 위쪽 둥근 모서리)으로 연다
Future<void> showAppSheet(BuildContext context, WidgetBuilder builder) {
  // 바텀시트 열기
  return showModalBottomSheet<void>(
    // 화면
    context: context,
    // 높이를 내용이 정한다 (화면 절반 제한 없음)
    isScrollControlled: true,
    // 연한 회색 배경
    backgroundColor: AppColors.background,
    // 모양
    shape: const RoundedRectangleBorder(
      // 위쪽만 둥글게
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    // 내용
    builder: builder,
  );
}

/// 시트 맨 위의 작은 손잡이 막대
class SheetHandle extends StatelessWidget {
  // 생성자
  const SheetHandle({super.key});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가운데
    return Center(
      // 막대
      child: Container(
        // 너비 40
        width: 40,
        // 높이 4
        height: 4,
        // 꾸미기
        decoration: BoxDecoration(
          // 연한 회색
          color: AppColors.border,
          // 완전히 둥글게
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

/// 'N위' 배지 (1위는 진한 파랑). [prefix]를 주면 '추천 N위'처럼 앞에 붙인다
class RankBadge extends StatelessWidget {
  // 순위
  final int rank;
  // 앞에 붙일 글자
  final String prefix;

  // 생성자
  const RankBadge({super.key, required this.rank, this.prefix = ''});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 1위인지
    final top = rank == 1;
    // 배지 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      // 꾸미기
      decoration: BoxDecoration(
        // 1위는 진한 파랑, 아니면 연한 파랑
        color: top ? AppColors.blue : AppColors.lightBlue,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(6),
      ),
      // 글자
      child: Text(
        // '추천 1위' 등
        '$prefix$rank위',
        // 글자 모양
        style: TextStyle(
          // 크기 12
          fontSize: 12,
          // 아주 굵게
          fontWeight: FontWeight.w800,
          // 1위는 흰 글자, 아니면 파랑
          color: top ? Colors.white : AppColors.blue,
        ),
      ),
    );
  }
}

/// 상세 시트 머리: 점수 게이지 · 순위 배지 · 제목 · 한 줄 설명 · (오른쪽 버튼)
class ScoreHeader extends StatelessWidget {
  // 점수
  final double score;
  // 배지
  final Widget badge;
  // 제목
  final String title;
  // 설명
  final String subtitle;
  // 오른쪽 위젯 (선택)
  final Widget? trailing;

  // 생성자
  const ScoreHeader({
    // 위젯 키
    super.key,
    // 점수
    required this.score,
    // 배지
    required this.badge,
    // 제목
    required this.title,
    // 설명
    required this.subtitle,
    // 오른쪽 위젯
    this.trailing,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.all(16),
      // 가로 배치
      child: Row(
        // 내용
        children: [
          // 큰 점수 게이지
          ScoreRing(score: score, size: 72),
          // 간격
          const SizedBox(width: 16),
          // 남는 너비
          Expanded(
            // 세로 배치
            child: Column(
              // 왼쪽 정렬
              crossAxisAlignment: CrossAxisAlignment.start,
              // 내용
              children: [
                // 순위 배지
                badge,
                // 간격
                const SizedBox(height: 6),
                // 제목
                Text(
                  // 글자
                  title,
                  // 글자 모양
                  style: const TextStyle(
                    // 크기 20
                    fontSize: 20,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 기본 글자색
                    color: AppColors.text,
                  ),
                ),
                // 간격
                const SizedBox(height: 2),
                // 설명
                Text(
                  // 글자
                  subtitle,
                  // 크기 13, 회색
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          // 오른쪽 위젯 (있을 때만)
          ?trailing,
        ],
      ),
    );
  }
}

/// 점수 구성: 생활패턴 70% + 생활습관 30% 막대 두 개
class ScoreBreakdown extends StatelessWidget {
  // 생활패턴 점수
  final double patternScore;
  // 생활습관 점수
  final double habitScore;

  // 생성자
  const ScoreBreakdown({
    // 위젯 키
    super.key,
    // 생활패턴
    required this.patternScore,
    // 생활습관
    required this.habitScore,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      // 세로 배치
      child: Column(
        // 내용
        children: [
          // 생활패턴 막대
          _ScoreBar(label: '생활패턴', weight: '70%', score: patternScore),
          // 간격
          const SizedBox(height: 12),
          // 생활습관 막대
          _ScoreBar(label: '생활습관', weight: '30%', score: habitScore),
        ],
      ),
    );
  }
}

/// 점수 막대 한 줄: 항목 · 반영 비율 · 점수
class _ScoreBar extends StatelessWidget {
  // 항목 이름
  final String label;
  // 반영 비율
  final String weight;
  // 점수
  final double score;

  // 생성자
  const _ScoreBar({
    // 항목
    required this.label,
    // 비율
    required this.weight,
    // 점수
    required this.score,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 글자 줄
        Row(
          // 내용
          children: [
            // 줄어들 수 있게
            Flexible(
              // 항목 이름
              child: Text(
                // 글자
                label,
                // 한 줄
                maxLines: 1,
                // 넘치면 ...
                overflow: TextOverflow.ellipsis,
                // 글자 모양
                style: const TextStyle(
                  // 크기 14
                  fontSize: 14,
                  // 굵게
                  fontWeight: FontWeight.w700,
                  // 기본 글자색
                  color: AppColors.text,
                ),
              ),
            ),
            // 간격
            const SizedBox(width: 6),
            // 줄어들 수 있게
            Flexible(
              // 반영 비율
              child: Text(
                // '반영 70%'
                '반영 $weight',
                // 한 줄
                maxLines: 1,
                // 넘치면 ...
                overflow: TextOverflow.ellipsis,
                // 크기 12, 회색
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            // 오른쪽으로 밀기
            const Spacer(),
            // 점수
            Text(
              // '85점'
              '${score.toStringAsFixed(0)}점',
              // 글자 모양
              style: const TextStyle(
                // 크기 14
                fontSize: 14,
                // 아주 굵게
                fontWeight: FontWeight.w800,
                // 파랑
                color: AppColors.blue,
              ),
            ),
          ],
        ),
        // 간격
        const SizedBox(height: 6),
        // 둥글게 자르기
        ClipRRect(
          // 완전히 둥글게
          borderRadius: BorderRadius.circular(99),
          // 막대
          child: LinearProgressIndicator(
            // 0~1 비율
            value: (score / 100).clamp(0.0, 1.0),
            // 높이 8
            minHeight: 8,
            // 빈 부분 색
            backgroundColor: AppColors.lightBlue,
            // 채운 부분 색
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
  // 아이콘
  final IconData icon;
  // 제목
  final String title;
  // 아이콘·제목 색
  final Color color;
  // 배경색
  final Color background;
  // 내용 줄들
  final List<String> lines;

  // 생성자 (모든 값 직접 지정)
  const NoteCard({
    // 위젯 키
    super.key,
    // 아이콘
    required this.icon,
    // 제목
    required this.title,
    // 색
    required this.color,
    // 배경색
    required this.background,
    // 내용
    required this.lines,
  });

  /// AI 추천 이유·코멘트 (파란 상자)
  const NoteCard.ai({super.key, required this.title, required this.lines})
    // 반짝이 아이콘
    : icon = Icons.auto_awesome_rounded,
      // 파랑
      color = AppColors.blue,
      // 연한 파랑 배경
      background = AppColors.lightBlue;

  /// 주의할 점 (노란 상자)
  const NoteCard.caution({super.key, required this.title, required this.lines})
    // 전구 아이콘
    : icon = Icons.tips_and_updates_outlined,
      // 주황
      color = AppColors.caution,
      // 노란 배경
      background = AppColors.warning;

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 색 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.all(14),
      // 꾸미기
      decoration: BoxDecoration(
        // 배경색
        color: background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(16),
      ),
      // 가로 배치
      child: Row(
        // 위쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 아이콘
          Icon(icon, size: 20, color: color),
          // 간격
          const SizedBox(width: 10),
          // 남는 너비
          Expanded(
            // 세로 배치
            child: Column(
              // 왼쪽 정렬
              crossAxisAlignment: CrossAxisAlignment.start,
              // 내용
              children: [
                // 제목
                Text(
                  // 글자
                  title,
                  // 글자 모양
                  style: TextStyle(
                    // 크기 15
                    fontSize: 15,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 지정 색
                    color: color,
                  ),
                ),
                // 간격
                const SizedBox(height: 4),
                // 줄마다
                for (final line in lines)
                  // 위 여백
                  Padding(
                    // 위 2
                    padding: const EdgeInsets.only(top: 2),
                    // 내용 글자
                    child: Text(
                      // 여러 줄이면 '·' 붙임, 단어 단위 줄바꿈
                      keepWords(lines.length > 1 ? '· $line' : line),
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 14
                        fontSize: 14,
                        // 기본 글자색
                        color: AppColors.text,
                        // 줄 간격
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
  // 소제목 글자
  final String text;

  // 생성자
  const CompareSectionLabel(this.text, {super.key});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 위아래 여백
    return Padding(
      // 위 14, 아래 2
      padding: const EdgeInsets.only(top: 14, bottom: 2),
      // 글자
      child: Text(
        // 소제목
        text,
        // 글자 모양
        style: const TextStyle(
          // 크기 12
          fontSize: 12,
          // 아주 굵게
          fontWeight: FontWeight.w800,
          // 파랑
          color: AppColors.blue,
          // 글자 사이 살짝 넓게
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// 요일별 첫 수업 비교: '요일별 첫 수업' 제목 아래 월~금 칸 (칸마다 윗줄 [top], 아랫줄 [bottom])
class WeekdayCompare extends StatelessWidget {
  // 제목
  final String title;
  // 윗줄 값들
  final List<String> top;
  // 아랫줄 값들
  final List<String> bottom;

  // 생성자
  const WeekdayCompare({
    // 위젯 키
    super.key,
    // 제목
    required this.title,
    // 윗줄
    required this.top,
    // 아랫줄
    required this.bottom,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // i번째 값 (없으면 '-')
    String at(List<String> list, int i) => i < list.length ? list[i] : '-';
    // 위아래 여백
    return Padding(
      // 위 10, 아래 4
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      // 세로 배치
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 제목
          Text(
            // 글자
            title,
            // 크기 13, 회색
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          // 간격
          const SizedBox(height: 8),
          // 요일 칸들
          Row(
            // 내용
            children: [
              // 월~금
              for (var i = 0; i < 5; i++)
                // 같은 너비로
                Expanded(
                  // 요일 한 칸
                  child: _DayCell(
                    // 요일 이름
                    day: weekdayShort[i],
                    // 윗줄 값
                    top: at(top, i),
                    // 아랫줄 값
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
  // 요일
  final String day;
  // 윗줄 값
  final String top;
  // 아랫줄 값
  final String bottom;

  // 생성자
  const _DayCell({required this.day, required this.top, required this.bottom});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 두 값이 같은지
    final same = top == bottom;
    // 값 글자 모양 (같거나 아랫줄이면 파랑)
    TextStyle style(bool isBottom) => TextStyle(
      // 크기 12
      fontSize: 12,
      // 굵게
      fontWeight: FontWeight.w700,
      // 파랑 / 기본색
      color: same || isBottom ? AppColors.blue : AppColors.text,
    );
    // 칸 상자
    return Container(
      // 좌우 바깥 여백
      margin: const EdgeInsets.symmetric(horizontal: 2),
      // 안쪽 여백
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      // 꾸미기
      decoration: BoxDecoration(
        // 같으면 연한 파랑, 다르면 회색
        color: same ? AppColors.lightBlue : AppColors.background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(10),
      ),
      // 세로 배치
      child: Column(
        // 내용
        children: [
          // 요일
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
          const SizedBox(height: 4),
          // 칸이 좁으면 글자를 줄인다
          FittedBox(
            // 줄이기만
            fit: BoxFit.scaleDown,
            // 윗줄 값
            child: Text(top, style: style(false)),
          ),
          // 칸이 좁으면 글자를 줄인다
          FittedBox(
            // 줄이기만
            fit: BoxFit.scaleDown,
            // 아랫줄 값
            child: Text(bottom, style: style(true)),
          ),
        ],
      ),
    );
  }
}
