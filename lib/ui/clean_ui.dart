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
          side: BorderSide(
            color: selected ? AppColors.blue : AppColors.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          onSelected: (_) => onChanged(entry.key),
        );
      }).toList(),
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

/// 학생의 생활 정보(취침·기상·체류·생활습관)를 알약 모양으로 나열한다 (여러 화면 공용).
/// [leading]은 앞에 붙일 항목(학번·동 등), [stayText]는 체류 표시를 바꿀 때 쓴다.
class ProfilePills extends StatelessWidget {
  final Roommate profile;
  final List<String> leading;
  final String? stayText;
  final double spacing;

  const ProfilePills({
    super.key,
    required this.profile,
    this.leading = const [],
    this.stayText,
    this.spacing = 6,
  });

  @override
  Widget build(BuildContext context) {
    final r = profile;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final text in leading) InfoPill(text: text),
        InfoPill(text: '취침 ${r.sleep}'),
        InfoPill(text: '기상 ${r.wake}'),
        InfoPill(text: '체류 ${stayText ?? r.stayLabel}'),
        InfoPill(text: '음주 주 ${r.drinkingPerWeek}회'),
        InfoPill(text: '청소 주 ${r.cleaningPerWeek}회'),
        InfoPill(text: '식사 ${r.eatInRoom}'),
        InfoPill(text: '통화 ${r.callInRoom}'),
        InfoPill(text: '잠귀예민 ${r.lightSleeper}'),
        InfoPill(text: '코골이 ${r.snoring}'),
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
  final String? summary; // 접혀 있을 때만 보이는 한 줄 요약
  final IconData? icon;
  final Widget? trailing; // 제목 오른쪽 (예: 수정 버튼)
  final Widget child;
  final bool initiallyExpanded;
  final bool inline;

  const FoldableCard({
    super.key,
    required this.title,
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
            if (widget.icon != null) ...[
              Icon(widget.icon, size: inline ? 17 : 20, color: AppColors.blue),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: inline ? 13 : 16,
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

/// 아이콘 + 짧은 글자로 된 바로가기 타일 (두세 개를 가로로 나란히 놓는다)
class ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? caption;
  final VoidCallback? onTap;
  final bool highlighted;

  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    this.caption,
    this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: highlighted ? AppColors.lightBlue : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: highlighted ? Colors.transparent : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.blue, size: 24),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
