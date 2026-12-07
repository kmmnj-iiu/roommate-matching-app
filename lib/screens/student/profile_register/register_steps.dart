import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/screens/student/profile_register/profile_form.dart';
import 'package:dorm_mate/screens/student/profile_register/register_inputs.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 내 정보 등록 네 단계. 각 단계는 [form] 값을 [update] 안에서 바꾼다
/// ([update]는 화면의 setState라서 바꾸면 바로 다시 그려진다).

const _roomOptions = ['O', 'X', '상관없음'];

/// 1단계: 기숙사 동 · 흡연 여부 (필수 조건: 같은 동, 같은 흡연 여부끼리만 매칭)
class BasicStep extends StatelessWidget {
  final ProfileForm form;
  final void Function(VoidCallback change) update;

  const BasicStep({super.key, required this.form, required this.update});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepTitle('기본 정보를 알려주세요', subtitle: '같은 동, 같은 흡연 여부끼리 매칭돼요.'),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('기숙사 동'),
              const SizedBox(height: 10),
              // 동이 많아서 타일 대신 드롭다운으로 고른다
              RegisterDropdown(
                value: form.dorm,
                icon: Icons.apartment_rounded,
                options: {for (final d in Roommate.dorms) d: '기숙사 $d'},
                onChanged: (v) => update(() => form.dorm = v),
              ),
              const SizedBox(height: 22),
              const FieldLabel('흡연 여부'),
              const SizedBox(height: 10),
              RegisterDropdown(
                value: form.smoking,
                icon: Icons.smoke_free_rounded,
                options: const {'X': '비흡연', 'O': '흡연'},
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
  final ProfileForm form;
  final void Function(VoidCallback change) update;

  const PatternStep({super.key, required this.form, required this.update});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepTitle('생활패턴을 알려주세요'),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TimePickerTile(
                icon: Icons.bedtime_outlined,
                label: '평균 취침 시간',
                timeText: ProfileForm.format(form.sleepTime),
                onTap: () => pickTime(
                  context,
                  initial: form.sleepTime,
                  onSelected: (t) => update(() => form.sleepTime = t),
                ),
              ),
              const Divider(height: 24, color: AppColors.border),
              TimePickerTile(
                icon: Icons.wb_sunny_outlined,
                label: '평균 기상 시간',
                timeText: ProfileForm.format(form.wakeTime),
                onTap: () => pickTime(
                  context,
                  initial: form.wakeTime,
                  onSelected: (t) => update(() => form.wakeTime = t),
                ),
              ),
              const Divider(height: 24, color: AppColors.border),
              // 기숙사 체류 시간은 입력받지 않는다: 지난 학기 GPS 기록을 AI가 분석한다
              const Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: AppColors.muted,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '체류 시간은 GPS 기록으로 AI가 분석해요.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('요일별 첫 수업'),
              const SizedBox(height: 4),
              const Text(
                '수업이 없는 요일은 체크해 주세요.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              ...List.generate(5, (i) {
                final isNoClass = form.dailyNoClass[i];
                return Container(
                  margin: EdgeInsets.only(bottom: i < 4 ? 10 : 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            weekdayLong[i],
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: isNoClass
                              ? null
                              : () => pickTime(
                                  context,
                                  initial: form.dailyClassTimes[i],
                                  onSelected: (t) =>
                                      update(() => form.dailyClassTimes[i] = t),
                                ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isNoClass
                                  ? Colors.white.withValues(alpha: 0.5)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      isNoClass
                                          ? noClassText
                                          : ProfileForm.format(
                                              form.dailyClassTimes[i],
                                            ),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isNoClass
                                            ? AppColors.muted
                                            : AppColors.blue,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                  color: isNoClass
                                      ? AppColors.muted
                                      : AppColors.blue,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => update(
                          () => form.dailyNoClass[i] = !form.dailyNoClass[i],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: isNoClass,
                              activeColor: AppColors.blue,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) => update(
                                () => form.dailyNoClass[i] = v ?? false,
                              ),
                            ),
                            const Text(
                              '없음',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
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
  final ProfileForm form;
  final void Function(VoidCallback change) update;

  const HabitStep({super.key, required this.form, required this.update});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepTitle('생활습관을 알려주세요'),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CounterRow(
                label: '일주일 음주 빈도',
                value: form.drink,
                onChanged: (v) => update(() => form.drink = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              CounterRow(
                label: '일주일 청소 빈도',
                value: form.clean,
                onChanged: (v) => update(() => form.clean = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              const FieldLabel('방 안 식사 허용'),
              const SizedBox(height: 10),
              ChoiceTiles<String>(
                value: form.eat,
                options: {for (final o in _roomOptions) o: o},
                onChanged: (v) => update(() => form.eat = v),
              ),
              const SizedBox(height: 20),
              const FieldLabel('방 안 통화 허용'),
              const SizedBox(height: 10),
              ChoiceTiles<String>(
                value: form.call,
                options: {for (final o in _roomOptions) o: o},
                onChanged: (v) => update(() => form.call = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.blue,
                title: const Text(
                  '잠귀가 예민한 편이에요',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                value: form.lightSleep,
                onChanged: (v) => update(() => form.lightSleep = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.blue,
                title: const Text(
                  '코골이가 있는 편이에요',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                value: form.snore,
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
  final ProfileForm form;
  final void Function(VoidCallback change) update;

  const PriorityStep({super.key, required this.form, required this.update});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepTitle('중요한 순서를 정해주세요', subtitle: '이 순위대로 AI 추천 점수가 계산돼요.'),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '생활습관 중요도 순위',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlue,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '드래그로 순서 변경',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.blue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: form.priorities.length,
                onReorderItem: (o, n) =>
                    update(() => form.reorderPriority(o, n)),
                proxyDecorator: (child, index, animation) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (context, child) {
                      return Material(
                        elevation: 6,
                        color: Colors.transparent,
                        shadowColor: AppColors.blue.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(14),
                        child: Transform.scale(scale: 1.02, child: child),
                      );
                    },
                    child: child,
                  );
                },
                itemBuilder: (context, i) {
                  final label = form.priorities[i];
                  final isTop3 = i < 3;
                  return ReorderableDragStartListener(
                    key: ValueKey(label),
                    index: i,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: isTop3 ? Colors.white : AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isTop3
                              ? AppColors.blue.withValues(alpha: 0.35)
                              : AppColors.border,
                          width: isTop3 ? 1.3 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.drag_indicator_rounded,
                            color: isTop3 ? AppColors.blue : AppColors.muted,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isTop3
                                  ? AppColors.blue
                                  : AppColors.muted.withValues(alpha: 0.25),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                color: isTop3 ? Colors.white : AppColors.text,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isTop3
                                    ? FontWeight.w700
                                    : FontWeight.w600,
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
