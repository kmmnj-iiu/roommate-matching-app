import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/models/profile_constants.dart';

/// 2. 내 정보 전체 항목 등록(및 수정) 페이지
class ProfileRegisterScreen extends StatefulWidget {
  final RegisteredUserProfile? initialProfile;

  /// 첫 등록처럼 EntryGate 안에 바로 놓일 때: 저장 후 화면을 닫지 않고 이 함수를 부른다
  final ValueChanged<RegisteredUserProfile>? onSaved;

  /// 있으면 오른쪽 위에 로그아웃 버튼을 둔다 (첫 등록 화면)
  final Future<void> Function()? onSignedOut;

  const ProfileRegisterScreen({
    super.key,
    this.initialProfile,
    this.onSaved,
    this.onSignedOut,
  });

  @override
  State<ProfileRegisterScreen> createState() => _ProfileRegisterScreenState();
}

class _ProfileRegisterScreenState extends State<ProfileRegisterScreen> {
  final _scroll = ScrollController();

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
  static const _steps = ['1. 기본 조건', '2. 생활패턴', '3. 생활습관', '4. 중요도'];

  @override
  void initState() {
    super.initState();
    final init = widget.initialProfile;
    if (init != null) {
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
        if (isNoClass(str)) {
          return const TimeOfDay(hour: 9, minute: 0);
        }
        return _parseTimeOfDay(str, fallbackHour: 9, fallbackMin: 0);
      });
      _dailyNoClass = List<bool>.generate(5, (i) {
        final str = init.dailyFirstClasses[i];
        return isNoClass(str);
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
      _priorities = List<String>.from(habitItems);
    }
  }

  TimeOfDay _parseTimeOfDay(
    String hhmm, {
    required int fallbackHour,
    required int fallbackMin,
  }) {
    final p = parseHhmm(hhmm);
    return p == null
        ? TimeOfDay(hour: fallbackHour, minute: fallbackMin)
        : TimeOfDay(hour: p[0], minute: p[1]);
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
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final dailyStrings = List<String>.generate(5, (i) {
        return _dailyNoClass[i]
            ? noClassText
            : _formatTimeOfDay(_dailyClassTimes[i]);
      });

      final summaryFirstClass = List<String>.generate(5, (i) {
        return '${weekdayShort[i]} ${dailyStrings[i]}';
      }).join(', ');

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
      if (widget.onSaved != null) {
        widget.onSaved!(saved);
      } else {
        Navigator.of(context).pop(saved);
      }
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
        title: const AppBrandTitle(),
        actions: [
          if (widget.onSignedOut != null)
            TextButton(
              onPressed: _saving ? null : widget.onSignedOut,
              child: const Text(
                '로그아웃',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (widget.onSignedOut != null) const SizedBox(width: 8),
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
                  if (_step == 0) _buildStep1(),
                  if (_step == 1) _buildStep2(),
                  if (_step == 2) _buildStep3(),
                  if (_step == 3) _buildStep4(),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
        // 큰 글씨 설정에서도 한 줄로 (넘치면 글자를 줄인다)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '기본 정보를 알려주세요',
            maxLines: 1,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              height: 1.32,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '기숙사 동과 흡연 여부는 1순위 필수 조건으로 저장됩니다.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        WhitePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '기숙사 동',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              // 동이 많아서 타일 대신 드롭다운으로 고른다
              _dropdown(
                value: _dorm,
                icon: Icons.apartment_rounded,
                options: {for (final d in Roommate.dorms) d: '기숙사 $d'},
                onChanged: (v) => setState(() => _dorm = v),
              ),
              const SizedBox(height: 22),
              const Text(
                '흡연 여부',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _dropdown(
                value: _smoking,
                icon: Icons.smoke_free_rounded,
                options: const {'X': '비흡연', 'O': '흡연'},
                onChanged: (v) => setState(() => _smoking = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 1단계 드롭다운 (기숙사 동·흡연 여부): 둥근 회색 상자 + 왼쪽 아이콘
  Widget _dropdown({
    required String value,
    required IconData icon,
    required Map<String, String> options,
    required ValueChanged<String> onChanged,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      menuMaxHeight: 360,
      borderRadius: BorderRadius.circular(14),
      icon: const Icon(Icons.expand_more_rounded, color: AppColors.muted),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: AppColors.blue),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.blue, 1.5),
      ),
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.text,
      ),
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 큰 글씨 설정에서도 한 줄로 (넘치면 글자를 줄인다)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '생활패턴을 알려주세요',
            maxLines: 1,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              height: 1.32,
            ),
          ),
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
              const Text(
                '요일별 첫 수업 시작 시간',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                '수업이 없는 요일은 체크해 주세요.',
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
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      isNoClass
                                          ? noClassText
                                          : _formatTimeOfDay(
                                              _dailyClassTimes[i],
                                            ),
                                      style: TextStyle(
                                        fontSize: 14.5,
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
      children: [
        Icon(icon, size: 20, color: AppColors.blue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.lightBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        timeText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.blue,
                        ),
                      ),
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
        ),
      ],
    );
  }

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 큰 글씨 설정에서도 한 줄로 (넘치면 글자를 줄인다)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '생활습관을 알려주세요',
            maxLines: 1,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              height: 1.32,
            ),
          ),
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
      ],
    );
  }

  /// 4단계: 생활습관 6가지의 중요도 순위 (AI 점수의 습관 가중치가 된다)
  Widget _buildStep4() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 큰 글씨 설정에서도 한 줄로 (넘치면 글자를 줄인다)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '중요한 순서를 정해주세요',
            maxLines: 1,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              height: 1.32,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '이 순위대로 AI 추천 점수가 계산돼요.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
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
                          fontSize: 11.5,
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
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: value > 0 ? () => onChanged(value - 1) : null,
            ),
            Text(
              '주 $value회',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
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
                        if (_step < _steps.length - 1) {
                          _goStep(_step + 1);
                        } else {
                          _saveAndFinish();
                        }
                      },
                child: Text(
                  _step < _steps.length - 1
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
