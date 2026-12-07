// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 선생님용 모델을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';

/// 관리자 대시보드의 작은 위젯들 (진행 상황, 숫자 상자, 신청 기간, 그룹 카드, 학생 줄)

/// 배정 현황: 확정 비율 막대 + 등록·확정·배정 대상 타일
class TeacherProgressPanel extends StatelessWidget {
  // 현황
  final TeacherOverview overview;

  // 생성자
  const TeacherProgressPanel({super.key, required this.overview});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final o = overview;
    // 확정 비율 (0~1, 학생이 없으면 0)
    final ratio = o.totalCount == 0 ? 0.0 : o.matchedCount / o.totalCount;
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.all(18),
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
              // 사람들 아이콘
              const Icon(Icons.groups_rounded, color: AppColors.blue),
              // 간격
              const SizedBox(width: 8),
              // 남는 너비
              const Expanded(
                // 제목
                child: Text(
                  // 글자
                  '룸메이트 배정 현황',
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
              // 비율 숫자
              Text(
                // '00%'
                '${(ratio * 100).round()}%',
                // 글자 모양
                style: const TextStyle(
                  // 크기 20
                  fontSize: 20,
                  // 아주 굵게
                  fontWeight: FontWeight.w800,
                  // 파랑
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          // 간격
          const SizedBox(height: 10),
          // 둥근 모서리로 자르기
          ClipRRect(
            // 완전히 둥글게
            borderRadius: BorderRadius.circular(99),
            // 진행 막대
            child: LinearProgressIndicator(
              // 채운 비율
              value: ratio,
              // 높이 8
              minHeight: 8,
              // 빈 부분 색
              backgroundColor: AppColors.lightBlue,
              // 채운 부분 색
              color: AppColors.blue,
            ),
          ),
          // 간격
          const SizedBox(height: 14),
          // 숫자 상자 3개
          Row(
            // 내용
            children: [
              // 등록 학생 수
              TeacherStatBox(
                // 사람 아이콘
                icon: Icons.person_outline_rounded,
                // 이름
                label: '등록 학생',
                // 값
                value: '${o.totalCount}명',
                // 기본 글자색
                color: AppColors.text,
              ),
              // 간격
              const SizedBox(width: 8),
              // 확정 완료 수
              TeacherStatBox(
                // 하트 아이콘
                icon: Icons.favorite_border_rounded,
                // 이름
                label: '확정 완료',
                // 값
                value: '${o.matchedCount}명',
                // 파랑
                color: AppColors.blue,
              ),
              // 간격
              const SizedBox(width: 8),
              // 배정 대상 수
              TeacherStatBox(
                // 모래시계 아이콘
                icon: Icons.hourglass_empty_rounded,
                // 이름
                label: '배정 대상',
                // 값
                value: '${o.unmatched.length}명',
                // 주황
                color: AppColors.caution,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// 아이콘 · 큰 숫자 · 이름 상자
class TeacherStatBox extends StatelessWidget {
  // 아이콘
  final IconData icon;
  // 이름
  final String label;
  // 값
  final String value;
  // 아이콘·숫자 색
  final Color color;

  // 생성자
  const TeacherStatBox({
    // 위젯 키
    super.key,
    // 아이콘
    required this.icon,
    // 이름
    required this.label,
    // 값
    required this.value,
    // 색
    required this.color,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 같은 너비로 나눠 가진다
    return Expanded(
      // 상자
      child: Container(
        // 안쪽 여백
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        // 꾸미기
        decoration: BoxDecoration(
          // 회색 바탕
          color: AppColors.background,
          // 둥근 모서리
          borderRadius: BorderRadius.circular(14),
        ),
        // 세로 배치
        child: Column(
          // 내용
          children: [
            // 아이콘
            Icon(icon, size: 18, color: color),
            // 간격
            const SizedBox(height: 4),
            // 숫자
            Text(
              // 글자
              value,
              // 한 줄
              maxLines: 1,
              // 글자 모양
              style: TextStyle(
                // 크기 20
                fontSize: 20,
                // 아주 굵게
                fontWeight: FontWeight.w800,
                // 지정 색
                color: color,
              ),
            ),
            // 이름
            Text(
              // 글자
              label,
              // 한 줄
              maxLines: 1,
              // 넘치면 ...
              overflow: TextOverflow.ellipsis,
              // 크기 12, 회색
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
  // 현황
  final TeacherOverview overview;

  // 생성자
  const TeacherPeriodPanel({super.key, required this.overview});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final o = overview;
    // 신청 기간 중인지
    final open = o.period.isOpen;
    // 흰 카드
    return WhitePanel(
      // 안쪽 여백
      padding: const EdgeInsets.all(18),
      // 세로 배치
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 제목 줄
          Row(
            // 내용
            children: [
              // 달력 아이콘
              const Icon(Icons.event_note_outlined, color: AppColors.blue),
              // 간격
              const SizedBox(width: 8),
              // 남는 너비
              const Expanded(
                // 제목
                child: Text(
                  // 글자
                  '신청 기간',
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
              // 진행 중/마감 배지
              TeacherChip(
                // 글자
                text: open ? '진행 중' : '마감',
                // 글자색
                color: open ? AppColors.blue : AppColors.caution,
                // 배경색
                background: open ? AppColors.lightBlue : AppColors.cautionLight,
              ),
            ],
          ),
          // 간격
          const SizedBox(height: 8),
          // 마감 시각
          Text(
            // '마감 12월 15일 (화) 23:59'
            '마감 ${o.period.deadlineText}',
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
          // 간격
          const SizedBox(height: 10),
          // 알약 두 개
          Wrap(
            // 가로 간격
            spacing: 6,
            // 줄 간격
            runSpacing: 6,
            // 내용
            children: [
              // 자동 매칭 희망 수
              InfoPill(text: '자동 매칭 희망 ${o.autoCount}명'),
              // 미신청 수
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
  // 글자
  final String text;
  // 글자색
  final Color color;
  // 배경색
  final Color background;

  // 생성자
  const TeacherChip({
    // 위젯 키
    super.key,
    // 글자
    required this.text,
    // 글자색
    required this.color,
    // 배경색
    required this.background,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 배지 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      // 꾸미기
      decoration: BoxDecoration(
        // 배경색
        color: background,
        // 둥근 모서리
        borderRadius: BorderRadius.circular(8),
      ),
      // 글자
      child: Text(
        // 배지 글자
        text,
        // 글자 모양
        style: TextStyle(
          // 크기 12
          fontSize: 12,
          // 아주 굵게
          fontWeight: FontWeight.w800,
          // 글자색
          color: color,
        ),
      ),
    );
  }
}

/// 그룹 하나: 접혀 있을 때는 그룹 이름과 인원, 펼치면 학생 목록
class TeacherGroupCard extends StatelessWidget {
  // 그룹 이름
  final String groupKey;
  // 그룹 학생들
  final List<TeacherStudent> members;
  // 체크 여부
  final bool selected; // AI 매칭에 넣을지
  // 체크 바꿈 (null이면 비활성)
  final ValueChanged<bool>? onSelected;

  // 생성자
  const TeacherGroupCard({
    // 위젯 키
    super.key,
    // 그룹 이름
    required this.groupKey,
    // 학생들
    required this.members,
    // 체크 여부
    required this.selected,
    // 체크 처리
    required this.onSelected,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 자동 매칭 희망 학생 수
    final auto = members.where((s) => s.wantsAuto).length;
    // 접을 수 있는 카드
    return FoldableCard(
      // 건물 아이콘
      icon: Icons.apartment_rounded,
      // 제목: 그룹 이름
      title: groupKey,
      // 체크한 그룹만 AI 최적 매칭에 넣는다
      trailing: Checkbox(
        // 체크 상태
        value: selected,
        // 체크 색
        activeColor: AppColors.blue,
        // 처리 함수가 없으면 비활성, 있으면 값 전달
        onChanged: onSelected == null ? null : (v) => onSelected!(v ?? false),
      ),
      // 접혔을 때 한 줄 요약: 'n명 · 자동 희망 m명 · 홀수'
      summary:
          '${members.length}명 · 자동 희망 $auto명'
          '${members.length.isOdd ? ' · 홀수' : ''}',
      // 펼쳤을 때 학생 목록
      child: Column(
        // 내용
        children: [
          // (번호, 학생)마다
          for (final (i, s) in members.indexed) ...[
            // 첫 줄이 아니면 구분선
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            // 학생 한 줄
            TeacherStudentRow(student: s),
          ],
        ],
      ),
    );
  }
}

/// 학생 한 줄: 이름 첫 글자 · 이름 · 학번 · 생활 요약 · 매칭 방식
class TeacherStudentRow extends StatelessWidget {
  // 학생
  final TeacherStudent student;

  // 생성자
  const TeacherStudentRow({super.key, required this.student});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 짧은 이름
    final s = student;
    // 위아래 여백
    return Padding(
      // 위아래 10
      padding: const EdgeInsets.symmetric(vertical: 10),
      // 가로 배치
      child: Row(
        // 내용
        children: [
          // 이름 첫 글자 원
          CircleAvatar(
            // 반지름
            radius: 17,
            // 연한 파랑
            backgroundColor: AppColors.lightBlue,
            // 첫 글자
            child: Text(
              // 실명 첫 글자 (없으면 '?')
              s.name.isNotEmpty ? s.name[0] : '?',
              // 글자 모양
              style: const TextStyle(
                // 크기 13
                fontSize: 13,
                // 파랑
                color: AppColors.blue,
                // 아주 굵게
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          // 간격
          const SizedBox(width: 10),
          // 남는 너비
          Expanded(
            // 이름 줄 + 요약 줄
            child: Column(
              // 왼쪽 정렬
              crossAxisAlignment: CrossAxisAlignment.start,
              // 내용
              children: [
                // 이름 + 학번 (글자 모양이 다른 두 조각)
                Text.rich(
                  // 이름 조각
                  TextSpan(
                    // 실명
                    text: s.name,
                    // 뒤에 붙는 조각
                    children: [
                      // 학번 조각
                      TextSpan(
                        // 두 칸 띄우고 학번
                        text: '  ${s.id}',
                        // 작은 회색 글자
                        style: const TextStyle(
                          // 크기 12
                          fontSize: 12,
                          // 보통
                          fontWeight: FontWeight.w500,
                          // 회색
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  // 한 줄
                  maxLines: 1,
                  // 넘치면 ...
                  overflow: TextOverflow.ellipsis,
                  // 이름 글자 모양
                  style: const TextStyle(
                    // 크기 15
                    fontSize: 15,
                    // 아주 굵게
                    fontWeight: FontWeight.w800,
                    // 기본 글자색
                    color: AppColors.text,
                  ),
                ),
                // 간격
                const SizedBox(height: 2),
                // 생활 요약
                Text(
                  // 요약 글자
                  profileSummary(s.profile),
                  // 한 줄
                  maxLines: 1,
                  // 넘치면 ...
                  overflow: TextOverflow.ellipsis,
                  // 크기 12, 회색
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          // 간격
          const SizedBox(width: 6),
          // 매칭 방식 배지
          TeacherChip(
            // 자동 희망 / 미신청
            text: s.wantsAuto ? '자동 희망' : '미신청',
            // 글자색
            color: s.wantsAuto ? AppColors.blue : AppColors.muted,
            // 배경색
            background: s.wantsAuto
                ? AppColors.lightBlue
                : AppColors.background,
          ),
        ],
      ),
    );
  }
}
