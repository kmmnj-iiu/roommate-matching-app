// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 매칭 결과 화면을 가져온다
import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
// 선생님 매칭 서비스를 가져온다
import 'package:dorm_mate/services/teacher_matching_service.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 대시보드 조각 위젯들을 가져온다
import 'package:dorm_mate/screens/teacher/teacher_dashboard_widgets.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 선생님용 모델을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';

/// 생활관 관리자 대시보드: 남은 학생 현황 → AI 최적 매칭 실행
class TeacherDashboardPage extends StatefulWidget {
  /// 테스트용: 주어지면 Firebase에서 불러오지 않고 이 현황을 바로 보여준다
  @visibleForTesting
  final TeacherOverview? initialOverview;

  // 생성자
  const TeacherDashboardPage({super.key, this.initialOverview});

  // 상태 객체를 만든다
  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

// 대시보드 상태
class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  // 불러온 현황
  TeacherOverview? _overview;

  /// AI 매칭을 돌릴 그룹 (groupKey). 불러올 때마다 모든 그룹이 선택된 상태로 시작한다
  Set<String> _selectedGroups = {};
  // 불러오는 중인지
  bool _loading = true;
  // AI 매칭 중인지
  bool _matching = false;
  // 진행 상황 글자
  String? _progress;
  // 불러오기 오류
  String? _error;

  // 처음 만들어질 때
  @override
  void initState() {
    // 부모 초기화
    super.initState();
    // 테스트용 현황
    final preset = widget.initialOverview;
    // 없으면
    if (preset == null) {
      // 서버에서 불러온다
      _load();
      // 있으면
    } else {
      // 그 현황을 쓰고
      _overview = preset;
      // 모든 그룹 선택
      _selectedGroups = preset.groups.keys.toSet();
      // 로딩 끝
      _loading = false;
    }
  }

  // 현황 불러오기
  Future<void> _load() async {
    // 로딩 시작
    setState(() {
      // 로딩 중
      _loading = true;
      // 오류 지우기
      _error = null;
    });
    // 시도
    try {
      // 서버에서 현황 읽기
      final overview = await TeacherMatchingService.loadOverview();
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 현황 반영
      setState(() {
        // 현황
        _overview = overview;
        // 모든 그룹 선택
        _selectedGroups = overview.groups.keys.toSet();
        // 로딩 끝
        _loading = false;
      });
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 오류 표시
      setState(() {
        // 오류 문구
        _error = friendlyError(e);
        // 로딩 끝
        _loading = false;
      });
    }
  }

  // AI 최적 매칭 실행
  Future<void> _runMatching() async {
    // 현황
    final overview = _overview;
    // 없으면 멈춘다
    if (overview == null) return;
    // 선택한 그룹의 학생들
    final targets = _selectedStudents;
    // 2명 미만이면 짝을 만들 수 없다
    if (targets.length < 2) return;

    // AI 분석이 실패하면 사용자가 '다시 시도'를 고르는 동안 반복한다
    while (mounted) {
      // 매칭 결과
      final TeacherMatchResult result;
      // 매칭 중 표시
      setState(() {
        // 매칭 중
        _matching = true;
        // 첫 진행 문구
        _progress = '매칭 준비 중...';
      });
      // 시도
      try {
        // AI 점수 + 최적 짝 찾기
        result = await TeacherMatchingService.generateMatches(
          // 대상 학생
          targets,
          // 진행 상황을 받으면
          onProgress: (msg) {
            // 화면에 표시
            if (mounted) setState(() => _progress = msg);
          },
        );
        // 실패하면
      } catch (e) {
        // 화면이 닫혔으면 멈춘다
        if (!mounted) return;
        // 매칭 중 표시 끄기
        _stopMatching();
        // 점수는 AI로만 매기므로, 실패하면 결과를 만들지 않고 다시 시도할지 묻는다
        final retry = await _askRetry(e);
        // 다시 시도면 반복
        if (retry) continue;
        // 아니면 끝
        return;
      }

      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 매칭 중 표시 끄기
      _stopMatching();
      // 결과 화면으로 가서 확정했는지 받아 온다
      final confirmed = await Navigator.of(context).push<bool>(
        // 결과 화면
        MaterialPageRoute(builder: (_) => TeacherResultPage(result: result)),
      );
      // 확정했으면 현황을 다시 불러온다
      if (confirmed == true) await _load();
      // 끝
      return;
    }
  }

  /// 선택한 그룹의 학생만 (AI 매칭 대상)
  List<TeacherStudent> get _selectedStudents => [
    // 그룹마다
    for (final e in (_overview?.groups ?? const {}).entries)
      // 선택된 그룹이면 그 학생들을 펼쳐 넣는다
      if (_selectedGroups.contains(e.key)) ...e.value,
  ];

  // 그룹 체크 켜기/끄기
  void _toggleGroup(String key, bool on) {
    // 매칭 중에는 못 바꾼다
    if (_matching) return;
    // 켜면 추가, 끄면 제거
    setState(() => on ? _selectedGroups.add(key) : _selectedGroups.remove(key));
  }

  // 매칭 중 표시 끄기
  void _stopMatching() {
    // 상태 바꾸기
    setState(() {
      // 매칭 끝
      _matching = false;
      // 진행 문구 지우기
      _progress = null;
    });
  }

  // 다시 시도할지 묻는 창
  Future<bool> _askRetry(Object e) async {
    // 창을 띄우고 결과를 기다린다
    final retry = await showDialog<bool>(
      // 화면
      context: context,
      // 창 모양
      builder: (ctx) => AlertDialog(
        // 제목
        title: const Text(
          // 글자
          'AI 분석에 실패했어요',
          // 굵게
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        // 오류 설명
        content: Text(friendlyError(e), style: const TextStyle(height: 1.45)),
        // 버튼들
        actions: [
          // 닫기
          TextButton(
            // false
            onPressed: () => Navigator.pop(ctx, false),
            // 글자
            child: const Text('닫기'),
          ),
          // 다시 시도
          FilledButton(
            // true
            onPressed: () => Navigator.pop(ctx, true),
            // 글자
            child: const Text('다시 시도'),
          ),
        ],
      ),
    );
    // '다시 시도'를 눌렀는지
    return retry == true;
  }

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 로그아웃 버튼 대신 뒤로 가기(첫 화면으로)가 곧 로그아웃이다.
    // 다시 들어오려면 관리자 코드를 또 입력해야 하므로 익명 세션도 여기서 끝낸다
    return PopScope(
      // 매칭 중이 아니면 뒤로 갈 수 있다
      canPop: !_matching, // AI 매칭 중에는 나가지 않는다
      // 뒤로 갔으면
      onPopInvokedWithResult: (didPop, _) {
        // 실제로 나갔으면 익명 로그아웃
        if (didPop) TeacherMatchingService.signOutTeacher();
      },
      // 화면 틀
      child: Scaffold(
        // 위쪽 바
        appBar: AppBar(titleSpacing: 8, title: const AppBrandTitle()),
        // 로딩이면 로딩 원
        body: _loading
            ? const Center(
                // 파란 로딩 원
                child: CircularProgressIndicator(color: AppColors.blue),
              )
            // 오류면 오류 화면
            : _error != null
            ? _buildError()
            // 아니면 본문
            : _buildBody(_overview!),
        // 현황이 있을 때만 아래 버튼 바
        bottomNavigationBar: _overview == null ? null : _buildBottomBar(),
      ),
    );
  }

  // 불러오기 실패 화면
  Widget _buildError() => ErrorStateView(
    // 제목
    title: '학생 정보를 불러오지 못했어요.',
    // 오류 설명
    message: _error!,
    // 다시 시도
    onRetry: _load,
  );

  // 본문
  Widget _buildBody(TeacherOverview o) {
    // 그룹별 학생
    final groups = o.groups;
    // 당겨서 새로 고침
    return RefreshIndicator(
      // 당기면 다시 불러오기
      onRefresh: _load,
      // 스크롤 목록
      child: ListView(
        // 내용이 짧아도 당길 수 있게
        physics: const AlwaysScrollableScrollPhysics(),
        // 여백
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        // 내용
        children: [
          // 인사
          const Text(
            // 글자
            '안녕하세요, 관리자님!',
            // 화면 제목 글자 모양
            style: TextStyle(
              // 크기 22
              fontSize: 22,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
            ),
          ),
          // 간격
          const SizedBox(height: 14),
          // 진행률 패널
          TeacherProgressPanel(overview: o),
          // 간격
          const SizedBox(height: 14),
          // 신청 기간 패널
          TeacherPeriodPanel(overview: o),
          // 간격
          const SizedBox(height: 22),
          // 소제목 줄
          Row(
            // 내용
            children: [
              // 큰 글씨에서는 배지가 제목 아래로 내려간다
              Expanded(
                // 넘치면 다음 줄로
                child: Wrap(
                  // 가로 간격
                  spacing: 8,
                  // 줄 간격
                  runSpacing: 4,
                  // 세로 가운데
                  crossAxisAlignment: WrapCrossAlignment.center,
                  // 내용
                  children: [
                    // 소제목
                    const Text(
                      // 글자
                      '배정 대상 학생',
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
                    // 선택 그룹 수 배지
                    TeacherChip(
                      // '선택 수/전체 수개 그룹 선택'
                      text: '${_selectedGroups.length}/${groups.length}개 그룹 선택',
                      // 파란 글자
                      color: AppColors.blue,
                      // 연한 파랑 배경
                      background: AppColors.lightBlue,
                    ),
                  ],
                ),
              ),
              // 그룹이 있으면
              if (groups.isNotEmpty)
                // 전체 선택/해제 버튼
                TextButton(
                  // 매칭 중이면 비활성
                  onPressed: _matching
                      ? null
                      : () => setState(() {
                          // 모두 선택돼 있으면 모두 해제, 아니면 모두 선택
                          _selectedGroups =
                              _selectedGroups.length == groups.length
                              ? {}
                              : groups.keys.toSet();
                        }),
                  // 버튼 글자
                  child: Text(
                    // 지금 상태에 맞는 글자
                    _selectedGroups.length == groups.length ? '전체 해제' : '전체 선택',
                    // 굵게
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          // 간격
          const SizedBox(height: 12),
          // 배정 대상이 없으면
          if (o.unmatched.isEmpty)
            // 축하 카드
            const WhitePanel(
              // 가로 배치
              child: Row(
                // 내용
                children: [
                  // 축하 아이콘
                  Icon(Icons.celebration_outlined, color: AppColors.blue),
                  // 간격
                  SizedBox(width: 10),
                  // 남는 너비
                  Expanded(
                    // 글자
                    child: Text(
                      // 문구
                      '모든 학생의 룸메이트가 정해졌어요!',
                      // 글자 모양
                      style: TextStyle(
                        // 크기 14
                        fontSize: 14,
                        // 굵게
                        fontWeight: FontWeight.w700,
                        // 기본 글자색
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // 그룹마다
          for (final entry in groups.entries) ...[
            // 그룹 카드
            TeacherGroupCard(
              // 그룹 이름
              groupKey: entry.key,
              // 학생들
              members: entry.value,
              // 선택됐는지
              selected: _selectedGroups.contains(entry.key),
              // 매칭 중이면 체크 비활성, 아니면 토글
              onSelected: _matching ? null : (v) => _toggleGroup(entry.key, v),
            ),
            // 간격
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  // 아래 실행 버튼 바
  Widget _buildBottomBar() {
    // 선택된 학생 수
    final count = _selectedStudents.length;
    // 바 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      // 꾸미기
      decoration: const BoxDecoration(
        // 흰 배경
        color: Colors.white,
        // 위쪽 선
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      // 아래 홈 표시줄 피하기
      child: SafeArea(
        // 위쪽은 안 피함
        top: false,
        // 세로 배치
        child: Column(
          // 내용만큼만
          mainAxisSize: MainAxisSize.min,
          // 내용
          children: [
            // 진행 문구가 있으면
            if (_progress != null) ...[
              // 진행 문구
              Text(
                // 글자
                _progress!,
                // 크기 13, 회색
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              // 간격
              const SizedBox(height: 8),
            ],
            // 실행 버튼
            FilledButton.icon(
              // 버튼 모양
              style: FilledButton.styleFrom(
                // 높이 54
                minimumSize: const Size.fromHeight(54),
                // 둥근 모서리
                shape: RoundedRectangleBorder(
                  // 반지름 14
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
              // 매칭 중이거나 2명 미만이면 비활성
              onPressed: (_matching || count < 2) ? null : _runMatching,
              // 매칭 중이면 작은 로딩 원
              icon: _matching
                  ? const SizedBox(
                      // 너비
                      width: 18,
                      // 높이
                      height: 18,
                      // 흰 로딩 원
                      child: CircularProgressIndicator(
                        // 선 두께
                        strokeWidth: 2.2,
                        // 흰색
                        color: Colors.white,
                      ),
                    )
                  // 아니면 반짝 아이콘
                  : const Icon(Icons.auto_awesome),
              // 버튼 글자
              label: Text(
                // 매칭 중 문구 또는 실행 문구
                _matching ? 'AI가 최적 조합을 찾는 중...' : 'AI 최적 매칭 실행 ($count명)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 대시보드 조각
