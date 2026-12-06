import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/nickname_screen.dart';
import 'package:dorm_mate/screens/student/profile_register_screen.dart';
import 'package:dorm_mate/screens/student/result_screen.dart';
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/services/dorm_stay_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/ui/profile_widgets.dart';
import 'package:dorm_mate/models/profile_constants.dart';

/// 3. 등록 완료 학생 사용자가 바로 만나는 AI 룸메이트 추천 홈 화면
class RecommendationDashboardScreen extends StatefulWidget {
  final RegisteredUserProfile user;
  final ValueChanged<RegisteredUserProfile> onProfileUpdated;
  final Future<void> Function() onSignedOut;

  /// 신청 현황·쪽지함에서 돌아왔을 때 (그 사이 룸메이트가 확정됐을 수 있음)
  final Future<void> Function() onReturnFromStatus;

  const RecommendationDashboardScreen({
    super.key,
    required this.user,
    required this.onProfileUpdated,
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
  int _actionCount = 0; // 쪽지 아이콘 배지: 내가 처리해야 할 신청·확정 요청 수
  String? _myStay; // 이미 분석된 내 기숙사 체류 (예: 중간 (42%)), 아직 없으면 null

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
      await _loadActionCount();
      await _loadMyStay();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    }
  }

  // 체류는 GPS 기록을 AI가 분석한 값이라 저장된 결과만 읽는다 (여기서는 AI를 부르지 않음)
  Future<void> _changeNickname() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => NicknameScreen(
          current: widget.user.nickname,
          onSaved: () => Navigator.pop(context, true),
        ),
      ),
    );
    // EntryGate가 내 정보를 다시 읽어 새 닉네임으로 인사말을 바꾼다
    if (changed == true) await widget.onReturnFromStatus();
  }

  Future<void> _loadMyStay() async {
    final me = (await DormStayService.withCachedStay([
      widget.user.toRoommate(),
    ])).first;
    final label = me.stayLabel;
    if (!mounted) return;
    setState(
      () => _myStay = label == Roommate.unanalyzedStay
          ? null
          : Roommate.shortStay(label),
    );
  }

  // 배지 숫자만 못 불러온 것은 화면에 오류로 보여줄 정도가 아니라서 로그만 남긴다
  Future<void> _loadActionCount() async {
    try {
      final count = await UserStorageService.countActionNeeded();
      if (mounted) setState(() => _actionCount = count);
    } catch (e) {
      debugPrint('처리할 신청 수 불러오기 실패: $e');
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

  Future<void> _editProfile() async {
    final updated = await Navigator.of(context).push<RegisteredUserProfile>(
      MaterialPageRoute(
        builder: (_) => ProfileRegisterScreen(initialProfile: widget.user),
      ),
    );
    if (updated != null) widget.onProfileUpdated(updated);
  }

  Future<void> _openStatus() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const RoommateStatusScreen()));
    // 그 사이 확정됐으면 EntryGate가 매칭 완료 화면으로 바꿔 준다
    await widget.onReturnFromStatus();
    if (mounted) await _loadMatchingStatus();
  }

  Future<void> _runAiMatching() async {
    final u = widget.user;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await AiMatchingService.findTop5Matches(u);

      if (!mounted) return;

      if (response.recommendations.isEmpty) {
        setState(() {
          _error =
              '아직 ${u.dorm} · ${u.smoking == 'O' ? '흡연' : '비흡연'} 조건이 같은 다른 학생이 등록하지 않았어요. '
              '다른 학생이 프로필을 등록하면 다시 추천받아 보세요.';
        });
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(response: response, me: u),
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
                          ? AppColors.caution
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
          const SizedBox(height: 12),
          if (_applicationClosed)
            const WarningBanner(
              '신청 기간이 끝났어요. 아직 룸메이트가 정해지지 않았다면 '
              '기숙사에서 AI로 생활패턴이 잘 맞는 룸메이트를 배정해 드려요.',
              lineHeight: 1.45,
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
            const SizedBox(height: 8),
            Text(
              _preference == MatchingPreference.auto
                  ? '마감 후 기숙사에서 AI로 룸메이트를 배정해 드려요.'
                  : '마감까지 못 정하면 기숙사에서 자동으로 매칭돼요.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// '알아서 매칭해 주세요'를 고른 상태 (직접 추천받기 버튼을 막는다)
  bool get _wantsAuto => _preference == MatchingPreference.auto;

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
              'Dorm Mate',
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
            // 인사말 오른쪽 끝에 쪽지함(신청 현황) 버튼
            Row(
              children: [
                Expanded(
                  child: Text(
                    '안녕하세요, ${u.displayName}님!',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '닉네임 바꾸기',
                  onPressed: _loading ? null : _changeNickname,
                  icon: const Icon(
                    Icons.drive_file_rename_outline_rounded,
                    color: AppColors.muted,
                  ),
                ),
                IconButton(
                  tooltip: '신청 현황 · 쪽지함',
                  onPressed: _loading ? null : _openStatus,
                  icon: Badge(
                    isLabelVisible: _actionCount > 0,
                    label: Text('$_actionCount'),
                    backgroundColor: AppColors.danger,
                    child: const Icon(
                      Icons.mail_outline_rounded,
                      color: AppColors.blue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              WarningBanner(_error!),
              const SizedBox(height: 14),
            ],
            _buildMatchingStatusPanel(),
            const SizedBox(height: 14),
            // 내 프로필: 접혀 있을 때는 머리만, 누르면 생활패턴·생활습관까지 펼쳐진다
            _MyProfileCard(
              profile: u,
              stayText: _myStay,
              onEdit: _loading ? null : _editProfile,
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
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: (_loading || _applicationClosed || _wantsAuto)
                ? null
                : _runAiMatching,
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
                        : _wantsAuto
                        ? '자동 매칭을 신청해서 추천은 쉬고 있어요'
                        : '내 조건으로 바로 AI 룸메이트 추천받기',
                  ),
          ),
        ),
      ),
    );
  }
}

/// 대시보드의 내 프로필 펼침 카드. 학생 프로필 모달과 같은 조각(profile_widgets.dart)으로 그린다.
/// 접혀 있을 때는 프로필 머리만, 펼치면 생활패턴·요일별 첫 수업·생활습관·중요 순위까지 보인다.
class _MyProfileCard extends StatelessWidget {
  final RegisteredUserProfile profile;
  final String? stayText; // 분석 전이면 null ('GPS 자동 분석'으로 표시)
  final VoidCallback? onEdit;

  const _MyProfileCard({
    required this.profile,
    required this.stayText,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final me = profile.toRoommate();
    return FoldableCard(
      header: ProfileHeaderRow(
        name: profile.displayName,
        avatarRadius: 24,
        pills: [profile.dorm, profile.smoking == 'O' ? '흡연' : '비흡연'],
        trailing: IconButton(
          tooltip: '내 정보 수정',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, color: AppColors.blue),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('생활패턴'),
          const SizedBox(height: 10),
          PatternTiles(student: me, stayText: stayText ?? 'GPS 자동 분석'),
          const SizedBox(height: 10),
          WeekdayClassRow(
            classes: [
              for (final v in profile.dailyFirstClasses) firstClassLabel(v),
            ],
          ),
          const SizedBox(height: 16),
          const SectionTitle('생활습관'),
          const SizedBox(height: 10),
          HabitGrid(student: me),
          const SizedBox(height: 14),
          const Text(
            '중요하게 여기는 순서',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          PriorityChips(priorities: profile.rank3Priorities),
        ],
      ),
    );
  }
}
