import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';

/// 앱 전체에서 쓰는 색 (화면에서 Color(0x…)를 직접 쓰지 않고 이 이름을 쓴다)
class AppColors {
  AppColors._();

  static const blue = Color(0xFF2563EB);
  static const lightBlue = Color(0xFFEFF6FF);
  static const background = Color(0xFFF7F8FA);
  static const text = Color(0xFF172033);
  static const muted = Color(0xFF667085);
  static const border = Color(0xFFE4E7EC);
  static const warning = Color(0xFFFFF4E5); // 주의 박스 배경

  static const danger = Color(0xFFE53935); // 오류·거절·하트 (빨강)
  static const dangerLight = Color(0xFFFFEFEF); // 하트 배경
  static const caution = Color(0xFFF57C00); // 주의 문구·대기 상태 (주황)
  static const cautionLight = Color(0xFFFFF8E1); // 대기 상태 배지 배경
  static const notice = Color(0xFFFF8F00); // 알림 아이콘
}

/// 테두리가 있는 둥근 흰 카드
class WhitePanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const WhitePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// 여러 선택지 중 하나를 고르는 칩 묶음 ([options]: 값 → 보여줄 글자)
class ChoiceTiles<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const ChoiceTiles({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.entries.map((entry) {
        final selected = value == entry.key;

        return ChoiceChip(
          label: Text(entry.value),
          selected: selected,
          showCheckmark: true,
          checkmarkColor: AppColors.blue,
          selectedColor: AppColors.lightBlue,
          backgroundColor: Colors.white,
          labelStyle: TextStyle(
            color: selected ? AppColors.blue : AppColors.text,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          side: BorderSide(color: selected ? AppColors.blue : AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          onSelected: (_) => onChanged(entry.key),
        );
      }).toList(),
    );
  }
}

/// 회색 바탕의 작은 정보 알약 (예: 학번, 동)
class InfoPill extends StatelessWidget {
  final String text;

  const InfoPill({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 앱바 오른쪽의 회색 '로그아웃' 글자 버튼 ([onPressed]가 null이면 비활성)
class SignOutButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const SignOutButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: const Text(
        '로그아웃',
        style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// 첫 화면들의 머리: 방 아이콘 상자, 파란 영문 배지, 가운데 정렬 큰 제목
class AppHero extends StatelessWidget {
  final String badge;
  final String title;
  final double titleSize;

  const AppHero({
    super.key,
    required this.badge,
    required this.title,
    this.titleSize = 25,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.meeting_room_rounded,
              color: AppColors.blue,
              size: 46,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.blue,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: titleSize,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.35,
            letterSpacing: -0.6,
          ),
        ),
      ],
    );
  }
}

/// 화면 맨 아래에 고정되는 흰 막대 (위쪽 테두리, 시스템 내비게이션 영역 피함). 주 버튼이나 입력창을 담는다
class BottomBar extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Widget child;

  const BottomBar({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 20),
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

/// 채워진 버튼 안에 넣는 작은 흰색 로딩 원 (처리 중 표시)
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
    );
  }
}

/// 이름 첫 글자를 넣은 연파랑 원 (이름이 비어 있으면 '?')
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final double fontSize;

  const InitialAvatar({
    super.key,
    required this.name,
    required this.radius,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.lightBlue,
      child: Text(
        name.isNotEmpty ? name[0] : '?',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: AppColors.blue,
        ),
      ),
    );
  }
}

/// 앱 공통 확인 창: 굵은 제목 + 안내 문구 + 버튼들.
/// 작은 화면·큰 글씨에서도 내용이 잘리지 않게 스크롤된다
class AppDialog extends StatelessWidget {
  final String title;
  final String message;
  final List<Widget> actions;

  /// 안내 문구 줄 간격 (null이면 기본값)
  final double? lineHeight;

  const AppDialog({
    super.key,
    required this.title,
    required this.message,
    required this.actions,
    this.lineHeight = 1.45,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message, style: TextStyle(height: lineHeight)),
      actions: actions,
    );
  }
}

/// 아래에서 올라오는 시트 맨 위의 회색 손잡이 막대
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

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

/// 화면을 꽉 채우는 세로 배치 (Spacer로 위아래 여백을 나눌 수 있다).
/// 작은 화면이나 큰 글씨 설정이라 내용이 화면보다 길면 넘치지 않고 스크롤된다
class ScrollFillColumn extends StatelessWidget {
  final EdgeInsets padding;
  final CrossAxisAlignment crossAxisAlignment;
  final List<Widget> children;

  const ScrollFillColumn({
    super.key,
    this.padding = EdgeInsets.zero,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - padding.vertical).clamp(
              0,
              double.infinity,
            ),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: crossAxisAlignment,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// 불러오기 실패 화면: 아이콘, 제목, 원인 안내, '다시 시도' 버튼 (+ 그 아래 추가 버튼).
/// [onRetry]가 없으면 버튼 없이 안내만 보여준다. 작은 화면에서는 스크롤된다
class ErrorRetryView extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;
  final Widget? extra;

  const ErrorRetryView({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return ScrollFillColumn(
      padding: const EdgeInsets.all(24),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Spacer(),
        const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.danger),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 18),
          FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
        ?extra,
        const Spacer(),
      ],
    );
  }
}

/// 노란 주의 박스 (마감 안내, 오류 안내 등). 글자 크기·여백만 화면에 맞게 바꿔 쓴다
class WarningBanner extends StatelessWidget {
  final String text;
  final double fontSize;
  final double padding;
  final double radius;
  final double? lineHeight;

  const WarningBanner(
    this.text, {
    super.key,
    this.fontSize = 13.5,
    this.padding = 14,
    this.radius = 14,
    this.lineHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.warning,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
          height: lineHeight,
        ),
      ),
    );
  }
}

/// 접었다 펼 수 있는 카드. 접혀 있을 때는 제목과 한 줄 요약만 보여서 화면을 짧게 유지한다.
/// [inline]이 true면 다른 카드 안에 넣는 작은 상자 모양, false면 독립된 흰 카드 모양.
class FoldableCard extends StatefulWidget {
  final String title;

  /// 제목·요약 글자 대신 머리에 보여줄 위젯 (예: 프로필 머리). 있으면 [title]·[summary]·[icon]은 쓰지 않는다
  final Widget? header;
  final String? summary; // 접혀 있을 때만 보이는 한 줄 요약
  final IconData? icon;
  final Widget? trailing; // 제목 오른쪽 (예: 수정 버튼)
  final Widget child;
  final bool initiallyExpanded;
  final bool inline;

  const FoldableCard({
    super.key,
    this.title = '',
    this.header,
    required this.child,
    this.summary,
    this.icon,
    this.trailing,
    this.initiallyExpanded = false,
    this.inline = false,
  });

  @override
  State<FoldableCard> createState() => _FoldableCardState();
}

class _FoldableCardState extends State<FoldableCard> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final inline = widget.inline;
    final headerRow = InkWell(
      borderRadius: BorderRadius.circular(inline ? 12 : 20),
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: inline
            ? const EdgeInsets.fromLTRB(12, 10, 8, 10)
            : const EdgeInsets.fromLTRB(18, 14, 10, 14),
        child: Row(
          children: [
            if (widget.icon != null && widget.header == null) ...[
              Icon(widget.icon, size: inline ? 17 : 20, color: AppColors.blue),
              const SizedBox(width: 8),
            ],
            Expanded(
              child:
                  widget.header ??
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: inline ? 13 : 16,
                          fontWeight: inline
                              ? FontWeight.w700
                              : FontWeight.w800,
                          color: inline ? AppColors.muted : AppColors.text,
                        ),
                      ),
                      if (!_open && widget.summary != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          widget.summary!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: inline ? 12.5 : 13,
                            color: inline ? AppColors.text : AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
            ),
            ?widget.trailing,
            AnimatedRotation(
              turns: _open ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: const Icon(
                Icons.expand_more_rounded,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
    final body = AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: _open
          ? Padding(
              padding: inline
                  ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
                  : const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: widget.child,
            )
          : const SizedBox(width: double.infinity),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [headerRow, body],
    );
    if (!inline) return WhitePanel(padding: EdgeInsets.zero, child: content);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(type: MaterialType.transparency, child: content),
    );
  }
}

/// 학생 생활 정보 한 줄 요약 (접힌 카드에 쓰는 문구)
String profileSummary(Roommate r) =>
    '취침 ${r.sleep} · 기상 ${r.wake} · 체류 ${r.stayLabel}';

/// 궁합 점수 원형 게이지 (0~100점). 가운데에 점수를 보여준다
class ScoreRing extends StatelessWidget {
  final double score;
  final double size;

  const ScoreRing({super.key, required this.score, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: (score / 100).clamp(0.0, 1.0),
              strokeWidth: size / 10,
              backgroundColor: AppColors.lightBlue,
              color: AppColors.blue,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            score.toStringAsFixed(0),
            style: TextStyle(
              fontSize: size * 0.3,
              fontWeight: FontWeight.w800,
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
    .split(' ')
    .map((word) => word.runes.map(String.fromCharCode).join('\u2060'))
    .join(' ');
