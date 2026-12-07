// max 함수를 위해 수학 도구를 math라는 이름으로 가져온다
import 'dart:math' as math;

// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// Roommate 모델을 가져온다 (profileSummary용)
import 'package:dorm_mate/models/roommate.dart';


// 앱 전체에서 쓰는 색 이름 모음
class AppColors {
  // 객체를 만들 수 없게 막는다
  AppColors._();

  // 기본 파랑
  static const blue = Color(0xFF2563EB);
  // 연한 파랑 (배경)
  static const lightBlue = Color(0xFFEFF6FF);
  // 연한 회색 (화면 배경)
  static const background = Color(0xFFF7F8FA);
  // 기본 글자색 (진한 남색)
  static const text = Color(0xFF172033);
  // 흐린 글자색 (회색)
  static const muted = Color(0xFF667085);
  // 테두리·구분선
  static const border = Color(0xFFE4E7EC);
  // 노란 주의 배경
  static const warning = Color(0xFFFFF4E5); // 주의 박스 배경

  // 빨강
  static const danger = Color(0xFFE53935); // 오류·거절·하트 (빨강)
  // 연한 빨강
  static const dangerLight = Color(0xFFFFEFEF); // 하트 배경
  // 주황
  static const caution = Color(0xFFF57C00); // 주의 문구·대기 상태 (주황)
  // 연한 노랑
  static const cautionLight = Color(0xFFFFF8E1); // 대기 상태 배지 배경
  // 알림 주황
  static const notice = Color(0xFFFF8F00); // 알림 아이콘
}

/// 모든 화면 위쪽 바(AppBar)의 제목: 앱 아이콘 + 'Dorm Mate'
class AppBrandTitle extends StatelessWidget {
  // 생성자
  const AppBrandTitle({super.key});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가로 배치
    return const Row(
      // 내용만큼만
      mainAxisSize: MainAxisSize.min,
      // 내용
      children: [
        // 방문 아이콘
        Icon(Icons.meeting_room_outlined, color: AppColors.blue),
        // 간격
        SizedBox(width: 8),
        // 오른쪽 버튼이 많은 화면(쪽지)에서도 넘치지 않게 줄임표로 줄인다
        Flexible(
          // 앱 이름
          child: Text(
            // 글자
            'Dorm Mate',
            // 한 줄
            maxLines: 1,
            // 넘치면 ...
            overflow: TextOverflow.ellipsis,
            // 글자 모양
            style: TextStyle(
              // 크기 19
              fontSize: 19,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
            ),
          ),
        ),
      ],
    );
  }
}

/// 화면을 세로로 꽉 채우는 Column (Spacer로 위아래를 벌릴 수 있다).
/// 작은 화면이나 큰 글씨 설정에서 내용이 화면보다 길어지면 넘치지 않고 스크롤된다
class ScrollFillColumn extends StatelessWidget {
  // 바깥 여백
  final EdgeInsetsGeometry padding;
  // 가로 정렬
  final CrossAxisAlignment crossAxisAlignment;
  // 내용
  final List<Widget> children;

  // 생성자
  const ScrollFillColumn({
    // 위젯 키
    super.key,
    // 여백 (기본 없음)
    this.padding = EdgeInsets.zero,
    // 정렬 (기본 가운데)
    this.crossAxisAlignment = CrossAxisAlignment.center,
    // 내용
    required this.children,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 위아래 여백 합
    final vertical = padding.resolve(Directionality.of(context)).vertical;
    // 화면 크기를 알아낸다
    return LayoutBuilder(
      // 스크롤 가능하게
      builder: (context, constraints) => SingleChildScrollView(
        // 여백
        padding: padding,
        // 최소 높이 지정
        child: ConstrainedBox(
          // 화면 높이만큼은 차지
          constraints: BoxConstraints(
            // 화면 높이 - 여백
            minHeight: math.max(0, constraints.maxHeight - vertical),
          ),
          // Spacer가 동작하도록 높이를 정해 준다
          child: IntrinsicHeight(
            // 세로 배치
            child: Column(
              // 가로 정렬
              crossAxisAlignment: crossAxisAlignment,
              // 내용
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

// 흰 바탕, 둥근 모서리, 연한 테두리 카드
class WhitePanel extends StatelessWidget {
  // 내용
  final Widget child;
  // 안쪽 여백
  final EdgeInsetsGeometry padding;

  // 생성자
  const WhitePanel({
    // 위젯 키
    super.key,
    // 내용
    required this.child,
    // 여백 (기본 20)
    this.padding = const EdgeInsets.all(20),
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 눌림 효과가 잘리도록 Material로 그린다
    return Material(
      // 흰색
      color: Colors.white,
      // 모양
      shape: RoundedRectangleBorder(
        // 둥근 모서리 20
        borderRadius: BorderRadius.circular(20),
        // 연한 테두리
        side: const BorderSide(color: AppColors.border),
      ),
      // 모서리 밖은 자른다
      clipBehavior: Clip.antiAlias,
      // 안쪽 여백
      child: Padding(
        // 여백
        padding: padding,
        // 내용
        child: child,
      ),
    );
  }
}

// 여러 선택지 중 하나를 고르는 타일들
class ChoiceTiles<T> extends StatelessWidget {
  // 지금 값
  final T value;
  // 값 → 표시 글자
  final Map<T, String> options;
  // 고르면 호출
  final ValueChanged<T> onChanged;

  /// true면 선택지를 한 줄에 하나씩, 모두 같은 크기로 보여 준다 (선택 전후로 크기가 변하지 않음)
  final bool fullWidth;

  // 생성자
  const ChoiceTiles({
    // 위젯 키
    super.key,
    // 지금 값
    required this.value,
    // 선택지
    required this.options,
    // 고름 처리
    required this.onChanged,
    // 기본은 칩 모양
    this.fullWidth = false,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로로 꽉 찬 모양이면
    if (fullWidth) {
      // 세로 배치
      return Column(
        // 내용
        children: [
          // 선택지마다
          for (final entry in options.entries) ...[
            // 첫 번째가 아니면 간격
            if (entry.key != options.keys.first) const SizedBox(height: 8),
            // 꽉 찬 선택지
            _FullWidthChoice(
              // 글자
              label: entry.value,
              // 선택됐는지
              selected: value == entry.key,
              // 누르면 그 값
              onTap: () => onChanged(entry.key),
            ),
          ],
        ],
      );
    }
    // 칩 모양: 넘치면 다음 줄로
    return Wrap(
      // 가로 간격
      spacing: 8,
      // 줄 간격
      runSpacing: 8,
      // 선택지마다 칩
      children: options.entries.map((entry) {
        // 선택됐는지
        final selected = value == entry.key;

        // 선택 칩
        return ChoiceChip(
          // 글자
          label: Text(entry.value),
          // 선택 여부
          selected: selected,
          // 체크 표시
          showCheckmark: true,
          // 체크 색
          checkmarkColor: AppColors.blue,
          // 선택 배경
          selectedColor: AppColors.lightBlue,
          // 기본 배경
          backgroundColor: Colors.white,
          // 글자 모양
          labelStyle: TextStyle(
            // 선택이면 파랑
            color: selected ? AppColors.blue : AppColors.text,
            // 선택이면 굵게
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          // 테두리
          side: BorderSide(color: selected ? AppColors.blue : AppColors.border),
          // 모양
          shape: RoundedRectangleBorder(
            // 둥근 모서리 12
            borderRadius: BorderRadius.circular(12),
          ),
          // 안쪽 여백
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          // 누르면 그 값
          onSelected: (_) => onChanged(entry.key),
        );
      }).toList(),
    );
  }
}

// 가로로 꽉 찬 선택지 한 줄 (동그라미 + 글자)
class _FullWidthChoice extends StatelessWidget {
  // 글자
  final String label;
  // 선택 여부
  final bool selected;
  // 누름 처리
  final VoidCallback onTap;

  // 생성자
  const _FullWidthChoice({
    // 글자
    required this.label,
    // 선택 여부
    required this.selected,
    // 누름
    required this.onTap,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 눌림 효과용 Material
    return Material(
      // 선택이면 연한 파랑
      color: selected ? AppColors.lightBlue : Colors.white,
      // 모양
      shape: RoundedRectangleBorder(
        // 둥근 모서리 12
        borderRadius: BorderRadius.circular(12),
        // 테두리 두께를 선택 전후 같게 두어 크기가 변하지 않게 한다
        side: BorderSide(
          // 선택이면 파랑
          color: selected ? AppColors.blue : AppColors.border,
          // 두께 1.5
          width: 1.5,
        ),
      ),
      // 누를 수 있는 영역
      child: InkWell(
        // 눌림 효과 모서리
        borderRadius: BorderRadius.circular(12),
        // 누르면
        onTap: onTap,
        // 최소 높이
        child: ConstrainedBox(
          // 50 이상
          constraints: const BoxConstraints(minHeight: 50),
          // 안쪽 여백
          child: Padding(
            // 여백
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            // 가로 배치
            child: Row(
              // 내용
              children: [
                // 동그라미 아이콘
                Icon(
                  // 선택이면 체크 원, 아니면 빈 원
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  // 크기
                  size: 20,
                  // 선택이면 파랑
                  color: selected ? AppColors.blue : AppColors.border,
                ),
                // 간격
                const SizedBox(width: 10),
                // 남는 너비
                Expanded(
                  // 글자
                  child: Text(
                    // 선택지 글자
                    label,
                    // 글자 모양
                    style: TextStyle(
                      // 크기 15
                      fontSize: 15,
                      // 조금 굵게
                      fontWeight: FontWeight.w600,
                      // 선택이면 파랑
                      color: selected ? AppColors.blue : AppColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 작은 회색 알약 모양 글자
class InfoPill extends StatelessWidget {
  // 글자
  final String text;

  // 생성자
  const InfoPill({
    // 위젯 키
    super.key,
    // 글자
    required this.text,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 알약 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      // 꾸미기
      decoration: BoxDecoration(
        // 회색 바탕
        color: AppColors.background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(8),
      ),
      // 글자
      child: Text(
        // 내용
        text,
        // 글자 모양
        style: const TextStyle(
          // 회색
          color: AppColors.muted,
          // 크기 12
          fontSize: 12,
          // 조금 굵게
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 화면 아래 짧은 알림. 떠 있던 알림은 바로 닫고 새 알림을 띄운다
void showAppSnack(BuildContext context, String text) {
  // 화면의 알림 관리자
  ScaffoldMessenger.of(context)
    // 떠 있던 알림 닫기
    ..hideCurrentSnackBar()
    // 새 알림 띄우기
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// 불러오기 실패 화면: (아이콘) · 제목 · 한 줄 안내 · '다시 시도' 버튼.
/// 큰 글씨 설정에서 넘치지 않도록 화면 가운데에서 스크롤된다
class ErrorStateView extends StatelessWidget {
  // 아이콘 (선택)
  final IconData? icon;
  // 제목
  final String title;
  // 설명
  final String message;
  // 다시 시도 처리
  final VoidCallback onRetry;

  // 생성자
  const ErrorStateView({
    // 위젯 키
    super.key,
    // 아이콘
    this.icon,
    // 제목
    required this.title,
    // 설명
    required this.message,
    // 다시 시도
    required this.onRetry,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가운데
    return Center(
      // 넘치면 스크롤
      child: SingleChildScrollView(
        // 여백
        padding: const EdgeInsets.all(28),
        // 세로 배치
        child: Column(
          // 내용만큼만
          mainAxisSize: MainAxisSize.min,
          // 내용
          children: [
            // 아이콘이 있으면
            if (icon != null) ...[
              // 빨간 아이콘
              Icon(icon, size: 48, color: AppColors.danger),
              // 간격
              const SizedBox(height: 16),
            ],
            // 제목
            Text(
              // 글자
              title,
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
            // 간격
            const SizedBox(height: 8),
            // 설명
            Text(
              // 글자
              message,
              // 가운데 정렬
              textAlign: TextAlign.center,
              // 크기 14, 회색
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
            // 간격
            const SizedBox(height: 18),
            // 다시 시도 버튼
            FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}

/// 노란 주의 박스 (마감 안내, 오류 안내 등). 글자 크기·여백만 화면에 맞게 바꿔 쓴다
class WarningBanner extends StatelessWidget {
  // 글자
  final String text;
  // 글자 크기
  final double fontSize;
  // 안쪽 여백
  final double padding;
  // 모서리 둥글기
  final double radius;
  // 줄 간격 (선택)
  final double? lineHeight;

  // 생성자
  const WarningBanner(
    // 글자
    this.text, {
    // 위젯 키
    super.key,
    // 기본 크기
    this.fontSize = 13.5,
    // 기본 여백
    this.padding = 14,
    // 기본 모서리
    this.radius = 14,
    // 줄 간격
    this.lineHeight,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 노란 상자
    return Container(
      // 가로 꽉
      width: double.infinity,
      // 안쪽 여백
      padding: EdgeInsets.all(padding),
      // 꾸미기
      decoration: BoxDecoration(
        // 노란 바탕
        color: AppColors.warning,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(radius),
      ),
      // 글자
      child: Text(
        // 내용
        text,
        // 글자 모양
        style: TextStyle(
          // 크기
          fontSize: fontSize,
          // 조금 굵게
          fontWeight: FontWeight.w600,
          // 기본 글자색
          color: AppColors.text,
          // 줄 간격
          height: lineHeight,
        ),
      ),
    );
  }
}

/// 접었다 펼 수 있는 카드. 접혀 있을 때는 제목과 한 줄 요약만 보여서 화면을 짧게 유지한다.
/// [inline]이 true면 다른 카드 안에 넣는 작은 상자 모양, false면 독립된 흰 카드 모양.
class FoldableCard extends StatefulWidget {
  // 제목
  final String title;

  /// 제목·요약 글자 대신 머리에 보여줄 위젯 (예: 프로필 머리). 있으면 [title]·[summary]·[icon]은 쓰지 않는다
  final Widget? header;
  // 요약
  final String? summary; // 접혀 있을 때만 보이는 한 줄 요약
  // 제목 앞 아이콘
  final IconData? icon;
  // 오른쪽 위젯
  final Widget? trailing; // 제목 오른쪽 (예: 수정 버튼)
  // 펼쳤을 때 내용
  final Widget child;
  // 처음에 펼쳐 둘지
  final bool initiallyExpanded;
  // 작은 상자 모양인지
  final bool inline;

  // 생성자
  const FoldableCard({
    // 위젯 키
    super.key,
    // 제목 (기본 빈 글자)
    this.title = '',
    // 머리 위젯
    this.header,
    // 내용
    required this.child,
    // 요약
    this.summary,
    // 아이콘
    this.icon,
    // 오른쪽 위젯
    this.trailing,
    // 기본 접힘
    this.initiallyExpanded = false,
    // 기본 독립 카드
    this.inline = false,
  });

  // 상태 객체를 만든다
  @override
  State<FoldableCard> createState() => _FoldableCardState();
}

// 펼침 상태를 가진 카드 상태
class _FoldableCardState extends State<FoldableCard> {
  // 펼쳐져 있는지 (처음 값은 initiallyExpanded)
  late bool _open = widget.initiallyExpanded;

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 작은 상자 모양인지
    final inline = widget.inline;
    // 머리 (누르면 펼침/접힘)
    final header = InkWell(
      // 눌림 효과 모서리
      borderRadius: BorderRadius.circular(inline ? 12 : 20),
      // 누르면 뒤집기
      onTap: () => setState(() => _open = !_open),
      // 안쪽 여백
      child: Padding(
        // 모양에 따라 여백
        padding: inline
            ? const EdgeInsets.fromLTRB(12, 10, 8, 10)
            : const EdgeInsets.fromLTRB(18, 14, 10, 14),
        // 가로 배치
        child: Row(
          // 내용
          children: [
            // 아이콘이 있고 머리 위젯이 없으면
            if (widget.icon != null && widget.header == null) ...[
              // 아이콘
              Icon(widget.icon, size: inline ? 17 : 20, color: AppColors.blue),
              // 간격
              const SizedBox(width: 8),
            ],
            // 남는 너비
            Expanded(
              // 머리 위젯이 있으면 그것, 없으면 제목 + 요약
              child: widget.header ?? Column(
                // 왼쪽 정렬
                crossAxisAlignment: CrossAxisAlignment.start,
                // 내용
                children: [
                  // 제목
                  Text(
                    // 글자
                    widget.title,
                    // 글자 모양
                    style: TextStyle(
                      // 작은 상자는 13, 카드는 17
                      fontSize: inline ? 13 : 17,
                      // 굵기
                      fontWeight: inline ? FontWeight.w700 : FontWeight.w800,
                      // 색
                      color: inline ? AppColors.muted : AppColors.text,
                    ),
                  ),
                  // 접혀 있고 요약이 있으면
                  if (!_open && widget.summary != null) ...[
                    // 간격
                    const SizedBox(height: 3),
                    // 요약
                    Text(
                      // 글자
                      widget.summary!,
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 글자 모양
                      style: TextStyle(
                        // 크기
                        fontSize: inline ? 12.5 : 13,
                        // 색
                        color: inline ? AppColors.text : AppColors.muted,
                        // 보통 굵기
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // 오른쪽 위젯 (있을 때만)
            ?widget.trailing,
            // 펼치면 뒤집히는 화살표
            AnimatedRotation(
              // 펼치면 반 바퀴
              turns: _open ? 0.5 : 0,
              // 0.2초
              duration: const Duration(milliseconds: 200),
              // 아래 화살표
              child: const Icon(
                // 아이콘
                Icons.expand_more_rounded,
                // 회색
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
    // 본문 (높이가 부드럽게 바뀐다)
    final body = AnimatedSize(
      // 0.2초
      duration: const Duration(milliseconds: 200),
      // 끝에서 느려지게
      curve: Curves.easeOut,
      // 위쪽 기준
      alignment: Alignment.topCenter,
      // 펼치면 내용, 접으면 빈 상자
      child: _open
          ? Padding(
              // 모양에 따라 여백
              padding: inline
                  ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
                  : const EdgeInsets.fromLTRB(18, 0, 18, 18),
              // 내용
              child: widget.child,
            )
          // 높이 0
          : const SizedBox(width: double.infinity),
    );
    // 머리 + 본문
    final content = Column(
      // 가로 꽉
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // 내용
      children: [header, body],
    );
    // 독립 카드면 흰 카드에 담는다
    if (!inline) return WhitePanel(padding: EdgeInsets.zero, child: content);
    // 작은 상자
    return Container(
      // 위 바깥 여백
      margin: const EdgeInsets.only(top: 10),
      // 꾸미기
      decoration: BoxDecoration(
        // 흰 바탕
        color: Colors.white,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(12),
        // 테두리
        border: Border.all(color: AppColors.border),
      ),
      // 눌림 효과가 보이도록 투명 Material
      child: Material(type: MaterialType.transparency, child: content),
    );
  }
}

/// 학생 생활 정보 한 줄 요약 (접힌 카드에 쓰는 문구)
String profileSummary(Roommate r) =>
    // '취침 · 기상 · 체류'
    '취침 ${r.sleep} · 기상 ${r.wake} · 체류 ${r.stayLabel}';

/// 궁합 점수 원형 게이지 (0~100점). 가운데에 점수를 보여준다
class ScoreRing extends StatelessWidget {
  // 점수
  final double score;
  // 크기
  final double size;

  // 생성자 (기본 크기 52)
  const ScoreRing({super.key, required this.score, this.size = 52});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 정사각형
    return SizedBox.square(
      // 한 변
      dimension: size,
      // 겹쳐 쌓기
      child: Stack(
        // 가운데 정렬
        alignment: Alignment.center,
        // 내용
        children: [
          // 꽉 채우기
          SizedBox.expand(
            // 원형 진행 표시
            child: CircularProgressIndicator(
              // 0~1 비율
              value: (score / 100).clamp(0.0, 1.0),
              // 선 두께 (크기의 1/10)
              strokeWidth: size / 10,
              // 빈 부분 색
              backgroundColor: AppColors.lightBlue,
              // 채운 부분 색
              color: AppColors.blue,
              // 선 끝 둥글게
              strokeCap: StrokeCap.round,
            ),
          ),
          // 가운데 점수
          Text(
            // 정수로
            score.toStringAsFixed(0),
            // 글자 모양
            style: TextStyle(
              // 크기의 30%
              fontSize: size * 0.3,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 파랑
              color: AppColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}

/// 한국어 문장이 단어 중간에서 줄바꿈되지 않게 한다 (단어 안 글자 사이에 '줄바꿈 금지' 문자를 넣음).
/// Flutter는 한글을 글자 단위로 줄바꿈해서 모든 줄이 오른쪽 끝까지 차 양쪽 정렬처럼 보이는데,
/// 이렇게 하면 띄어쓰기에서만 줄이 바뀌어 왼쪽 정렬로 자연스럽게 읽힌다.
String keepWords(String text) => text
    // 띄어쓰기로 단어 나누기
    .split(' ')
    // 단어 안 글자 사이에 U+2060(줄바꿈 금지) 넣기
    .map((word) => word.runes.map(String.fromCharCode).join('\u2060'))
    // 다시 띄어쓰기로 잇기
    .join(' ');
