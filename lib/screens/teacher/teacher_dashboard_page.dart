import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/screens/teacher/teacher_dashboard_widgets.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/models/teacher_models.dart';

/// 생활관 관리자 대시보드: 남은 학생 현황 → AI 최적 매칭 실행
class TeacherDashboardPage extends StatefulWidget {
  /// 테스트용: 주어지면 Firebase에서 불러오지 않고 이 현황을 바로 보여준다
  @visibleForTesting
  final TeacherOverview? initialOverview;

  const TeacherDashboardPage({super.key, this.initialOverview});

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  TeacherOverview? _overview;

  /// AI 매칭을 돌릴 그룹 (groupKey). 불러올 때마다 모든 그룹이 선택된 상태로 시작한다
  Set<String> _selectedGroups = {};
  bool _loading = true;
  bool _matching = false;
  String? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    final preset = widget.initialOverview;
    if (preset == null) {
      _load();
    } else {
      _overview = preset;
      _selectedGroups = preset.groups.keys.toSet();
      _loading = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final overview = await TeacherMatchingService.loadOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _selectedGroups = overview.groups.keys.toSet();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _runMatching() async {
    final overview = _overview;
    if (overview == null) return;
    final targets = _selectedStudents;
    if (targets.length < 2) return;

    // AI 분석이 실패하면 사용자가 '다시 시도'를 고르는 동안 반복한다
    while (mounted) {
      final TeacherMatchResult result;
      setState(() {
        _matching = true;
        _progress = '매칭 준비 중...';
      });
      try {
        result = await TeacherMatchingService.generateMatches(
          targets,
          onProgress: (msg) {
            if (mounted) setState(() => _progress = msg);
          },
        );
      } catch (e) {
        if (!mounted) return;
        _stopMatching();
        // 점수는 AI로만 매기므로, 실패하면 결과를 만들지 않고 다시 시도할지 묻는다
        final retry = await _askRetry(e);
        if (retry) continue;
        return;
      }

      if (!mounted) return;
      _stopMatching();
      final confirmed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => TeacherResultPage(result: result)),
      );
      if (confirmed == true) await _load();
      return;
    }
  }

  /// 선택한 그룹의 학생만 (AI 매칭 대상)
  List<TeacherStudent> get _selectedStudents => [
    for (final e in (_overview?.groups ?? const {}).entries)
      if (_selectedGroups.contains(e.key)) ...e.value,
  ];

  void _toggleGroup(String key, bool on) {
    if (_matching) return;
    setState(() => on ? _selectedGroups.add(key) : _selectedGroups.remove(key));
  }

  void _stopMatching() {
    setState(() {
      _matching = false;
      _progress = null;
    });
  }

  Future<bool> _askRetry(Object e) async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'AI 분석에 실패했어요',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(friendlyError(e), style: const TextStyle(height: 1.45)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('다시 시도'),
          ),
        ],
      ),
    );
    return retry == true;
  }

  @override
  Widget build(BuildContext context) {
    // 로그아웃 버튼 대신 뒤로 가기(첫 화면으로)가 곧 로그아웃이다.
    // 다시 들어오려면 관리자 코드를 또 입력해야 하므로 익명 세션도 여기서 끝낸다
    return PopScope(
      canPop: !_matching, // AI 매칭 중에는 나가지 않는다
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) TeacherMatchingService.signOutTeacher();
      },
      child: Scaffold(
        appBar: AppBar(titleSpacing: 8, title: const AppBrandTitle()),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.blue),
              )
            : _error != null
            ? _buildError()
            : _buildBody(_overview!),
        bottomNavigationBar: _overview == null ? null : _buildBottomBar(),
      ),
    );
  }

  Widget _buildError() => ErrorStateView(
    title: '학생 정보를 불러오지 못했어요.',
    message: _error!,
    onRetry: _load,
  );

  Widget _buildBody(TeacherOverview o) {
    final groups = o.groups;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const Text(
            '안녕하세요, 관리자님!',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 14),
          TeacherProgressPanel(overview: o),
          const SizedBox(height: 14),
          TeacherPeriodPanel(overview: o),
          const SizedBox(height: 22),
          Row(
            children: [
              // 큰 글씨에서는 배지가 제목 아래로 내려간다
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      '배정 대상 학생',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                    TeacherChip(
                      text: '${_selectedGroups.length}/${groups.length}개 그룹 선택',
                      color: AppColors.blue,
                      background: AppColors.lightBlue,
                    ),
                  ],
                ),
              ),
              if (groups.isNotEmpty)
                TextButton(
                  onPressed: _matching
                      ? null
                      : () => setState(() {
                          _selectedGroups =
                              _selectedGroups.length == groups.length
                              ? {}
                              : groups.keys.toSet();
                        }),
                  child: Text(
                    _selectedGroups.length == groups.length ? '전체 해제' : '전체 선택',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (o.unmatched.isEmpty)
            const WhitePanel(
              child: Row(
                children: [
                  Icon(Icons.celebration_outlined, color: AppColors.blue),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '모든 학생의 룸메이트가 정해졌어요!',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (final entry in groups.entries) ...[
            TeacherGroupCard(
              groupKey: entry.key,
              members: entry.value,
              selected: _selectedGroups.contains(entry.key),
              onSelected: _matching ? null : (v) => _toggleGroup(entry.key, v),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final count = _selectedStudents.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_progress != null) ...[
              Text(
                _progress!,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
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
              onPressed: (_matching || count < 2) ? null : _runMatching,
              icon: _matching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(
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
