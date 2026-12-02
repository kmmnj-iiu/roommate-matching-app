import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/friend_request_screen.dart';
import 'package:dorm_mate/screens/student/profile_register_screen.dart';
import 'package:dorm_mate/screens/student/result_screen.dart';
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 3. 등록 완료 학생 사용자가 바로 만나는 AI 룸메이트 추천 홈 화면
class RecommendationDashboardScreen extends StatefulWidget {
  final RegisteredUserProfile user;
  final ValueChanged<RegisteredUserProfile> onProfileUpdated;
  final VoidCallback onProfileCleared;
  final Future<void> Function() onSignedOut;

  /// 신청 현황·쪽지함에서 돌아왔을 때 (그 사이 룸메이트가 확정됐을 수 있음)
  final Future<void> Function() onReturnFromStatus;

  const RecommendationDashboardScreen({
    super.key,
    required this.user,
    required this.onProfileUpdated,
    required this.onProfileCleared,
    required this.onSignedOut,
    required this.onReturnFromStatus,
  });

  @override
  State<RecommendationDashboardScreen> createState() =>
      _RecommendationDashboardScreenState();
}

class _RecommendationDashboardScreenState
    extends State<RecommendationDashboardScreen> {
  bool _loading = false;
  String? _error;

  ApplicationPeriod? _period; // 신청 기간 (불러오기 전에는 null)
  String _preference = MatchingPreference.choose;
  bool _savingPreference = false;

  bool get _applicationClosed => _period != null && !_period!.isOpen;

  @override
  void initState() {
    super.initState();
    _loadMatchingStatus();
  }

  Future<void> _loadMatchingStatus() async {
    try {
      final period = await UserStorageService.getApplicationPeriod();
      final preference = await UserStorageService.getMatchingPreference();
      if (!mounted) return;
      setState(() {
        _period = period;
        _preference = preference;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _changePreference(String preference) async {
    if (_savingPreference || preference == _preference) return;
    setState(() => _savingPreference = true);
    try {
      await UserStorageService.setMatchingPreference(preference);
      if (!mounted) return;
      setState(() => _preference = preference);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              preference == MatchingPreference.auto
                  ? '자동 매칭 희망으로 바꿨어요. 마감 후 기숙사에서 룸메이트를 배정해 드려요.'
                  : '직접 선택으로 바꿨어요. 추천을 보고 마음에 드는 학생에게 신청해 보세요.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(friendlyError(e))));
      await _loadMatchingStatus(); // 마감 등으로 실패했으면 최신 상태로 다시 표시
    } finally {
      if (mounted) setState(() => _savingPreference = false);
    }
  }

  Future<void> _openStatus() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const RoommateStatusScreen()));
    // 그 사이 확정됐으면 EntryGate가 매칭 완료 화면으로 바꿔 준다
    await widget.onReturnFromStatus();
    if (mounted) await _loadMatchingStatus();
  }

  // 초기화: 확인을 받은 뒤 프로필과 나와 관련된 신청을 모두 지운다
  Future<void> _confirmClearProfile() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '내 정보 초기화',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '초기화하면 다음 내용이 모두 삭제돼요.\n\n'
          '• 내 프로필(생활패턴·생활습관)\n'
          '• 내가 보낸 룸메이트 신청과 내가 받은 신청\n'
          '• 진행 중인 확정 요청\n\n'
          '로그인 계정과 쪽지 기록은 남아요. 계속할까요?',
          style: TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE53935),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _loading = true);
    try {
      await UserStorageService.clearMyProfile();
      if (!mounted) return;
      widget.onProfileCleared();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('초기화에 실패했어요: ${friendlyError(e)}')),
        );
    }
  }

  int _hhmmToMinutes(String hhmm) {
    final parts = hhmm.split(':');
    int h = int.parse(parts[0]);
    if (h < 12) h += 24;
    return h * 60 + int.parse(parts[1]);
  }

  String _priorityNameToKey(String label) {
    switch (label) {
      case '음주 빈도':
        return 'drink';
      case '청소 빈도':
        return 'clean';
      case '방 안 식사':
        return 'meal';
      case '방 안 통화':
        return 'call';
      case '잠귀 예민도':
        return 'sensitive';
      case '코골이 여부':
        return 'snore';
      default:
        return 'sensitive';
    }
  }

  int _roomOptionToInt(String opt) {
    if (opt == 'X') return 0;
    if (opt == 'O') return 1;
    return 2;
  }

  Future<void> _runAiMatching() async {
    final u = widget.user;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await AiMatchingService.findTop5Matches(
        myStudentId: u.studentId,
        myDorm: u.dorm,
        mySmoking: u.smoking,
        mySleep: u.sleep,
        myWake: u.wake,
        myFirstClass: u.firstClass,
        myDrinking: u.drinkingPerWeek,
        myCleaning: u.cleaningPerWeek,
        myEatInRoom: u.eatInRoom,
        myCallInRoom: u.callInRoom,
        myLightSleeper: u.lightSleeper,
        mySnoring: u.snoring,
        rank3Priorities: u.rank3Priorities,
      );

      if (!mounted) return;

      if (response.recommendations.isEmpty) {
        setState(() {
          _error =
              '아직 ${u.dorm} · 흡연(${u.smoking}) 조건이 같은 다른 학생이 등록하지 않았어요. '
              '다른 학생이 프로필을 등록하면 다시 추천받아 보세요.';
        });
        return;
      }

      final wakeMin = _hhmmToMinutes(u.wake);
      final List<int?> dailyFirstClassMins = u.dailyFirstClasses.map((str) {
        if (str == '수업 없음' || str == '오전수업 없음') return null;
        return _hhmmToMinutes(str);
      }).toList();

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            response: response,
            myDorm: u.dorm,
            mySmoking: u.smoking == 'O',
            myBed: _hhmmToMinutes(u.sleep),
            myWake: List<int>.filled(5, wakeMin),
            myFirstClass: dailyFirstClassMins,
            myStayLabel: response.myStayLabel,
            myHabits: {
              'drink': u.drinkingPerWeek,
              'clean': u.cleaningPerWeek,
              'meal': _roomOptionToInt(u.eatInRoom),
              'call': _roomOptionToInt(u.callInRoom),
              'sensitive': u.lightSleeper == 'O' ? 1 : 0,
              'snore': u.snoring == 'O' ? 1 : 0,
            },
            myPriorityKeys: u.rank3Priorities.map(_priorityNameToKey).toList(),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
      await _loadMatchingStatus();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // 매칭 방식 선택 + 신청 마감일 패널
  Widget _buildMatchingStatusPanel() {
    final period = _period;
    final dDay = period?.dDayText ?? '';
    return WhitePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '매칭 방식',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (dDay.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _applicationClosed
                        ? AppColors.warning
                        : AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    dDay,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _applicationClosed
                          ? const Color(0xFFF57C00)
                          : AppColors.blue,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            period == null
                ? '신청 기간을 불러오는 중...'
                : '룸메이트 신청 마감: ${period.deadlineText}',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          if (_applicationClosed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warning,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                '신청 기간이 끝났어요. 아직 룸메이트가 정해지지 않았다면 '
                '기숙사에서 AI로 생활패턴이 잘 맞는 룸메이트를 배정해 드려요.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                  height: 1.45,
                ),
              ),
            )
          else ...[
            ChoiceTiles<String>(
              value: _preference,
              options: const {
                MatchingPreference.choose: '추천 보고 직접 고를게요',
                MatchingPreference.auto: '알아서 매칭해 주세요',
              },
              onChanged: (v) {
                if (!_loading && period != null) _changePreference(v);
              },
            ),
            const SizedBox(height: 10),
            Text(
              _preference == MatchingPreference.auto
                  ? '마감 후 기숙사에서 AI로 생활패턴이 잘 맞는 룸메이트를 배정해 드려요. '
                        '그 전에도 추천을 보거나 받은 신청을 수락할 수 있어요.'
                  : 'AI 추천을 보고 마음에 드는 학생에게 직접 신청하세요. '
                        '마감까지 정해지지 않으면 기숙사에서 자동으로 매칭해 드려요.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: const Row(
          children: [
            Icon(Icons.meeting_room_outlined, color: AppColors.blue),
            SizedBox(width: 8),
            Text(
              '룸핏',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _confirmClearProfile,
            child: const Text(
              '초기화',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: _loading ? null : widget.onSignedOut,
            child: const Text(
              '로그아웃',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '안녕하세요, ${u.name}님!\n등록된 조건으로 바로 추천받을 수 있어요',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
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
            _buildMatchingStatusPanel(),
            const SizedBox(height: 14),
            // 받은 신청 수락, 쪽지, 확정 요청·승인은 신청 현황·쪽지함에서
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lightBlue,
                foregroundColor: AppColors.blue,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _loading ? null : _openStatus,
              icon: const Icon(Icons.mark_email_unread_rounded),
              label: const Text('룸메이트 신청 현황 · 쪽지함'),
            ),
            const SizedBox(height: 10),
            // 원하는 친구가 있는 학생은 학번/이름으로 찾아 바로 신청
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.text,
                side: const BorderSide(color: AppColors.border, width: 1.3),
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _loading
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FriendRequestScreen(me: u),
                      ),
                    ),
              icon: const Icon(
                Icons.person_search_rounded,
                color: AppColors.blue,
              ),
              label: const Text('원하는 친구가 있어요 · 학번/이름으로 신청'),
            ),
            const SizedBox(height: 14),
            WhitePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '내 등록 프로필 요약',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _loading
                            ? null
                            : () async {
                                final updated = await Navigator.of(context)
                                    .push<RegisteredUserProfile>(
                                      MaterialPageRoute(
                                        builder: (_) => ProfileRegisterScreen(
                                          initialProfile: u,
                                        ),
                                      ),
                                    );
                                if (updated != null) {
                                  widget.onProfileUpdated(updated);
                                }
                              },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('내 정보 수정'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      InfoPill(text: '학번 ${u.studentId}'),
                      InfoPill(text: u.dorm),
                      InfoPill(text: '흡연 ${u.smoking}'),
                      InfoPill(text: '취침 ${u.sleep}'),
                      InfoPill(text: '기상 ${u.wake}'),
                      const InfoPill(text: '체류 GPS 자동 분석'),
                      InfoPill(text: '음주 주 ${u.drinkingPerWeek}회'),
                      InfoPill(text: '청소 주 ${u.cleaningPerWeek}회'),
                      InfoPill(text: '식사 ${u.eatInRoom}'),
                      InfoPill(text: '통화 ${u.callInRoom}'),
                      InfoPill(text: '잠귀예민 ${u.lightSleeper}'),
                      InfoPill(text: '코골이 ${u.snoring}'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '첫 수업: ${u.firstClass}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                      height: 1.4,
                    ),
                  ),
                  const Divider(height: 24, color: AppColors.border),
                  Text(
                    '1순위 중요 습관: ${u.rank3Priorities.first} (외 ${u.rank3Priorities.length - 1}개 항목)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.blue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: (_loading || _applicationClosed) ? null : _runAiMatching,
            child: _loading
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 10),
                      Text('AI가 룸메이트를 분석하고 있어요...'),
                    ],
                  )
                : Text(
                    _applicationClosed
                        ? '신청 기간이 끝났어요'
                        : '내 조건으로 바로 AI 룸메이트 추천받기',
                  ),
          ),
        ),
      ),
    );
  }
}
