// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 표기 함수(roomOptionLabel 등)를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 체류 짧은 표기(shortStay)를 쓰기 위해 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 공통 색상·패널을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 상세 시트 공용 조각을 가져온다
import 'package:dorm_mate/ui/detail_widgets.dart';
// 선생님용 모델(TeacherPair, TeacherStudent)을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';

/// AI 일괄 매칭 결과의 한 쌍을 아래에서 올라오는 시트로 보여준다
/// (점수 게이지와 구성, AI 코멘트, 주의할 점, 두 학생 정보 비교)
Future<void> showPairDetail(
  // 시트를 띄울 화면
  BuildContext context, {
  // 보여줄 쌍
  required TeacherPair pair,
  // 몇 번째 쌍인지 (순위 배지)
  required int rank,
}) {
  // 공용 바텀시트로 띄운다
  return showAppSheet(context, (_) => _PairDetailSheet(pair: pair, rank: rank));
}

/// 한 쌍의 상세: 점수 게이지와 구성, AI 코멘트, 주의사항, 두 학생 정보 비교
class _PairDetailSheet extends StatelessWidget {
  // 쌍
  final TeacherPair pair;
  // 순위
  final int rank;

  // 생성자
  const _PairDetailSheet({required this.pair, required this.rank});

  // 시트를 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final p = pair;
    // 끌어서 높이를 바꾸는 시트
    return DraggableScrollableSheet(
      // 내용만큼만
      expand: false,
      // 처음 높이 85%
      initialChildSize: 0.85,
      // 최소 50%
      minChildSize: 0.5,
      // 최대 95%
      maxChildSize: 0.95,
      // 시트 안 스크롤 목록
      builder: (_, controller) => ListView(
        // 시트 끌기와 스크롤 연결
        controller: controller,
        // 안쪽 여백
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        // 내용
        children: [
          // 손잡이 막대
          const SheetHandle(),
          // 간격
          const SizedBox(height: 14),
          // 점수 게이지 + 제목
          ScoreHeader(
            // 종합 점수
            score: p.score,
            // 순위 배지
            badge: RankBadge(rank: rank),
            // 두 학생 실명
            title: '${p.a.name} · ${p.b.name}',
            // 그룹과 점수
            subtitle: '${p.a.groupKey} · 궁합 ${p.score.toStringAsFixed(1)}점',
          ),
          // 간격
          const SizedBox(height: 12),
          // 생활패턴·생활습관 점수 막대
          ScoreBreakdown(
            // 생활패턴 점수
            patternScore: p.patternScore,
            // 생활습관 점수
            habitScore: p.habitScore,
          ),
          // 간격
          const SizedBox(height: 12),
          // AI 코멘트 카드
          NoteCard.ai(
            // 카드 제목
            title: 'AI 매칭 코멘트',
            // 이유가 없으면 안내 문구
            lines: [p.reason.isEmpty ? 'AI 코멘트가 없어요.' : p.reason],
          ),
          // 주의사항이 있을 때만
          if (p.warning != null) ...[
            // 간격
            const SizedBox(height: 10),
            // 주의 카드
            NoteCard.caution(title: '주의할 점', lines: [p.warning!]),
          ],
          // 간격
          const SizedBox(height: 12),
          // 두 학생 비교표
          _ComparisonCard(a: p.a, b: p.b),
        ],
      ),
    );
  }
}

/// 두 학생 정보 비교표: 항목 · A · B (같으면 파랗게)
class _ComparisonCard extends StatelessWidget {
  // 왼쪽 학생
  final TeacherStudent a;
  // 오른쪽 학생
  final TeacherStudent b;

  // 생성자
  const _ComparisonCard({required this.a, required this.b});

  // 비교표를 그린다
  @override
  Widget build(BuildContext context) {
    // 왼쪽 학생 프로필
    final x = a.profile;
    // 오른쪽 학생 프로필
    final y = b.profile;
    // 매칭 방식 표기
    String pref(TeacherStudent s) => s.wantsAuto ? '자동 희망' : '직접 선택';
    // 중요 습관 상위 3개 표기
    String top3(TeacherStudent s) => s.priorities.take(3).join(' > ');

    // 생활패턴 줄들 (항목, 왼쪽 값, 오른쪽 값)
    final pattern = [
      // 취침
      ('취침', x.sleep, y.sleep),
      // 기상
      ('기상', x.wake, y.wake),
      // 체류 (짧은 표기)
      ('체류', Roommate.shortStay(x.stayLabel), Roommate.shortStay(y.stayLabel)),
    ];
    // 생활습관 줄들
    final habits = [
      // 음주
      ('음주', '주 ${x.drinkingPerWeek}회', '주 ${y.drinkingPerWeek}회'),
      // 청소
      ('청소', '주 ${x.cleaningPerWeek}회', '주 ${y.cleaningPerWeek}회'),
      // 방 안 식사
      ('방 안 식사', roomOptionLabel(x.eatInRoom), roomOptionLabel(y.eatInRoom)),
      // 방 안 통화
      ('방 안 통화', roomOptionLabel(x.callInRoom), roomOptionLabel(y.callInRoom)),
      // 잠귀
      (
        // 항목 이름
        '잠귀',
        // 왼쪽
        lightSleeperLabel(x.lightSleeper),
        // 오른쪽
        lightSleeperLabel(y.lightSleeper),
      ),
      // 코골이
      ('코골이', snoringLabel(x.snoring), snoringLabel(y.snoring)),
    ];

    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      // 세로 배치
      child: Column(
        // 가로 꽉
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // 내용
        children: [
          // 머리줄: 두 학생 이름과 학번
          _CompareRow(
            // 머리줄 제목
            label: '두 학생 비교',
            // 왼쪽 이름
            left: a.name,
            // 오른쪽 이름
            right: b.name,
            // 왼쪽 학번
            leftSub: a.id,
            // 오른쪽 학번
            rightSub: b.id,
            // 머리줄 모양
            header: true,
          ),
          // 소제목
          const CompareSectionLabel('생활패턴'),
          // 생활패턴 줄마다
          for (final (label, l, r) in pattern)
            // 비교 한 줄
            _CompareRow(label: label, left: l, right: r),
          // 요일별 첫 수업 비교 표
          WeekdayCompare(
            // 표 제목
            title: '요일별 첫 수업 (위: 왼쪽 학생, 아래: 오른쪽 학생)',
            // 윗줄: 왼쪽 학생
            top: firstClassesFromSummary(x.firstClass),
            // 아랫줄: 오른쪽 학생
            bottom: firstClassesFromSummary(y.firstClass),
          ),
          // 소제목
          const CompareSectionLabel('생활습관'),
          // 생활습관 줄마다
          for (final (label, l, r) in habits)
            // 비교 한 줄
            _CompareRow(label: label, left: l, right: r),
          // 소제목
          const CompareSectionLabel('그 밖에'),
          // 매칭 방식 비교
          _CompareRow(label: '매칭 방식', left: pref(a), right: pref(b)),
          // 중요 습관 비교
          _CompareRow(label: '중요 습관', left: top3(a), right: top3(b)),
        ],
      ),
    );
  }
}

/// 비교 한 줄: 항목 · A 값 · B 값 (같으면 파랗게)
class _CompareRow extends StatelessWidget {
  // 항목 이름
  final String label;
  // 왼쪽 값
  final String left;
  // 오른쪽 값
  final String right;
  // 머리줄인지
  final bool header;
  // 왼쪽 작은 글씨
  final String? leftSub; // 값 아래 작은 글씨 (머리줄의 학번)
  // 오른쪽 작은 글씨
  final String? rightSub;

  // 생성자
  const _CompareRow({
    // 항목
    required this.label,
    // 왼쪽
    required this.left,
    // 오른쪽
    required this.right,
    // 머리줄 (기본 아님)
    this.header = false,
    // 왼쪽 작은 글씨
    this.leftSub,
    // 오른쪽 작은 글씨
    this.rightSub,
  });

  // 한 줄을 그린다
  @override
  Widget build(BuildContext context) {
    // 머리줄이 아니고 두 값이 같으면 true
    final same = !header && left == right;
    // 값 글자 모양
    TextStyle valueStyle(bool isRight) => TextStyle(
      // 크기 13
      fontSize: 13,
      // 머리줄은 더 굵게
      fontWeight: header ? FontWeight.w800 : FontWeight.w700,
      // 머리줄: 오른쪽만 파랑 / 일반 줄: 같으면 파랑
      color: header
          ? (isRight ? AppColors.blue : AppColors.text)
          : (same ? AppColors.blue : AppColors.text),
    );

    // 값 칸 (값 + 작은 글씨)
    Widget value(String text, String? sub, bool isRight) => Column(
      // 내용
      children: [
        // 값 글자 (가운데 정렬)
        Text(text, textAlign: TextAlign.center, style: valueStyle(isRight)),
        // 작은 글씨가 있으면
        if (sub != null)
          // 작은 글씨
          Text(
            // 글자
            sub,
            // 가운데 정렬
            textAlign: TextAlign.center,
            // 크기 11, 회색
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
      ],
    );

    // 한 줄 상자
    return Container(
      // 위아래 여백 (머리줄은 좁게)
      padding: EdgeInsets.symmetric(vertical: header ? 2 : 8),
      // 머리줄은 꾸밈 없음, 일반 줄은 아래 선
      decoration: header
          ? null
          : const BoxDecoration(
              // 아래쪽 연한 선
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
      // 가로 배치
      child: Row(
        // 위쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 칸들
        children: [
          // 항목 칸 (비율 4)
          Expanded(
            // 비율
            flex: 4,
            // 항목 글자
            child: Text(
              // 글자
              label,
              // 글자 모양
              style: TextStyle(
                // 머리줄 16, 일반 13
                fontSize: header ? 16 : 13,
                // 머리줄 아주 굵게, 일반 보통
                fontWeight: header ? FontWeight.w800 : FontWeight.w500,
                // 머리줄 기본색, 일반 회색
                color: header ? AppColors.text : AppColors.muted,
              ),
            ),
          ),
          // 왼쪽 값 칸 (비율 5)
          Expanded(flex: 5, child: value(left, leftSub, false)),
          // 오른쪽 값 칸 (비율 5)
          Expanded(flex: 5, child: value(right, rightSub, true)),
        ],
      ),
    );
  }
}
