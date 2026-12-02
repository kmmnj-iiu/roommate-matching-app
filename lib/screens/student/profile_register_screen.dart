import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 2. 내 정보 전체 항목 등록(및 수정) 페이지
class ProfileRegisterScreen extends StatefulWidget {
  final RegisteredUserProfile? initialProfile;

  const ProfileRegisterScreen({super.key, this.initialProfile});

  @override
  State<ProfileRegisterScreen> createState() => _ProfileRegisterScreenState();
}

class _ProfileRegisterScreenState extends State<ProfileRegisterScreen> {
  final _scroll = ScrollController();
  final _name = TextEditingController();

  int _step = 0;
  String _dorm = Roommate.dorms.first;
  String _smoking = 'X';
  TimeOfDay _sleepTime = const TimeOfDay(hour: 0, minute: 30);
  TimeOfDay _wakeTime = const TimeOfDay(hour: 8, minute: 30);

  late List<TimeOfDay> _dailyClassTimes;
  late List<bool> _dailyNoClass;

  int _drink = 1;
  int _clean = 2;
  String _eat = '상관없음';
  String _call = '상관없음';
  bool _lightSleep = false;
  bool _snore = false;
  bool _saving = false;
  String? _error;

  late List<String> _priorities;

  static const _roomOptions = ['O', 'X', '상관없음'];
  static const _steps = ['1. 기본 조건', '2. 생활패턴', '3. 생활습관'];
  static const _weekdays = ['월요일', '화요일', '수요일', '목요일', '금요일'];

  @override
  void initState() {
    super.initState();
    final init = widget.initialProfile;
    if (init != null) {
      _name.text = init.name;
      _dorm = Roommate.normalizeDorm(init.dorm);
      _smoking = init.smoking;
      _sleepTime = _parseTimeOfDay(
        init.sleep,
        fallbackHour: 0,
        fallbackMin: 30,
      );
      _wakeTime = _parseTimeOfDay(init.wake, fallbackHour: 8, fallbackMin: 30);

      _dailyClassTimes = List<TimeOfDay>.generate(5, (i) {
        final str = init.dailyFirstClasses[i];
        if (str == '수업 없음' || str == '오전수업 없음') {
          return const TimeOfDay(hour: 9, minute: 0);
        }
        return _parseTimeOfDay(str, fallbackHour: 9, fallbackMin: 0);
      });
      _dailyNoClass = List<bool>.generate(5, (i) {
        final str = init.dailyFirstClasses[i];
        return str == '수업 없음' || str == '오전수업 없음';
      });

      _drink = init.drinkingPerWeek;
      _clean = init.cleaningPerWeek;
      _eat = init.eatInRoom;
      _call = init.callInRoom;
      _lightSleep = init.lightSleeper == 'O';
      _snore = init.snoring == 'O';
      _priorities = List<String>.from(init.rank3Priorities);
    } else {
      _dailyClassTimes = List<TimeOfDay>.filled(
        5,
        const TimeOfDay(hour: 9, minute: 0),
      );
      _dailyNoClass = List<bool>.filled(5, false);
      _priorities = ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도'];
    }
  }

  TimeOfDay _parseTimeOfDay(
    String hhmm, {
    required int fallbackHour,
    required int fallbackMin,
  }) {
    try {
      final p = hhmm.split(':');
      final h = int.parse(p[0]) % 24;
      final m = int.parse(p[1]);
      return TimeOfDay(hour: h, minute: m);
    } catch (_) {
      return TimeOfDay(hour: fallbackHour, minute: fallbackMin);
    }
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _pickTime({
    required TimeOfDay initial,
    required ValueChanged<TimeOfDay> onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.dial,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.blue,
              onPrimary: Colors.white,
              onSurface: AppColors.text,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _name.dispose();
    super.dispose();
  }

  void _goStep(int next) {
    if (next == 1 && _name.text.trim().isEmpty) {
      setState(() => _error = '이름(또는 닉네임)을 입력해 주세요.');
      return;
    }
    setState(() {
      _error = null;
      _step = next;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _onReorderPriority(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _priorities.removeAt(oldIndex);
      _priorities.insert(newIndex, item);
    });
  }

  Future<void> _saveAndFinish() async {
    if (_name.text.trim().isEmpty) {
      setState(() {
        _step = 0;
        _error = '이름(또는 닉네임)을 입력해 주세요.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final dailyStrings = List<String>.generate(5, (i) {
        return _dailyNoClass[i]
            ? '수업 없음'
            : _formatTimeOfDay(_dailyClassTimes[i]);
      });

      final shortDays = ['월', '화', '수', '목', '금'];
      final summaryFirstClass = List<String>.generate(5, (i) {
        return '${shortDays[i]} ${dailyStrings[i]}';
      }).join(', ');

      final profile = RegisteredUserProfile(
        // 학번은 로그인 계정에서 가져오며 화면에서 수정할 수 없다
        studentId: UserStorageService.currentStudentId ?? '',
        name: _name.text.trim(),
        dorm: _dorm,
        smoking: _smoking,
        sleep: _formatTimeOfDay(_sleepTime),
        wake: _formatTimeOfDay(_wakeTime),
        firstClass: summaryFirstClass,
        dailyFirstClasses: dailyStrings,
        stayInDorm: Roommate.unanalyzedStay, // GPS 기록을 AI가 분석해서 채움
        drinkingPerWeek: _drink,
        cleaningPerWeek: _clean,
        eatInRoom: _eat,
        callInRoom: _call,
        lightSleeper: _lightSleep ? 'O' : 'X',
        snoring: _snore ? 'O' : 'X',
        rank3Priorities: _priorities,
      );

      await UserStorageService.saveMyProfile(profile);

      if (!mounted) return;
      Navigator.of(context).pop(profile);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '저장하지 못했어요. ${friendlyError(e)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialProfile != null;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Text(
          isEdit ? '내 정보 수정' : '내 정보 등록',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Center(
              child: Text(
                '${_step + 1} / 3',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildStepHeader(),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warning,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_step == 0) _buildStep1(),
                  if (_step == 1) _buildStep2(),
                  if (_step == 2) _buildStep3(),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(isEdit),
    );
  }

  Widget _buildStepHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Row(
        children: List.generate(_steps.length, (i) {
          final done = i <= _step;
          final current = i == _step;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < _steps.length - 1 ? 8 : 0),
              child: GestureDetector(
                onTap: () => _goStep(i),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: done ? AppColors.blue : AppColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _steps[i],
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                        color: current ? AppColors.blue : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '내 기본 프로필을\n등록해 주세요',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.32,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '이름과 기숙사 동, 흡연 여부는 1순위 필수 조건으로 저장됩니다.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        InfoPill(text: '학번 ${UserStorageService.currentStudentId ?? '-'}'),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '이름 또는 닉네임',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _name,
                decoration: const InputDecoration(hintText: '예: 김민준'),
              ),
              const SizedBox(height: 22),
              const Text(
                '기숙사 동',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              // 운영 중인 동이 하나뿐이면 고르지 않고 보여주기만 한다
              if (Roommate.dorms.length == 1)
                Row(
                  children: [
                    const Icon(
                      Icons.apartment_rounded,
                      size: 20,
                      color: AppColors.blue,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '기숙사 ${Roommate.dorms.first}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.blue,
                      ),
                    ),
                  ],
                )
              else
                ChoiceTiles<String>(
                  value: _dorm,
                  options: {for (final d in Roommate.dorms) d: d},
                  onChanged: (v) => setState(() => _dorm = v),
                ),
              const SizedBox(height: 22),
              const Text(
                '흡연 여부',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ChoiceTiles<String>(
                value: _smoking,
                options: const {'X': '비흡연 (X)', 'O': '흡연 (O)'},
                onChanged: (v) => setState(() => _smoking = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '하루 생활패턴을\n입력해 주세요',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.32,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '시간을 눌러 시계 또는 키보드로 직접 시간을 선택할 수 있어요.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _timePickerTile(
                icon: Icons.bedtime_outlined,
                label: '평균 취침 시간',
                timeText: _formatTimeOfDay(_sleepTime),
                onTap: () => _pickTime(
                  initial: _sleepTime,
                  onSelected: (t) => setState(() => _sleepTime = t),
                ),
              ),
              const Divider(height: 24, color: AppColors.border),
              _timePickerTile(
                icon: Icons.wb_sunny_outlined,
                label: '평균 기상 시간',
                timeText: _formatTimeOfDay(_wakeTime),
                onTap: () => _pickTime(
                  initial: _wakeTime,
                  onSelected: (t) => setState(() => _wakeTime = t),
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
                      '기숙사 체류 시간은 따로 입력하지 않아요. 지난 학기 위치(GPS) 기록을 AI가 분석해서 매칭에 반영해요.',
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
              const Text(
                '요일별 첫 수업 시작 시간',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                '요일마다 시간을 눌러 선택하거나 공강(수업 없음)을 체크하세요.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              ...List.generate(5, (i) {
                final isNoClass = _dailyNoClass[i];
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
                        child: Text(
                          _weekdays[i],
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: isNoClass
                              ? null
                              : () => _pickTime(
                                  initial: _dailyClassTimes[i],
                                  onSelected: (t) =>
                                      setState(() => _dailyClassTimes[i] = t),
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
                                Text(
                                  isNoClass
                                      ? '수업 없음'
                                      : _formatTimeOfDay(_dailyClassTimes[i]),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: isNoClass
                                        ? AppColors.muted
                                        : AppColors.blue,
                                  ),
                                ),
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
                        onTap: () => setState(
                          () => _dailyNoClass[i] = !_dailyNoClass[i],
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
                              onChanged: (v) =>
                                  setState(() => _dailyNoClass[i] = v ?? false),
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

  Widget _timePickerTile({
    required IconData icon,
    required String label,
    required String timeText,
    required VoidCallback onTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: AppColors.blue),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  timeText,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.blue,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '생활습관과 우선순위를\n설정해 주세요',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            height: 1.32,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '여기서 등록한 우선순위 그대로 AI 추천 점수가 산출됩니다.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _counterRow(
                label: '일주일 음주 빈도',
                value: _drink,
                onChanged: (v) => setState(() => _drink = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              _counterRow(
                label: '일주일 청소 빈도',
                value: _clean,
                onChanged: (v) => setState(() => _clean = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              const Text(
                '방 안 식사 허용',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ChoiceTiles<String>(
                value: _eat,
                options: {for (final o in _roomOptions) o: o},
                onChanged: (v) => setState(() => _eat = v),
              ),
              const SizedBox(height: 20),
              const Text(
                '방 안 통화 허용',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ChoiceTiles<String>(
                value: _call,
                options: {for (final o in _roomOptions) o: o},
                onChanged: (v) => setState(() => _call = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.blue,
                title: const Text(
                  '잠귀가 예민한 편이에요',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                value: _lightSleep,
                onChanged: (v) => setState(() => _lightSleep = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.blue,
                title: const Text(
                  '코골이가 있는 편이에요',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                value: _snore,
                onChanged: (v) => setState(() => _snore = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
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
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.blue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '항목을 길게 눌러 위아래로 끌어당겨 순위를 정해주세요.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _priorities.length,
                onReorder: _onReorderPriority,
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
                  final label = _priorities[i];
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
                                fontSize: 12.5,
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
                                fontSize: 14.5,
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

  Widget _counterRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: value > 0 ? () => onChanged(value - 1) : null,
            ),
            Text(
              '주 $value회',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: value < 7 ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomBar(bool isEdit) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : () => _goStep(_step - 1),
                  child: const Text('이전'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _saving
                    ? null
                    : () {
                        if (_step < 2) {
                          _goStep(_step + 1);
                        } else {
                          _saveAndFinish();
                        }
                      },
                child: Text(
                  _step < 2
                      ? '다음'
                      : (_saving
                            ? '저장 중...'
                            : (isEdit ? '수정 완료' : '내 정보 등록 완료')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
