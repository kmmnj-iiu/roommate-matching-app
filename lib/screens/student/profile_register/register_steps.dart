// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 요일 이름, '수업 없음' 글자를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 동 목록(Roommate.dorms)을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 입력 중인 값 모음(ProfileForm)을 가져온다
import 'package:dorm_mate/screens/student/profile_register/profile_form.dart';
// 입력 조각들을 가져온다
import 'package:dorm_mate/screens/student/profile_register/register_inputs.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 내 정보 등록 네 단계. 각 단계는 [form] 값을 [update] 안에서 바꾼다
/// ([update]는 화면의 setState라서 바꾸면 바로 다시 그려진다).

// 방 안 식사/통화 선택지
const _roomOptions = ['O', 'X', '상관없음'];

/// 1단계: 기숙사 동 · 흡연 여부 (필수 조건: 같은 동, 같은 흡연 여부끼리만 매칭)
class BasicStep extends StatelessWidget {
  // 입력 값
  final ProfileForm form;
  // 값 바꾸기 (화면 setState)
  final void Function(VoidCallback change) update;

  // 생성자
  const BasicStep({super.key, required this.form, required this.update});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 단계 제목
        const StepTitle('기본 정보를 알려주세요', subtitle: '같은 동, 같은 흡연 여부끼리 매칭돼요.'),
        // 흰 카드
        WhitePanel(
          // 세로 배치
          child: Column(
            // 왼쪽 정렬
            crossAxisAlignment: CrossAxisAlignment.start,
            // 내용
            children: [
              // 항목 이름
              const FieldLabel('기숙사 동'),
              // 간격
              const SizedBox(height: 10),
              // 동이 많아서 타일 대신 드롭다운으로 고른다
              RegisterDropdown(
                // 지금 값
                value: form.dorm,
                // 건물 아이콘
                icon: Icons.apartment_rounded,
                // '101동' → '기숙사 101동'
                options: {for (final d in Roommate.dorms) d: '기숙사 $d'},
                // 고르면 저장
                onChanged: (v) => update(() => form.dorm = v),
              ),
              // 간격
              const SizedBox(height: 22),
              // 항목 이름
              const FieldLabel('흡연 여부'),
              // 간격
              const SizedBox(height: 10),
              // 흡연 드롭다운
              RegisterDropdown(
                // 지금 값
                value: form.smoking,
                // 금연 아이콘
                icon: Icons.smoke_free_rounded,
                // 선택지
                options: const {'X': '비흡연', 'O': '흡연'},
                // 고르면 저장
                onChanged: (v) => update(() => form.smoking = v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 2단계: 취침 · 기상 · 요일별 첫 수업 (기숙사 체류는 GPS 기록을 AI가 분석하므로 묻지 않는다)
class PatternStep extends StatelessWidget {
  // 입력 값
  final ProfileForm form;
  // 값 바꾸기
  final void Function(VoidCallback change) update;

  // 생성자
  const PatternStep({super.key, required this.form, required this.update});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 단계 제목
        const StepTitle('생활패턴을 알려주세요'),
        // 흰 카드 (취침·기상)
        WhitePanel(
          // 세로 배치
          child: Column(
            // 왼쪽 정렬
            crossAxisAlignment: CrossAxisAlignment.start,
            // 내용
            children: [
              // 취침 시간 줄
              TimePickerTile(
                // 달 아이콘
                icon: Icons.bedtime_outlined,
                // 이름
                label: '평균 취침 시간',
                // 지금 시각 글자
                timeText: ProfileForm.format(form.sleepTime),
                // 누르면 시각 고르기
                onTap: () => pickTime(
                  // 화면
                  context,
                  // 처음 값
                  initial: form.sleepTime,
                  // 고르면 저장
                  onSelected: (t) => update(() => form.sleepTime = t),
                ),
              ),
              // 구분선
              const Divider(height: 24, color: AppColors.border),
              // 기상 시간 줄
              TimePickerTile(
                // 해 아이콘
                icon: Icons.wb_sunny_outlined,
                // 이름
                label: '평균 기상 시간',
                // 지금 시각 글자
                timeText: ProfileForm.format(form.wakeTime),
                // 누르면 시각 고르기
                onTap: () => pickTime(
                  // 화면
                  context,
                  // 처음 값
                  initial: form.wakeTime,
                  // 고르면 저장
                  onSelected: (t) => update(() => form.wakeTime = t),
                ),
              ),
              // 구분선
              const Divider(height: 24, color: AppColors.border),
              // 기숙사 체류 시간은 입력받지 않는다: 지난 학기 GPS 기록을 AI가 분석한다
              const Row(
                // 내용
                children: [
                  // 위치 아이콘
                  Icon(
                    // 아이콘
                    Icons.location_on_outlined,
                    // 크기
                    size: 20,
                    // 회색
                    color: AppColors.muted,
                  ),
                  // 간격
                  SizedBox(width: 8),
                  // 남는 너비
                  Expanded(
                    // 안내
                    child: Text(
                      // 글자
                      '체류 시간은 GPS 기록으로 AI가 분석해요.',
                      // 크기 13, 회색
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // 간격
        const SizedBox(height: 14),
        // 흰 카드 (요일별 첫 수업)
        WhitePanel(
          // 세로 배치
          child: Column(
            // 왼쪽 정렬
            crossAxisAlignment: CrossAxisAlignment.start,
            // 내용
            children: [
              // 항목 이름
              const FieldLabel('요일별 첫 수업'),
              // 간격
              const SizedBox(height: 4),
              // 안내
              const Text(
                // 글자
                '수업이 없는 요일은 체크해 주세요.',
                // 크기 13, 회색
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              // 간격
              const SizedBox(height: 14),
              // 월~금 다섯 줄
              ...List.generate(5, (i) {
                // 그날 수업 없음인지
                final isNoClass = form.dailyNoClass[i];
                // 요일 한 줄 상자
                return Container(
                  // 마지막 줄 빼고 아래 여백
                  margin: EdgeInsets.only(bottom: i < 4 ? 10 : 0),
                  // 안쪽 여백
                  padding: const EdgeInsets.symmetric(
                    // 좌우 14
                    horizontal: 14,
                    // 위아래 10
                    vertical: 10,
                  ),
                  // 꾸미기
                  decoration: BoxDecoration(
                    // 회색 바탕
                    color: AppColors.background,
                    // 둥근 모서리
                    borderRadius: BorderRadius.circular(14),
                  ),
                  // 가로 배치
                  child: Row(
                    // 내용
                    children: [
                      // 요일 이름 칸
                      SizedBox(
                        // 너비 52
                        width: 52,
                        // 좁으면 글자 줄이기
                        child: FittedBox(
                          // 줄이기만
                          fit: BoxFit.scaleDown,
                          // 왼쪽 정렬
                          alignment: Alignment.centerLeft,
                          // 요일
                          child: Text(
                            // '월요일' 등
                            weekdayLong[i],
                            // 글자 모양
                            style: const TextStyle(
                              // 크기 15
                              fontSize: 15,
                              // 굵게
                              fontWeight: FontWeight.w700,
                              // 기본 글자색
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ),
                      // 남는 너비
                      Expanded(
                        // 누를 수 있는 시각 칸
                        child: InkWell(
                          // 눌림 효과 모서리
                          borderRadius: BorderRadius.circular(10),
                          // 수업 없음이면 비활성, 아니면 시각 고르기
                          onTap: isNoClass
                              ? null
                              : () => pickTime(
                                  // 화면
                                  context,
                                  // 처음 값
                                  initial: form.dailyClassTimes[i],
                                  // 고르면 저장
                                  onSelected: (t) =>
                                      update(() => form.dailyClassTimes[i] = t),
                                ),
                          // 시각 상자
                          child: Container(
                            // 안쪽 여백
                            padding: const EdgeInsets.symmetric(
                              // 좌우 12
                              horizontal: 12,
                              // 위아래 8
                              vertical: 8,
                            ),
                            // 꾸미기
                            decoration: BoxDecoration(
                              // 수업 없음이면 반투명 흰색
                              color: isNoClass
                                  ? Colors.white.withValues(alpha: 0.5)
                                  : Colors.white,
                              // 둥근 모서리
                              borderRadius: BorderRadius.circular(10),
                              // 테두리
                              border: Border.all(color: AppColors.border),
                            ),
                            // 가로 배치
                            child: Row(
                              // 양 끝으로
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              // 내용
                              children: [
                                // 줄어들 수 있게
                                Flexible(
                                  // 좁으면 글자 줄이기
                                  child: FittedBox(
                                    // 줄이기만
                                    fit: BoxFit.scaleDown,
                                    // 왼쪽 정렬
                                    alignment: Alignment.centerLeft,
                                    // 시각 글자
                                    child: Text(
                                      // 수업 없음이면 '수업 없음', 아니면 시각
                                      isNoClass
                                          ? noClassText
                                          : ProfileForm.format(
                                              form.dailyClassTimes[i],
                                            ),
                                      // 글자 모양
                                      style: TextStyle(
                                        // 크기 15
                                        fontSize: 15,
                                        // 굵게
                                        fontWeight: FontWeight.w700,
                                        // 회색 / 파랑
                                        color: isNoClass
                                            ? AppColors.muted
                                            : AppColors.blue,
                                      ),
                                    ),
                                  ),
                                ),
                                // 간격
                                const SizedBox(width: 4),
                                // 시계 아이콘
                                Icon(
                                  // 아이콘
                                  Icons.access_time_rounded,
                                  // 크기
                                  size: 18,
                                  // 회색 / 파랑
                                  color: isNoClass
                                      ? AppColors.muted
                                      : AppColors.blue,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // 간격
                      const SizedBox(width: 8),
                      // '없음' 체크 (글자까지 누를 수 있게)
                      InkWell(
                        // 누르면 수업 없음 뒤집기
                        onTap: () => update(
                          // 반대로
                          () => form.dailyNoClass[i] = !form.dailyNoClass[i],
                        ),
                        // 가로 배치
                        child: Row(
                          // 내용만큼만
                          mainAxisSize: MainAxisSize.min,
                          // 내용
                          children: [
                            // 체크박스
                            Checkbox(
                              // 체크 상태
                              value: isNoClass,
                              // 체크 색
                              activeColor: AppColors.blue,
                              // 누름 영역 줄이기
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              // 촘촘하게
                              visualDensity: VisualDensity.compact,
                              // 바꾸면 저장
                              onChanged: (v) => update(
                                // 새 값
                                () => form.dailyNoClass[i] = v ?? false,
                              ),
                            ),
                            // '없음' 글자
                            const Text(
                              // 글자
                              '없음',
                              // 글자 모양
                              style: TextStyle(
                                // 크기 13
                                fontSize: 13,
                                // 조금 굵게
                                fontWeight: FontWeight.w600,
                                // 회색
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

/// 3단계: 음주 · 청소 · 방 안 식사/통화 · 잠귀 · 코골이
class HabitStep extends StatelessWidget {
  // 입력 값
  final ProfileForm form;
  // 값 바꾸기
  final void Function(VoidCallback change) update;

  // 생성자
  const HabitStep({super.key, required this.form, required this.update});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 단계 제목
        const StepTitle('생활습관을 알려주세요'),
        // 흰 카드
        WhitePanel(
          // 세로 배치
          child: Column(
            // 왼쪽 정렬
            crossAxisAlignment: CrossAxisAlignment.start,
            // 내용
            children: [
              // 음주 횟수 (- / +)
              CounterRow(
                // 이름
                label: '일주일 음주 빈도',
                // 지금 값
                value: form.drink,
                // 바꾸면 저장
                onChanged: (v) => update(() => form.drink = v),
              ),
              // 구분선
              const Divider(height: 24, color: AppColors.border),
              // 청소 횟수 (- / +)
              CounterRow(
                // 이름
                label: '일주일 청소 빈도',
                // 지금 값
                value: form.clean,
                // 바꾸면 저장
                onChanged: (v) => update(() => form.clean = v),
              ),
              // 구분선
              const Divider(height: 24, color: AppColors.border),
              // 항목 이름
              const FieldLabel('방 안 식사 허용'),
              // 간격
              const SizedBox(height: 10),
              // O / X / 상관없음
              ChoiceTiles<String>(
                // 지금 값
                value: form.eat,
                // 선택지 (값 = 글자)
                options: {for (final o in _roomOptions) o: o},
                // 고르면 저장
                onChanged: (v) => update(() => form.eat = v),
              ),
              // 간격
              const SizedBox(height: 20),
              // 항목 이름
              const FieldLabel('방 안 통화 허용'),
              // 간격
              const SizedBox(height: 10),
              // O / X / 상관없음
              ChoiceTiles<String>(
                // 지금 값
                value: form.call,
                // 선택지
                options: {for (final o in _roomOptions) o: o},
                // 고르면 저장
                onChanged: (v) => update(() => form.call = v),
              ),
              // 구분선
              const Divider(height: 24, color: AppColors.border),
              // 잠귀 스위치
              SwitchListTile(
                // 여백 없음
                contentPadding: EdgeInsets.zero,
                // 켜진 색
                activeThumbColor: AppColors.blue,
                // 글자
                title: const Text(
                  // 글자
                  '잠귀가 예민한 편이에요',
                  // 크기 15, 조금 굵게
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                // 지금 값
                value: form.lightSleep,
                // 바꾸면 저장
                onChanged: (v) => update(() => form.lightSleep = v),
              ),
              // 코골이 스위치
              SwitchListTile(
                // 여백 없음
                contentPadding: EdgeInsets.zero,
                // 켜진 색
                activeThumbColor: AppColors.blue,
                // 글자
                title: const Text(
                  // 글자
                  '코골이가 있는 편이에요',
                  // 크기 15, 조금 굵게
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                // 지금 값
                value: form.snore,
                // 바꾸면 저장
                onChanged: (v) => update(() => form.snore = v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 4단계: 생활습관 6가지의 중요도 순위 (AI 점수의 습관 가중치가 된다)
class PriorityStep extends StatelessWidget {
  // 입력 값
  final ProfileForm form;
  // 값 바꾸기
  final void Function(VoidCallback change) update;

  // 생성자
  const PriorityStep({super.key, required this.form, required this.update});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 단계 제목
        const StepTitle('중요한 순서를 정해주세요', subtitle: '이 순위대로 AI 추천 점수가 계산돼요.'),
        // 흰 카드
        WhitePanel(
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
                  // 남는 너비
                  const Expanded(
                    // 제목
                    child: Text(
                      // 글자
                      '생활습관 중요도 순위',
                      // 글자 모양
                      style: TextStyle(
                        // 크기 15
                        fontSize: 15,
                        // 굵게
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  // 간격
                  const SizedBox(width: 6),
                  // 줄어들 수 있게
                  Flexible(
                    // 안내 배지
                    child: Container(
                      // 안쪽 여백
                      padding: const EdgeInsets.symmetric(
                        // 좌우 8
                        horizontal: 8,
                        // 위아래 4
                        vertical: 4,
                      ),
                      // 꾸미기
                      decoration: BoxDecoration(
                        // 연한 파랑
                        color: AppColors.lightBlue,
                        // 둥근 모서리
                        borderRadius: BorderRadius.circular(8),
                      ),
                      // 글자
                      child: const Text(
                        // 글자
                        '드래그로 순서 변경',
                        // 한 줄
                        maxLines: 1,
                        // 넘치면 ...
                        overflow: TextOverflow.ellipsis,
                        // 글자 모양
                        style: TextStyle(
                          // 크기 12
                          fontSize: 12,
                          // 굵게
                          fontWeight: FontWeight.w700,
                          // 파랑
                          color: AppColors.blue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // 간격
              const SizedBox(height: 14),
              // 끌어서 순서를 바꾸는 목록
              ReorderableListView.builder(
                // 내용만큼 높이
                shrinkWrap: true,
                // 자체 스크롤 없음 (바깥 화면이 스크롤)
                physics: const NeverScrollableScrollPhysics(),
                // 기본 손잡이 대신 줄 전체로 끌기
                buildDefaultDragHandles: false,
                // 항목 수
                itemCount: form.priorities.length,
                // 순서를 바꾸면 저장
                onReorderItem: (o, n) =>
                    update(() => form.reorderPriority(o, n)),
                // 끄는 동안 항목 모양
                proxyDecorator: (child, index, animation) {
                  // 애니메이션에 맞춰 다시 그린다
                  return AnimatedBuilder(
                    // 애니메이션
                    animation: animation,
                    // 그리는 함수
                    builder: (context, child) {
                      // 그림자가 있는 판
                      return Material(
                        // 그림자 높이
                        elevation: 6,
                        // 투명 바탕
                        color: Colors.transparent,
                        // 파란 그림자
                        shadowColor: AppColors.blue.withValues(alpha: 0.25),
                        // 둥근 모서리
                        borderRadius: BorderRadius.circular(14),
                        // 살짝 크게
                        child: Transform.scale(scale: 1.02, child: child),
                      );
                    },
                    // 원래 항목
                    child: child,
                  );
                },
                // 항목 하나 그리기
                itemBuilder: (context, i) {
                  // 항목 이름
                  final label = form.priorities[i];
                  // 3위 안인지
                  final isTop3 = i < 3;
                  // 눌러서 바로 끌 수 있게
                  return ReorderableDragStartListener(
                    // 항목 키 (이름)
                    key: ValueKey(label),
                    // 순번
                    index: i,
                    // 모양이 부드럽게 바뀌는 상자
                    child: AnimatedContainer(
                      // 0.22초
                      duration: const Duration(milliseconds: 220),
                      // 부드러운 움직임
                      curve: Curves.easeOutCubic,
                      // 아래 바깥 여백
                      margin: const EdgeInsets.only(bottom: 10),
                      // 안쪽 여백
                      padding: const EdgeInsets.symmetric(
                        // 좌우 14
                        horizontal: 14,
                        // 위아래 13
                        vertical: 13,
                      ),
                      // 꾸미기
                      decoration: BoxDecoration(
                        // 3위 안은 흰색, 아니면 회색
                        color: isTop3 ? Colors.white : AppColors.background,
                        // 둥근 모서리
                        borderRadius: BorderRadius.circular(14),
                        // 테두리
                        border: Border.all(
                          // 3위 안은 연한 파랑, 아니면 연한 선
                          color: isTop3
                              ? AppColors.blue.withValues(alpha: 0.35)
                              : AppColors.border,
                          // 3위 안은 조금 두껍게
                          width: isTop3 ? 1.3 : 1,
                        ),
                      ),
                      // 가로 배치
                      child: Row(
                        // 내용
                        children: [
                          // 끌기 아이콘
                          Icon(
                            // 점 여섯 개
                            Icons.drag_indicator_rounded,
                            // 파랑 / 회색
                            color: isTop3 ? AppColors.blue : AppColors.muted,
                            // 크기
                            size: 20,
                          ),
                          // 간격
                          const SizedBox(width: 10),
                          // 순위 원
                          AnimatedContainer(
                            // 0.22초
                            duration: const Duration(milliseconds: 220),
                            // 너비
                            width: 26,
                            // 높이
                            height: 26,
                            // 가운데
                            alignment: Alignment.center,
                            // 꾸미기
                            decoration: BoxDecoration(
                              // 3위 안은 파랑, 아니면 연한 회색
                              color: isTop3
                                  ? AppColors.blue
                                  : AppColors.muted.withValues(alpha: 0.25),
                              // 원
                              shape: BoxShape.circle,
                            ),
                            // 순위 숫자
                            child: Text(
                              // 1부터
                              '${i + 1}',
                              // 글자 모양
                              style: TextStyle(
                                // 크기 13
                                fontSize: 13,
                                // 흰색 / 기본색
                                color: isTop3 ? Colors.white : AppColors.text,
                                // 아주 굵게
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          // 간격
                          const SizedBox(width: 12),
                          // 남는 너비
                          Expanded(
                            // 항목 이름
                            child: Text(
                              // 글자
                              label,
                              // 글자 모양
                              style: TextStyle(
                                // 크기 15
                                fontSize: 15,
                                // 3위 안은 더 굵게
                                fontWeight: isTop3
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                // 기본 글자색
                                color: AppColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
