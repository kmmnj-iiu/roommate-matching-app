// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 쌍 상세 시트를 가져온다
import 'package:dorm_mate/screens/teacher/teacher_pair_detail_sheet.dart';
// 확정 저장 서비스를 가져온다
import 'package:dorm_mate/services/teacher_matching_service.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 순위 배지를 가져온다
import 'package:dorm_mate/ui/detail_widgets.dart';
// 선생님용 모델을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';

/// AI 일괄 매칭 결과 확인 → 확정할 쌍 선택 → 저장
/// 학생 추천 TOP 5처럼 그룹마다 점수 순위 카드로 보여주고, 카드를 누르면
/// AI 코멘트와 두 학생 정보 비교가 아래에서 올라오는 시트로 열린다.
/// 확정에 성공하면 true를 돌려주며 닫힌다 (대시보드가 새로고침)
class TeacherResultPage extends StatefulWidget {
  // 매칭 결과
  final TeacherMatchResult result;

  // 생성자
  const TeacherResultPage({super.key, required this.result});

  // 상태 객체를 만든다
  @override
  State<TeacherResultPage> createState() => _TeacherResultPageState();
}

// 결과 화면 상태
class _TeacherResultPageState extends State<TeacherResultPage> {
  // 저장 중인지
  bool _saving = false;

  // 체크된 쌍들
  List<TeacherPair> get _selected =>
      // 모든 쌍 중 선택된 것
      widget.result.allPairs.where((p) => p.selected).toList();

  // 확정 버튼을 눌렀을 때
  Future<void> _confirm() async {
    // 선택된 쌍
    final selected = _selected;
    // 없으면 아무것도 안 함
    if (selected.isEmpty) return;

    // 확인 창 없이 바로 저장한다 (하단 버튼에 쌍 수가 이미 보인다)
    setState(() => _saving = true);
    // 시도
    try {
      // 저장
      final summary = await TeacherMatchingService.confirmPairs(selected);
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 완료 창
      await showDialog<void>(
        // 화면
        context: context,
        // 창 내용
        builder: (ctx) =>
            // 저장 수 · 건너뛴 수
            _DoneDialog(saved: summary.saved, skipped: summary.skipped.length),
      );
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 성공(true)으로 닫는다 (대시보드가 새로고침)
      Navigator.of(context).pop(true);
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 저장 중 해제
      setState(() => _saving = false);
      // 안내
      showAppSnack(context, '저장하지 못했어요. ${friendlyError(e)}');
    }
  }

  // 체크 바꾸기
  void _toggle(TeacherPair p, bool value) {
    // 저장 중이면 무시
    if (_saving) return;
    // 체크 상태 변경
    setState(() => p.selected = value);
  }

  // 쌍 상세 시트 열기
  void _openDetail(TeacherPair p, int rank) {
    // 시트
    showPairDetail(context, pair: p, rank: rank);
  }

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 결과
    final r = widget.result;
    // 모든 쌍
    final all = r.allPairs;
    // 평균 점수 (쌍이 없으면 0)
    final avg = all.isEmpty
        ? 0.0
        : all.map((p) => p.score).reduce((a, b) => a + b) / all.length;
    // 선택된 쌍 수
    final selectedCount = _selected.length;

    // 저장하는 동안에는 뒤로 가기를 막는다 (진행 표시는 하단 버튼에)
    return PopScope(
      // 저장 중이 아니면 뒤로 가기 허용
      canPop: !_saving,
      // 겹쳐 쌓기
      child: Stack(
        // 내용
        children: [
          // 화면 틀
          Scaffold(
            // 위쪽 바 (Dorm Mate 제목)
            appBar: AppBar(titleSpacing: 8, title: const AppBrandTitle()),
            // 스크롤 목록
            body: ListView(
              // 여백
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              // 내용
              children: [
                // 화면 제목: 쌍 수 · 평균 점수
                Text(
                  // 글자
                  '${all.length}쌍 배정 · 평균 ${avg.toStringAsFixed(1)}점',
                  // 글자 모양
                  style: const TextStyle(
                    // 크기 22
                    fontSize: 22,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 기본 글자색
                    color: AppColors.text,
                  ),
                ),
                // 간격
                const SizedBox(height: 4),
                // 안내
                const Text(
                  // 글자
                  '카드를 누르면 자세히 볼 수 있어요.',
                  // 크기 14, 회색
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                // 간격
                const SizedBox(height: 16),
                // 그룹마다
                for (final g in r.groups)
                  // 쌍이 있으면
                  if (g.pairs.isNotEmpty)
                    // 그룹 섹션
                    _section(title: g.groupKey, pairs: g.pairs),
                // 그룹 간 쌍이 있으면
                if (r.crossGroupPairs.isNotEmpty)
                  // 그 섹션
                  _section(
                    // 제목
                    title: '남은 학생끼리 (같은 동)',
                    // 설명
                    note: '흡연 여부가 달라도 같은 동끼리 맞췄어요.',
                    // 쌍들
                    pairs: r.crossGroupPairs,
                  ),
                // 짝 없는 학생이 있으면 안내 상자
                if (r.leftovers.isNotEmpty) _leftoverPanel(r.leftovers),
              ],
            ),
            // 아래 고정 버튼 영역
            bottomNavigationBar: Container(
              // 여백
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              // 꾸미기
              decoration: const BoxDecoration(
                // 흰 바탕
                color: Colors.white,
                // 위쪽 선
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              // 기기 아래 영역 피하기
              child: SafeArea(
                // 위쪽은 신경 안 씀
                top: false,
                // 확정 버튼
                child: FilledButton.icon(
                  // 버튼 모양
                  style: FilledButton.styleFrom(
                    // 높이 54
                    minimumSize: const Size.fromHeight(54),
                    // 둥근 모서리
                    shape: RoundedRectangleBorder(
                      // 14
                      borderRadius: BorderRadius.circular(14),
                    ),
                    // 글자 모양
                    textStyle: const TextStyle(
                      // 크기 16
                      fontSize: 16,
                      // 굵게
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  // 저장 중이거나 선택이 없으면 비활성
                  onPressed: (_saving || selectedCount == 0) ? null : _confirm,
                  // 저장 중이면 빙글이, 아니면 체크 아이콘
                  icon: _saving
                      ? const SizedBox(
                          // 너비
                          width: 18,
                          // 높이
                          height: 18,
                          // 빙글이
                          child: CircularProgressIndicator(
                            // 선 두께
                            strokeWidth: 2.2,
                            // 흰색
                            color: Colors.white,
                          ),
                        )
                      // 체크 아이콘
                      : const Icon(Icons.check_circle_rounded),
                  // 버튼 글자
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
    // 제목
    required String title,
    // 쌍들
    required List<TeacherPair> pairs,
    // 설명 (선택)
    String? note,
  }) {
    // 점수 높은 순으로 정렬한 복사본
    final ranked = [...pairs]..sort((x, y) => y.score.compareTo(x.score));
    // 아래 여백
    return Padding(
      // 아래 18
      padding: const EdgeInsets.only(bottom: 18),
      // 세로 배치
      child: Column(
        // 가로 꽉
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // 내용
        children: [
          // 제목 줄
          Row(
            // 내용
            children: [
              // 줄어들 수 있게
              Flexible(
                // 제목
                child: Text(
                  // 글자
                  title,
                  // 한 줄
                  maxLines: 1,
                  // 넘치면 ...
                  overflow: TextOverflow.ellipsis,
                  // 글자 모양
                  style: const TextStyle(
                    // 크기 17
                    fontSize: 17,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 기본 글자색
                    color: AppColors.text,
                  ),
                ),
              ),
              // 간격
              const SizedBox(width: 8),
              // 쌍 수
              Text(
                // 'n쌍'
                '${ranked.length}쌍',
                // 크기 13, 회색
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
          // 설명이 있으면
          if (note != null) ...[
            // 간격
            const SizedBox(height: 2),
            // 설명
            Text(
              // 글자
              note,
              // 크기 12, 회색
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
          // 간격
          const SizedBox(height: 10),
          // (순번, 쌍)마다
          for (final (i, p) in ranked.indexed) ...[
            // 순위 카드
            _PairRankCard(
              // 순위
              rank: i + 1,
              // 쌍
              pair: p,
              // 저장 중이 아니면 체크 가능
              enabled: !_saving,
              // 누르면 상세
              onTap: () => _openDetail(p, i + 1),
              // 체크 바꿈
              onSelected: (v) => _toggle(p, v),
            ),
            // 간격
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  // 짝을 찾지 못한 학생 안내 상자
  Widget _leftoverPanel(List<TeacherStudent> leftovers) {
    // 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.all(16),
      // 꾸미기
      decoration: BoxDecoration(
        // 노란 바탕
        color: AppColors.warning,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(16),
      ),
      // 세로 배치
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 제목
          Text(
            // 'n명'
            '짝을 찾지 못한 학생 ${leftovers.length}명',
            // 크기 17, 아주 굵게
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          // 간격
          const SizedBox(height: 6),
          // 안내
          const Text(
            // 글자
            '직접 배정해 주세요.',
            // 크기 13, 줄 간격
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
          // 간격
          const SizedBox(height: 10),
          // 알약들
          Wrap(
            // 가로 간격
            spacing: 6,
            // 줄 간격
            runSpacing: 6,
            // 내용
            children: [
              // 학생마다
              for (final s in leftovers)
                // '이름 · 그룹'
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
  // 순위
  final int rank;
  // 쌍
  final TeacherPair pair;
  // 체크 가능한지
  final bool enabled;
  // 카드 누름
  final VoidCallback onTap;
  // 체크 바꿈
  final ValueChanged<bool> onSelected;

  // 생성자
  const _PairRankCard({
    // 순위
    required this.rank,
    // 쌍
    required this.pair,
    // 체크 가능
    required this.enabled,
    // 누름
    required this.onTap,
    // 체크
    required this.onSelected,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final p = pair;
    // 1위인지
    final top = rank == 1;
    // 경고가 있는지
    final hasWarning = p.warning != null;

    // 눌림 효과를 위한 Material
    return Material(
      // 선택되면 흰색, 아니면 회색
      color: p.selected ? Colors.white : AppColors.background,
      // 모양
      shape: RoundedRectangleBorder(
        // 둥근 모서리
        borderRadius: BorderRadius.circular(18),
        // 테두리
        side: BorderSide(
          // 선택된 1위는 파랑, 아니면 연한 선
          color: top && p.selected ? AppColors.blue : AppColors.border,
          // 선택된 1위는 조금 두껍게
          width: top && p.selected ? 1.5 : 1,
        ),
      ),
      // 모서리 밖은 자른다
      clipBehavior: Clip.antiAlias,
      // 누를 수 있는 영역
      child: InkWell(
        // 누르면 상세
        onTap: onTap,
        // 안쪽 여백
        child: Padding(
          // 여백
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          // 가로 배치
          child: Row(
            // 내용
            children: [
              // 선택 안 되면 흐리게
              Opacity(
                // 투명도
                opacity: p.selected ? 1 : 0.45,
                // 점수 게이지
                child: ScoreRing(score: p.score),
              ),
              // 간격
              const SizedBox(width: 12),
              // 남는 너비
              Expanded(
                // 세로 배치
                child: Column(
                  // 왼쪽 정렬
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 내용
                  children: [
                    // 순위 + 이름 줄
                    Row(
                      // 내용
                      children: [
                        // 순위 배지
                        RankBadge(rank: rank),
                        // 간격
                        const SizedBox(width: 6),
                        // 줄어들 수 있게
                        Flexible(
                          // 두 학생 이름
                          child: Text(
                            // '이름 · 이름'
                            '${p.a.name} · ${p.b.name}',
                            // 한 줄
                            maxLines: 1,
                            // 넘치면 ...
                            overflow: TextOverflow.ellipsis,
                            // 글자 모양
                            style: const TextStyle(
                              // 크기 16
                              fontSize: 16,
                              // 아주 굵게
                              fontWeight: FontWeight.w800,
                              // 기본 글자색
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    // 간격
                    const SizedBox(height: 4),
                    // 한 줄 요약
                    Text(
                      // 경고가 있으면 경고, 없으면 두 점수 (두 글자를 이어 붙임)
                      hasWarning
                          ? '⚠ ${p.warning}'
                          : '생활패턴 ${p.patternScore.toStringAsFixed(0)} · '
                                '생활습관 ${p.habitScore.toStringAsFixed(0)}',
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 글자 모양
                      style: TextStyle(
                        // 크기 13
                        fontSize: 13,
                        // 경고면 조금 더 굵게
                        fontWeight: hasWarning
                            ? FontWeight.w600
                            : FontWeight.w500,
                        // 경고면 주황, 아니면 회색
                        color: hasWarning ? AppColors.caution : AppColors.muted,
                      ),
                    ),
                    // 간격
                    const SizedBox(height: 2),
                    // 안내 글자
                    const Text(
                      // 글자
                      '눌러서 자세히 보기',
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 크기 12, 파랑
                      style: TextStyle(fontSize: 12, color: AppColors.blue),
                    ),
                  ],
                ),
              ),
              // 확정 체크
              Checkbox(
                // 선택 여부
                value: p.selected,
                // 체크 색
                activeColor: AppColors.blue,
                // 가능하면 값 전달, 아니면 비활성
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
  // 저장한 쌍 수
  final int saved;
  // 건너뛴 쌍 수
  final int skipped;

  // 생성자
  const _DoneDialog({required this.saved, required this.skipped});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 대화 상자
    return Dialog(
      // 흰 바탕
      backgroundColor: Colors.white,
      // 둥근 모서리
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      // 너비 고정
      child: SizedBox(
        // 260
        width: 260,
        // 안쪽 여백
        child: Padding(
          // 여백
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
          // 세로 배치
          child: Column(
            // 내용만큼만
            mainAxisSize: MainAxisSize.min,
            // 내용
            children: [
              // 체크 원
              const CircleAvatar(
                // 반지름
                radius: 20,
                // 연한 파랑
                backgroundColor: AppColors.lightBlue,
                // 체크 아이콘
                child: Icon(
                  // 체크
                  Icons.check_rounded,
                  // 크기
                  size: 24,
                  // 파랑
                  color: AppColors.blue,
                ),
              ),
              // 간격
              const SizedBox(height: 12),
              // 결과 제목
              Text(
                // 'n쌍 확정 완료'
                '$saved쌍 확정 완료',
                // 가운데 정렬
                textAlign: TextAlign.center,
                // 글자 모양
                style: const TextStyle(
                  // 크기 18
                  fontSize: 18,
                  // 아주 굵게
                  fontWeight: FontWeight.w800,
                  // 기본 글자색
                  color: AppColors.text,
                ),
              ),
              // 건너뛴 쌍이 있으면
              if (skipped > 0) ...[
                // 간격
                const SizedBox(height: 4),
                // 건너뛴 안내
                Text(
                  // 글자
                  '이미 확정된 $skipped쌍은 건너뛰었어요',
                  // 가운데 정렬
                  textAlign: TextAlign.center,
                  // 크기 13, 회색
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
              // 간격
              const SizedBox(height: 10),
              // 확인 버튼
              TextButton(
                // 누르면 닫기
                onPressed: () => Navigator.pop(context),
                // 글자
                child: const Text(
                  // '확인'
                  '확인',
                  // 아주 굵게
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
