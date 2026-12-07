// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 학생 모델(프로필, 매칭 방식, 신청 기간)을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 프로필 수정 화면을 가져온다
import 'package:dorm_mate/screens/student/profile_register/profile_register_screen.dart';
// 추천 결과 화면을 가져온다
import 'package:dorm_mate/screens/student/result_screen.dart';
// 신청 현황 화면을 가져온다
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
// AI 추천 서비스를 가져온다
import 'package:dorm_mate/services/ai_matching_service.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 프로필 조각을 가져온다
import 'package:dorm_mate/ui/profile_widgets.dart';
// 표기 함수를 가져온다
import 'package:dorm_mate/models/profile_constants.dart';

/// 3. 등록 완료 학생 사용자가 바로 만나는 AI 룸메이트 추천 홈 화면
class RecommendationDashboardScreen extends StatefulWidget {
  // 내 프로필
  final RegisteredUserProfile user;
  // 프로필을 고쳤을 때 알림
  final ValueChanged<RegisteredUserProfile> onProfileUpdated;
  // 로그아웃 처리
  final Future<void> Function() onSignedOut;

  /// 신청 현황·쪽지함에서 돌아왔을 때 (그 사이 룸메이트가 확정됐을 수 있음)
  final Future<void> Function() onReturnFromStatus;

  // 생성자
  const RecommendationDashboardScreen({
    // 위젯 키
    super.key,
    // 프로필
    required this.user,
    // 수정 알림
    required this.onProfileUpdated,
    // 로그아웃
    required this.onSignedOut,
    // 돌아왔을 때
    required this.onReturnFromStatus,
  });

  // 상태 객체를 만든다
  @override
  State<RecommendationDashboardScreen> createState() =>
      // 상태
      _RecommendationDashboardScreenState();
}

// 대시보드 상태
class _RecommendationDashboardScreenState
    extends State<RecommendationDashboardScreen> {
  // AI 추천 중인지
  bool _loading = false;
  // 오류 문구
  String? _error;

  // 신청 기간
  ApplicationPeriod? _period; // 신청 기간 (불러오기 전에는 null)
  // 매칭 방식 (기본: 자동)
  String _preference = MatchingPreference.auto;
  // 매칭 방식 저장 중인지
  bool _savingPreference = false;
  // 배지 숫자
  int _actionCount = 0; // 쪽지 아이콘 배지: 내가 처리해야 할 신청·확정 요청 수

  // 신청 기간이 끝났는지
  bool get _applicationClosed => _period != null && !_period!.isOpen;

  // 화면이 처음 만들어질 때
  @override
  void initState() {
    // 부모 처리
    super.initState();
    // 기간·매칭 방식·배지 읽기
    _loadMatchingStatus();
  }

  // 신청 기간, 매칭 방식, 배지 숫자를 읽는다
  Future<void> _loadMatchingStatus() async {
    // 시도
    try {
      // 신청 기간
      final period = await UserStorageService.getApplicationPeriod();
      // 매칭 방식
      final preference = await UserStorageService.getMatchingPreference();
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 반영
      setState(() {
        // 기간
        _period = period;
        // 방식
        _preference = preference;
      });
      // 배지 숫자
      await _loadActionCount();
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 오류 표시
      setState(() => _error = friendlyError(e));
    }
  }

  // 배지 숫자만 못 불러온 것은 화면에 오류로 보여줄 정도가 아니라서 로그만 남긴다
  Future<void> _loadActionCount() async {
    // 시도
    try {
      // 처리할 신청 수
      final count = await UserStorageService.countActionNeeded();
      // 반영
      if (mounted) setState(() => _actionCount = count);
      // 실패하면
    } catch (e) {
      // 로그만
      debugPrint('처리할 신청 수 불러오기 실패: $e');
    }
  }

  // 매칭 방식 바꾸기
  Future<void> _changePreference(String preference) async {
    // 저장 중이거나 같은 값이면 무시
    if (_savingPreference || preference == _preference) return;
    // 저장 중 표시
    setState(() => _savingPreference = true);
    // 시도
    try {
      // 저장
      await UserStorageService.setMatchingPreference(preference);
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 반영
      setState(() => _preference = preference);
      // 안내
      showAppSnack(
        // 화면
        context,
        // 바꾼 방식에 맞는 문구
        preference == MatchingPreference.auto
            ? '자동 매칭으로 바꿨어요.'
            : '직접 선택으로 바꿨어요.',
      );
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 안내
      showAppSnack(context, friendlyError(e));
      // 다시 읽기
      await _loadMatchingStatus(); // 마감 등으로 실패했으면 최신 상태로 다시 표시
      // 성공이든 실패든
    } finally {
      // 저장 중 해제
      if (mounted) setState(() => _savingPreference = false);
    }
  }

  // 프로필 수정 화면 열기
  Future<void> _editProfile() async {
    // 수정 화면을 열고 결과를 기다린다
    final updated = await Navigator.of(context).push<RegisteredUserProfile>(
      // 화면 전환
      MaterialPageRoute(
        // 지금 프로필을 채운 수정 화면
        builder: (_) => ProfileRegisterScreen(initialProfile: widget.user),
      ),
    );
    // 저장했으면 알린다
    if (updated != null) widget.onProfileUpdated(updated);
  }

  // 신청 현황 화면 열기
  Future<void> _openStatus() async {
    // 현황 화면을 열고 돌아올 때까지 기다린다
    await Navigator.of(context)
        // 화면 전환
        .push(MaterialPageRoute(builder: (_) => const RoommateStatusScreen()));
    // 그 사이 확정됐으면 EntryGate가 매칭 완료 화면으로 바꿔 준다
    await widget.onReturnFromStatus();
    // 다시 읽기
    if (mounted) await _loadMatchingStatus();
  }

  // AI 추천 받기
  Future<void> _runAiMatching() async {
    // 내 프로필
    final u = widget.user;
    // 시작 표시
    setState(() {
      // 진행 중
      _loading = true;
      // 오류 지우기
      _error = null;
    });

    // 시도
    try {
      // AI TOP5 추천
      final response = await AiMatchingService.findTop5Matches(u);

      // 화면이 닫혔으면 끝
      if (!mounted) return;

      // 추천이 하나도 없으면
      if (response.recommendations.isEmpty) {
        // 안내
        setState(() {
          // 문구
          _error = '아직 조건이 같은 학생이 없어요.';
        });
        // 끝
        return;
      }

      // 결과 화면으로
      await Navigator.of(context).push(
        // 화면 전환
        MaterialPageRoute(
          // 결과 화면
          builder: (_) => ResultScreen(response: response, me: u),
        ),
      );
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 오류 표시
      setState(() => _error = friendlyError(e));
      // 상태 다시 읽기 (마감 등)
      await _loadMatchingStatus();
      // 성공이든 실패든
    } finally {
      // 진행 중 해제
      if (mounted) setState(() => _loading = false);
    }
  }

  // 매칭 방식 선택 + 신청 마감일 패널
  Widget _buildMatchingStatusPanel() {
    // 신청 기간
    final period = _period;
    // 'D-3' 같은 글자
    final dDay = period?.dDayText ?? '';
    // 흰 카드
    return WhitePanel(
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
                  '매칭 방식',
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
              // D-day가 있으면
              if (dDay.isNotEmpty)
                // 배지
                Container(
                  // 안쪽 여백
                  padding: const EdgeInsets.symmetric(
                    // 좌우 9
                    horizontal: 9,
                    // 위아래 4
                    vertical: 4,
                  ),
                  // 꾸미기
                  decoration: BoxDecoration(
                    // 마감이면 노랑, 아니면 연한 파랑
                    color: _applicationClosed
                        ? AppColors.warning
                        : AppColors.lightBlue,
                    // 둥근 모서리
                    borderRadius: BorderRadius.circular(8),
                  ),
                  // 글자
                  child: Text(
                    // D-day
                    dDay,
                    // 글자 모양
                    style: TextStyle(
                      // 크기 12
                      fontSize: 12,
                      // 아주 굵게
                      fontWeight: FontWeight.w800,
                      // 마감이면 주황, 아니면 파랑
                      color: _applicationClosed
                          ? AppColors.caution
                          : AppColors.blue,
                    ),
                  ),
                ),
            ],
          ),
          // 간격
          const SizedBox(height: 4),
          // 마감일 줄
          Text(
            // 불러오는 중이면 안내, 아니면 마감일
            period == null
                ? '신청 기간을 불러오는 중...'
                : '신청 마감 ${period.deadlineText}',
            // 크기 13, 회색
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          // 간격
          const SizedBox(height: 12),
          // 마감이면
          if (_applicationClosed)
            // 노란 안내
            const WarningBanner(
              // 글자
              '신청 기간이 끝났어요. 남은 학생은 AI로 배정돼요.',
              // 줄 간격
              lineHeight: 1.45,
            )
          // 아니면 선택지
          else ...[
            // 두 가지 선택
            ChoiceTiles<String>(
              // 세로로 꽉 차게
              fullWidth: true,
              // 지금 값
              value: _preference,
              // 선택지
              options: const {
                // 자동
                MatchingPreference.auto: '알아서 매칭해 주세요',
                // 직접
                MatchingPreference.choose: '추천 보고 직접 고를게요',
              },
              // 고르면
              onChanged: (v) {
                // 추천 중이 아니고 기간을 읽었으면 바꾼다
                if (!_loading && period != null) _changePreference(v);
              },
            ),
            // 간격
            const SizedBox(height: 8),
            // 설명
            Text(
              // 방식에 맞는 설명
              _preference == MatchingPreference.auto
                  ? '마감 후 AI로 배정해 드려요.'
                  : '마감까지 못 정하면 자동 배정돼요.',
              // 크기 13, 회색
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// '알아서 매칭해 주세요'를 고른 상태 (직접 추천받기 버튼을 막는다)
  bool get _wantsAuto => _preference == MatchingPreference.auto;

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 내 프로필
    final u = widget.user;

    // 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(
        // 제목 간격
        titleSpacing: 8,
        // Dorm Mate 제목
        title: const AppBrandTitle(),
        // 오른쪽 버튼
        actions: [
          // 로그아웃 버튼
          TextButton(
            // 추천 중이면 비활성
            onPressed: _loading ? null : widget.onSignedOut,
            // 글자
            child: const Text(
              // '로그아웃'
              '로그아웃',
              // 글자 모양
              style: TextStyle(
                // 회색
                color: AppColors.muted,
                // 조금 굵게
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // 오른쪽 여백
          const SizedBox(width: 8),
        ],
      ),
      // 스크롤 본문
      body: SingleChildScrollView(
        // 여백
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        // 세로 배치
        child: Column(
          // 가로 꽉
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // 내용
          children: [
            // 인사말 오른쪽 끝에 쪽지함(신청 현황) 버튼
            Row(
              // 내용
              children: [
                // 남는 너비
                Expanded(
                  // 인사말
                  child: Column(
                    // 왼쪽 정렬
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // 내용
                    children: [
                      // 인사
                      const Text(
                        // 글자
                        '안녕하세요 👋',
                        // 크기 14, 회색
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                      ),
                      // 간격
                      const SizedBox(height: 2),
                      // 닉네임
                      Text(
                        // '닉네임님'
                        '${u.displayName}님',
                        // 글자 모양
                        style: const TextStyle(
                          // 크기 22
                          fontSize: 22,
                          // 아주 굵게
                          fontWeight: FontWeight.w800,
                          // 기본 글자색
                          color: AppColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                // 쪽지함 버튼
                IconButton(
                  // 길게 누르면 보이는 설명
                  tooltip: '신청 현황 · 쪽지함',
                  // 추천 중이면 비활성
                  onPressed: _loading ? null : _openStatus,
                  // 빨간 숫자 배지가 붙은 아이콘
                  icon: Badge(
                    // 0보다 크면 보인다
                    isLabelVisible: _actionCount > 0,
                    // 숫자
                    label: Text('$_actionCount'),
                    // 빨강
                    backgroundColor: AppColors.danger,
                    // 편지 아이콘
                    child: const Icon(
                      // 아이콘
                      Icons.mail_outline_rounded,
                      // 파랑
                      color: AppColors.blue,
                    ),
                  ),
                ),
              ],
            ),
            // 간격
            const SizedBox(height: 14),
            // 오류가 있으면
            if (_error != null) ...[
              // 노란 안내
              WarningBanner(_error!),
              // 간격
              const SizedBox(height: 14),
            ],
            // 매칭 방식 패널
            _buildMatchingStatusPanel(),
            // 간격
            const SizedBox(height: 14),
            // 내 프로필: 접혀 있을 때는 머리만, 누르면 생활패턴·생활습관까지 펼쳐진다
            _MyProfileCard(profile: u, onEdit: _loading ? null : _editProfile),
          ],
        ),
      ),
      // 아래 고정 버튼 영역
      bottomNavigationBar: Container(
        // 여백
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        // 꾸미기
        decoration: const BoxDecoration(
          // 흰 바탕
          color: Colors.white,
          // 위쪽 선
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        // 기기 아래 영역 피하기
        child: SafeArea(
          // 위쪽은 신경 안 씀
          top: false,
          // AI 추천 버튼
          child: FilledButton(
            // 버튼 모양
            style: FilledButton.styleFrom(
              // 높이 54
              minimumSize: const Size.fromHeight(54),
              // 둥근 모서리
              shape: RoundedRectangleBorder(
                // 14
                borderRadius: BorderRadius.circular(14),
              ),
              // 글자 모양
              textStyle: const TextStyle(
                // 크기 16
                fontSize: 16,
                // 굵게
                fontWeight: FontWeight.w700,
              ),
            ),
            // 추천 중·마감·자동 희망이면 비활성
            onPressed: (_loading || _applicationClosed || _wantsAuto)
                ? null
                : _runAiMatching,
            // 추천 중이면 빙글이 + 안내, 아니면 상태 글자
            child: _loading
                ? const Row(
                    // 가운데 정렬
                    mainAxisAlignment: MainAxisAlignment.center,
                    // 내용
                    children: [
                      // 빙글이 크기
                      SizedBox(
                        // 너비
                        width: 18,
                        // 높이
                        height: 18,
                        // 빙글이
                        child: CircularProgressIndicator(
                          // 선 두께
                          strokeWidth: 2.2,
                          // 흰색
                          color: Colors.white,
                        ),
                      ),
                      // 간격
                      SizedBox(width: 10),
                      // 줄어들 수 있게
                      Flexible(
                        // 안내 글자
                        child: Text(
                          // 글자
                          'AI가 룸메이트를 분석하고 있어요...',
                          // 한 줄
                          maxLines: 1,
                          // 넘치면 ...
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                // 상태 글자
                : Text(
                    // 마감 / 자동 희망 / 기본
                    _applicationClosed
                        ? '신청 기간이 끝났어요'
                        : _wantsAuto
                        ? '자동 매칭 신청 중이에요'
                        : 'AI 룸메이트 추천받기',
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
  // 내 프로필
  final RegisteredUserProfile profile;
  // 수정 버튼 처리 (null이면 비활성)
  final VoidCallback? onEdit;

  // 생성자
  const _MyProfileCard({required this.profile, required this.onEdit});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 표시용 Roommate로 바꾼다
    final me = profile.toRoommate();
    // 접을 수 있는 카드
    return FoldableCard(
      // 머리: 아바타·닉네임·알약·수정 버튼
      header: ProfileHeaderRow(
        // 닉네임
        name: profile.displayName,
        // 아바타 크기
        avatarRadius: 24,
        // 동, 흡연 여부
        pills: [profile.dorm, profile.smoking == 'O' ? '흡연' : '비흡연'],
        // 오른쪽 수정 버튼
        trailing: IconButton(
          // 설명
          tooltip: '내 정보 수정',
          // 누르면 수정
          onPressed: onEdit,
          // 연필 아이콘
          icon: const Icon(Icons.edit_outlined, color: AppColors.blue),
        ),
      ),
      // 펼쳤을 때 내용
      child: Column(
        // 왼쪽 정렬
        crossAxisAlignment: CrossAxisAlignment.start,
        // 내용
        children: [
          // 소제목
          const SectionTitle('생활패턴'),
          // 간격
          const SizedBox(height: 10),
          // 취침·기상·체류 타일 (체류는 GPS 자동 분석)
          PatternTiles(student: me, stayText: 'GPS 자동 분석'),
          // 간격
          const SizedBox(height: 10),
          // 요일별 첫 수업
          WeekdayClassRow(
            // 요일별 값
            classes: [
              // 표시 글자로 바꿔서
              for (final v in profile.dailyFirstClasses) firstClassLabel(v),
            ],
          ),
          // 간격
          const SizedBox(height: 16),
          // 소제목
          const SectionTitle('생활습관'),
          // 간격
          const SizedBox(height: 10),
          // 습관 6가지
          HabitGrid(student: me),
          // 간격
          const SizedBox(height: 14),
          // 안내
          const Text(
            // 글자
            '중요하게 여기는 순서',
            // 크기 13, 회색
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          // 간격
          const SizedBox(height: 8),
          // 중요 순위 칩
          PriorityChips(priorities: profile.rank3Priorities),
        ],
      ),
    );
  }
}
