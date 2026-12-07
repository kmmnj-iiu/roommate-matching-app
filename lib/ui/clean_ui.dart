import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';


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

/// 모든 화면 위쪽 바(AppBar)의 제목: 앱 아이콘 + 'Dorm Mate'
class AppBrandTitle extends StatelessWidget {
  const AppBrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.meeting_room_outlined, color: AppColors.blue),
        SizedBox(width: 8),
        // 오른쪽 버튼이 많은 화면(쪽지)에서도 넘치지 않게 줄임표로 줄인다
        Flexible(
          child: Text(
            'Dorm Mate',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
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
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;
  final List<Widget> children;

  const ScrollFillColumn({
    super.key,
    this.padding = EdgeInsets.zero,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final vertical = padding.resolve(Directionality.of(context)).vertical;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - vertical),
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
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

class ChoiceTiles<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  /// true면 선택지를 한 줄에 하나씩, 모두 같은 크기로 보여 준다 (선택 전후로 크기가 변하지 않음)
  final bool fullWidth;

  const ChoiceTiles({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    if (fullWidth) {
      return Column(
        children: [
          for (final entry in options.entries) ...[
            if (entry.key != options.keys.first) const SizedBox(height: 8),
            _FullWidthChoice(
              label: entry.value,
              selected: value == entry.key,
              onTap: () => onChanged(entry.key),
            ),
          ],
        ],
      );
    }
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

class _FullWidthChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FullWidthChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.lightBlue : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        // 테두리 두께를 선택 전후 같게 두어 크기가 변하지 않게 한다
        side: BorderSide(
          color: selected ? AppColors.blue : AppColors.border,
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? AppColors.blue : AppColors.border,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

class InfoPill extends StatelessWidget {
  final String text;

  const InfoPill({
    super.key,
    required this.text,
  });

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

/// 화면 아래 짧은 알림. 떠 있던 알림은 바로 닫고 새 알림을 띄운다
void showAppSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// 불러오기 실패 화면: (아이콘) · 제목 · 한 줄 안내 · '다시 시도' 버튼.
/// 큰 글씨 설정에서 넘치지 않도록 화면 가운데에서 스크롤된다
class ErrorStateView extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  const ErrorStateView({
    super.key,
    this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 48, color: AppColors.danger),
              const SizedBox(height: 16),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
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
    final header = InkWell(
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
              child: widget.header ?? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: inline ? 13 : 17,
                      fontWeight: inline ? FontWeight.w700 : FontWeight.w800,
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
      children: [header, body],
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
