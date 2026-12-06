import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 2. 내 정보 전체 항목 등록(및 수정) 페이지. 3단계(기본 조건 → 생활패턴 → 생활습관)로 입력하고,
/// 저장에 성공하면 저장된 프로필을 돌려주며 닫힌다
class ProfileRegisterScreen extends StatefulWidget {
  final RegisteredUserProfile? initialProfile;

  const ProfileRegisterScreen({super.key, this.initialProfile});

  @override
  State<ProfileRegisterScreen> createState() => _ProfileRegisterScreenState();
}

class _ProfileRegisterScreenState extends State<ProfileRegisterScreen> {
  final _scroll = ScrollController();

  static const _defaultSleep = TimeOfDay(hour: 0, minute: 30);
  static const _defaultWake = TimeOfDay(hour: 8, minute: 30);
  static const _defaultClass = TimeOfDay(hour: 9, minute: 0);

  int _step = 0;
  String _dorm = Roommate.dorms.first;
  String _smoking = 'X';
  TimeOfDay _sleepTime = _defaultSleep;
  TimeOfDay _wakeTime = _defaultWake;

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
  static const _lastStep = 2;

  @override
  void initState() {
    super.initState();
    final init = widget.initialProfile;
    if (init != null) {
      _dorm = init.dorm;
      _smoking = init.smoking;
      _sleepTime = _toTimeOfDay(init.sleep, _defaultSleep);
      _wakeTime = _toTimeOfDay(init.wake, _defaultWake);
      // 공강('수업 없음')인 요일은 시간 칸을 기본값(09:00)으로 둔다
      _dailyClassTimes = [
        for (final v in init.dailyFirstClasses) _toTimeOfDay(v, _defaultClass),
      ];
      _dailyNoClass = [for (final v in init.dailyFirstClasses) isNoClass(v)];

      _drink = init.drinkingPerWeek;
      _clean = init.cleaningPerWeek;
      _eat = init.eatInRoom;
      _call = init.callInRoom;
      _lightSleep = init.lightSleeper == 'O';
      _snore = init.snoring == 'O';
      _priorities = List<String>.from(init.rank3Priorities);
    } else {
      _dailyClassTimes = List<TimeOfDay>.filled(5, _defaultClass);
      _dailyNoClass = List<bool>.filled(5, false);
      _priorities = List<String>.from(habitItems);
    }
  }

  /// 'HH:mm' → TimeOfDay (형식이 아니면 [fallback])
  TimeOfDay _toTimeOfDay(String hhmm, TimeOfDay fallback) {
    final p = parseHhmm(hhmm);
    return p == null ? fallback : TimeOfDay(hour: p[0], minute: p[1]);
  }

  String _formatTimeOfDay(TimeOfDay t) => formatHhmm(t.hour, t.minute);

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
    super.dispose();
  }

  void _goStep(int next) {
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

  /// onReorderItem은 꺼낸 항목을 뺀 뒤의 위치를 newIndex로 준다
  void _onReorderPriority(int oldIndex, int newIndex) {
    setState(() {
      final item = _priorities.removeAt(oldIndex);
      _priorities.insert(newIndex, item);
    });
  }

  Future<void> _saveAndFinish() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final dailyStrings = [
        for (var i = 0; i < 5; i++)
          _dailyNoClass[i]
              ? noClassText
              : _formatTimeOfDay(_dailyClassTimes[i]),
      ];
      // 예: '월 09:00, 화 수업 없음, ...'
      final summaryFirstClass = [
        for (final (i, s) in dailyStrings.indexed) '${weekdayShort[i]} $s',
      ].join(', ');

      final profile = RegisteredUserProfile(
        // 학번은 로그인 계정에서 가져오며 화면에서 수정할 수 없다
        studentId: UserStorageService.currentStudentId ?? '',
        name: '', // 실명·닉네임은 계정(학교 명단)에 따로 저장되어 있다
        dorm: _dorm,
        smoking: _smoking,
        sleep: _formatTimeOfDay(_sleepTime),
        wake: _formatTimeOfDay(_wakeTime),
        firstClass: summaryFirstClass,
        dailyFirstClasses: dailyStrings,
        drinkingPerWeek: _drink,
        cleaningPerWeek: _clean,
        eatInRoom: _eat,
        callInRoom: _call,
        lightSleeper: _lightSleep ? 'O' : 'X',
        snoring: _snore ? 'O' : 'X',
        rank3Priorities: _priorities,
      );

      final saved = await UserStorageService.saveMyProfile(profile);

      if (!mounted) return;
      Navigator.of(context).pop(saved);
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
                '${_step + 1} / ${_steps.length}',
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
                    WarningBanner(_error!),
                    const SizedBox(height: 14),
                  ],
                  switch (_step) {
                    0 => _buildStep1(),
                    1 => _buildStep2(),
                    _ => _buildStep3(),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(isEdit),
    );
  }

  /// 맨 위 단계 표시 막대 (누르면 그 단계로 이동)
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

  /// 단계 맨 위의 큰 제목 + 안내 한 줄
  List<Widget> _stepIntro(String title, String subtitle) => [
    Text(
      title,
      style: const TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        color: AppColors.text,
        height: 1.32,
      ),
    ),
    const SizedBox(height: 8),
    Text(
      subtitle,
      style: const TextStyle(fontSize: 14, color: AppColors.muted),
    ),
    const SizedBox(height: 20),
  ];

  /// 입력 항목 이름 (아래 10px 띄움)
  List<Widget> _fieldLabel(String text) => [
    Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 10),
  ];

  /// 1단계: 기숙사 동 · 흡연 여부
  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._stepIntro('내 기본 프로필을\n등록해 주세요', '기숙사 동과 흡연 여부는 1순위 필수 조건으로 저장됩니다.'),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ..._fieldLabel('기숙사 동'),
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
              ..._fieldLabel('흡연 여부'),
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

  /// 2단계: 취침·기상 시간, 요일별 첫 수업
  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._stepIntro(
          '하루 생활패턴을\n입력해 주세요',
          '시간을 눌러 시계 또는 키보드로 직접 시간을 선택할 수 있어요.',
        ),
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
              for (var i = 0; i < 5; i++) _dayClassRow(i),
            ],
          ),
        ),
      ],
    );
  }

  /// 요일 한 줄: 요일 이름 · 첫 수업 시간 버튼 · '없음'(공강) 체크
  Widget _dayClassRow(int i) {
    final noClass = _dailyNoClass[i];
    return Container(
      margin: EdgeInsets.only(bottom: i < 4 ? 10 : 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: noClass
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
                  color: noClass
                      ? Colors.white.withValues(alpha: 0.5)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // 좁은 화면·큰 글씨에서는 칸에 맞게 글자를 줄인다
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          noClass
                              ? noClassText
                              : _formatTimeOfDay(_dailyClassTimes[i]),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: noClass ? AppColors.muted : AppColors.blue,
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.access_time_rounded,
                      size: 18,
                      color: noClass ? AppColors.muted : AppColors.blue,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => setState(() => _dailyNoClass[i] = !_dailyNoClass[i]),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: noClass,
                  activeColor: AppColors.blue,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
  }

  /// 항목 이름 + 누르면 시간 선택 창이 열리는 시간 버튼
  Widget _timePickerTile({
    required IconData icon,
    required String label,
    required String timeText,
    required VoidCallback onTap,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.blue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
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

  /// 3단계: 생활습관 6가지 + 중요도 순위
  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._stepIntro(
          '생활습관과 우선순위를\n설정해 주세요',
          '여기서 등록한 우선순위 그대로 AI 추천 점수가 산출됩니다.',
        ),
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
              ..._fieldLabel('방 안 식사'),
              ChoiceTiles<String>(
                value: _eat,
                options: {for (final o in _roomOptions) o: roomOptionLabel(o)},
                onChanged: (v) => setState(() => _eat = v),
              ),
              const SizedBox(height: 20),
              ..._fieldLabel('방 안 통화'),
              ChoiceTiles<String>(
                value: _call,
                options: {for (final o in _roomOptions) o: roomOptionLabel(o)},
                onChanged: (v) => setState(() => _call = v),
              ),
              const Divider(height: 24, color: AppColors.border),
              _switchRow(
                '잠귀가 예민한 편이에요',
                _lightSleep,
                (v) => setState(() => _lightSleep = v),
              ),
              _switchRow(
                '코골이가 있는 편이에요',
                _snore,
                (v) => setState(() => _snore = v),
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
                onReorderItem: _onReorderPriority,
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

  /// 켜고 끄는 한 줄 (잠귀·코골이)
  Widget _switchRow(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: AppColors.blue,
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  /// 주당 횟수 (0~7회) 빼기·더하기 줄
  Widget _counterRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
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

  /// 이전 / 다음(마지막 단계에서는 저장) 버튼
  Widget _buildBottomBar(bool isEdit) {
    return BottomBar(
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
                      if (_step < _lastStep) {
                        _goStep(_step + 1);
                      } else {
                        _saveAndFinish();
                      }
                    },
              child: Text(
                _step < _lastStep
                    ? '다음'
                    : (_saving ? '저장 중...' : (isEdit ? '수정 완료' : '내 정보 등록 완료')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
