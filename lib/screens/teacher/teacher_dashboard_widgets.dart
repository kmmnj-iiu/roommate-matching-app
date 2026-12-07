import 'package:flutter/material.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/models/teacher_models.dart';

/// 관리자 대시보드의 작은 위젯들 (진행 상황, 숫자 상자, 신청 기간, 그룹 카드, 학생 줄)

/// 배정 현황: 확정 비율 막대 + 등록·확정·배정 대상 타일
class TeacherProgressPanel extends StatelessWidget {
  final TeacherOverview overview;

  const TeacherProgressPanel({super.key, required this.overview});

  @override
  Widget build(BuildContext context) {
    final o = overview;
    final ratio = o.totalCount == 0 ? 0.0 : o.matchedCount / o.totalCount;
    return WhitePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: AppColors.blue),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '룸메이트 배정 현황',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.lightBlue,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              TeacherStatBox(
                icon: Icons.person_outline_rounded,
                label: '등록 학생',
                value: '${o.totalCount}명',
                color: AppColors.text,
              ),
              const SizedBox(width: 8),
              TeacherStatBox(
                icon: Icons.favorite_border_rounded,
                label: '확정 완료',
                value: '${o.matchedCount}명',
                color: AppColors.blue,
              ),
              const SizedBox(width: 8),
              TeacherStatBox(
                icon: Icons.hourglass_empty_rounded,
                label: '배정 대상',
                value: '${o.unmatched.length}명',
                color: AppColors.caution,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TeacherStatBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const TeacherStatBox({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 신청 기간: 진행 중/마감 배지, 마감 시각, 배정 대상 구성
class TeacherPeriodPanel extends StatelessWidget {
  final TeacherOverview overview;

  const TeacherPeriodPanel({super.key, required this.overview});

  @override
  Widget build(BuildContext context) {
    final o = overview;
    final open = o.period.isOpen;
    return WhitePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note_outlined, color: AppColors.blue),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '신청 기간',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              TeacherChip(
                text: open ? '진행 중' : '마감',
                color: open ? AppColors.blue : AppColors.caution,
                background: open ? AppColors.lightBlue : AppColors.cautionLight,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '마감 ${o.period.deadlineText}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InfoPill(text: '자동 매칭 희망 ${o.autoCount}명'),
              InfoPill(text: '미신청 ${o.notAppliedCount}명'),
            ],
          ),
        ],
      ),
    );
  }
}

/// 작은 색 배지
class TeacherChip extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;

  const TeacherChip({
    super.key,
    required this.text,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// 그룹 하나: 접혀 있을 때는 그룹 이름과 인원, 펼치면 학생 목록
class TeacherGroupCard extends StatelessWidget {
  final String groupKey;
  final List<TeacherStudent> members;
  final bool selected; // AI 매칭에 넣을지
  final ValueChanged<bool>? onSelected;

  const TeacherGroupCard({
    super.key,
    required this.groupKey,
    required this.members,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final auto = members.where((s) => s.wantsAuto).length;
    return FoldableCard(
      icon: Icons.apartment_rounded,
      title: groupKey,
      // 체크한 그룹만 AI 최적 매칭에 넣는다
      trailing: Checkbox(
        value: selected,
        activeColor: AppColors.blue,
        onChanged: onSelected == null ? null : (v) => onSelected!(v ?? false),
      ),
      summary:
          '${members.length}명 · 자동 희망 $auto명'
          '${members.length.isOdd ? ' · 홀수' : ''}',
      child: Column(
        children: [
          for (final (i, s) in members.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            TeacherStudentRow(student: s),
          ],
        ],
      ),
    );
  }
}

/// 학생 한 줄: 이름 첫 글자 · 이름 · 학번 · 생활 요약 · 매칭 방식
class TeacherStudentRow extends StatelessWidget {
  final TeacherStudent student;

  const TeacherStudentRow({super.key, required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.lightBlue,
            child: Text(
              s.name.isNotEmpty ? s.name[0] : '?',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.blue,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: s.name,
                    children: [
                      TextSpan(
                        text: '  ${s.id}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profileSummary(s.profile),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TeacherChip(
            text: s.wantsAuto ? '자동 희망' : '미신청',
            color: s.wantsAuto ? AppColors.blue : AppColors.muted,
            background: s.wantsAuto
                ? AppColors.lightBlue
                : AppColors.background,
          ),
        ],
      ),
    );
  }
}
