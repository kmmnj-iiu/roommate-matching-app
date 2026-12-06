import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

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
        _error = TeacherMatchingService.friendlyError(e);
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
        content: Text(
          '${TeacherMatchingService.friendlyError(e)}\n\n'
          '매칭 점수는 AI로만 계산하기 때문에, AI 분석이 끝나야 결과를 볼 수 있어요.',
          style: const TextStyle(height: 1.45),
        ),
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

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '학생 정보를 불러오지 못했어요.',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }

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
          _ProgressPanel(overview: o),
          const SizedBox(height: 14),
          _PeriodPanel(overview: o),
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
                    _Chip(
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
            _GroupCard(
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
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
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

/// 배정 현황: 확정 비율 막대 + 등록·확정·배정 대상 타일
class _ProgressPanel extends StatelessWidget {
  final TeacherOverview overview;

  const _ProgressPanel({required this.overview});

  @override
  Widget build(BuildContext context) {
    final o = overview;
    final ratio = o.totalCount == 0 ? 0.0 : o.matchedCount / o.totalCount;
    return WhitePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: AppColors.blue),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '룸메이트 배정 현황',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.lightBlue,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatBox(
                icon: Icons.person_outline_rounded,
                label: '등록 학생',
                value: '${o.totalCount}명',
                color: AppColors.text,
              ),
              const SizedBox(width: 8),
              _StatBox(
                icon: Icons.favorite_border_rounded,
                label: '확정 완료',
                value: '${o.matchedCount}명',
                color: AppColors.blue,
              ),
              const SizedBox(width: 8),
              _StatBox(
                icon: Icons.hourglass_empty_rounded,
                label: '배정 대상',
                value: '${o.unmatched.length}명',
                color: AppColors.caution,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 신청 기간: 진행 중/마감 배지, 마감 시각, 배정 대상 구성
class _PeriodPanel extends StatelessWidget {
  final TeacherOverview overview;

  const _PeriodPanel({required this.overview});

  @override
  Widget build(BuildContext context) {
    final o = overview;
    final open = o.period.isOpen;
    return WhitePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note_outlined, color: AppColors.blue),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '신청 기간',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              _Chip(
                text: open ? '진행 중' : '마감',
                color: open ? AppColors.blue : AppColors.caution,
                background: open ? AppColors.lightBlue : AppColors.cautionLight,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '마감 ${o.period.deadlineText}',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InfoPill(text: '자동 매칭 희망 ${o.autoCount}명'),
              InfoPill(text: '미신청 ${o.notAppliedCount}명'),
            ],
          ),
        ],
      ),
    );
  }
}

/// 작은 색 배지
class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;

  const _Chip({
    required this.text,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// 그룹 하나: 접혀 있을 때는 그룹 이름과 인원, 펼치면 학생 목록
class _GroupCard extends StatelessWidget {
  final String groupKey;
  final List<TeacherStudent> members;
  final bool selected; // AI 매칭에 넣을지
  final ValueChanged<bool>? onSelected;

  const _GroupCard({
    required this.groupKey,
    required this.members,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final auto = members.where((s) => s.wantsAuto).length;
    return FoldableCard(
      icon: Icons.apartment_rounded,
      title: groupKey,
      // 체크한 그룹만 AI 최적 매칭에 넣는다
      trailing: Checkbox(
        value: selected,
        activeColor: AppColors.blue,
        onChanged: onSelected == null ? null : (v) => onSelected!(v ?? false),
      ),
      summary:
          '${members.length}명 · 자동 희망 $auto명'
          '${members.length.isOdd ? ' · 홀수라 1명은 다른 그룹과 맞춰요' : ''}',
      child: Column(
        children: [
          for (final (i, s) in members.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            _StudentRow(student: s),
          ],
        ],
      ),
    );
  }
}

/// 학생 한 줄: 이름 첫 글자 · 이름 · 학번 · 생활 요약 · 매칭 방식
class _StudentRow extends StatelessWidget {
  final TeacherStudent student;

  const _StudentRow({required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.lightBlue,
            child: Text(
              s.name.isNotEmpty ? s.name[0] : '?',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.blue,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: s.name,
                    children: [
                      TextSpan(
                        text: '  ${s.id}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profileSummary(s.profile),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _Chip(
            text: s.wantsAuto ? '자동 희망' : '미신청',
            color: s.wantsAuto ? AppColors.blue : AppColors.muted,
            background: s.wantsAuto
                ? AppColors.lightBlue
                : AppColors.background,
          ),
        ],
      ),
    );
  }
}
