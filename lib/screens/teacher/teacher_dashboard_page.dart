import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 생활관 관리자 대시보드: 남은 학생 현황 → AI 최적 매칭 실행
class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key});

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  TeacherOverview? _overview;
  bool _loading = true;
  bool _matching = false;
  String? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
    if (overview == null || overview.unmatched.length < 2) return;

    if (overview.period.isOpen) {
      final goOn = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(
            '아직 신청 기간이에요',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            '신청 마감(${overview.period.deadlineText}) 전이라 학생들이 아직 직접 룸메이트를 고르는 중일 수 있어요.\n\n'
            '지금 매칭 결과를 미리 볼까요? (확정하기 전까지는 저장되지 않아요)',
            style: const TextStyle(height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('미리 보기'),
            ),
          ],
        ),
      );
      if (goOn != true) return;
    }

    // AI 분석이 실패하면 사용자가 '다시 시도'를 고르는 동안 반복한다
    // (예전에는 이 함수가 자기 자신을 다시 불러서, 미리 보기 확인 창도 매번 다시 떴다)
    while (mounted) {
      final TeacherMatchResult result;
      setState(() {
        _matching = true;
        _progress = '매칭 준비 중...';
      });
      try {
        result = await TeacherMatchingService.generateMatches(
          overview.unmatched,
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
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('다시 시도'),
          ),
        ],
      ),
    );
    return retry == true;
  }

  Future<void> _signOut() async {
    await TeacherMatchingService.signOutTeacher();
    if (!mounted) return;
    // 첫 화면(역할 선택)으로 돌아간다
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _clearSampleMatches() async {
    final int count;
    try {
      count = await TeacherMatchingService.clearSampleMatches();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(TeacherMatchingService.friendlyError(e))),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('샘플 학생 배정 기록 $count건을 지웠어요.')));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: const Text(
          '생활관 관리자',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        actions: [
          IconButton(
            tooltip: '새로고침',
            onPressed: (_loading || _matching) ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton(
            onPressed: _matching ? null : _signOut,
            child: const Text(
              '로그아웃',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.blue),
            )
          : _error != null
          ? _buildError()
          : _buildBody(_overview!),
      bottomNavigationBar: _overview == null ? null : _buildBottomBar(),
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
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Row(
            children: [
              _statTile('등록 학생', '${o.totalCount}명', AppColors.text),
              const SizedBox(width: 10),
              _statTile('확정 완료', '${o.matchedCount}명', AppColors.blue),
              const SizedBox(width: 10),
              _statTile(
                '배정 대상',
                '${o.unmatched.length}명',
                const Color(0xFFF57C00),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WhitePanel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '신청 기간',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      o.period.isOpen ? '진행 중' : '마감',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: o.period.isOpen
                            ? AppColors.blue
                            : const Color(0xFFF57C00),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '마감: ${o.period.deadlineText}  ·  배정 대상 중 자동 매칭 희망 ${o.autoCount}명, 미신청 ${o.notAppliedCount}명',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.muted,
                  ),
                ),
                if (o.period.isOpen) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '마감 후에 실행하는 것을 권장해요. 마감일은 Firebase 콘솔의 settings/application에서 바꿀 수 있어요.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFF57C00),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (UserStorageService.useSeedData) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              decoration: BoxDecoration(
                color: AppColors.warning,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '테스트 모드: 샘플 학생 60명(101동)이 배정 대상에 포함돼요.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _matching ? null : _clearSampleMatches,
                    child: const Text('샘플 배정 기록 지우기'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            '배정 대상 학생 (${groups.length}개 그룹)',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            '같은 동 · 같은 흡연 여부끼리 묶어서 그룹 안에서 만족도 합이 가장 높은 조합을 찾아요.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (o.unmatched.isEmpty)
            const WhitePanel(
              child: Text(
                '배정할 학생이 없어요. 모든 학생의 룸메이트가 정해졌어요!',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            ),
          for (final entry in groups.entries) ...[
            _groupCard(entry.key, entry.value),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, Color color) {
    return Expanded(
      child: WhitePanel(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupCard(String key, List<TeacherStudent> members) {
    return WhitePanel(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          title: Text(
            key,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${members.length}명'
            '${members.length.isOdd ? ' · 홀수라 1명은 다른 그룹과 맞춰봐야 해요' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          children: [
            for (final s in members)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.lightBlue,
                  child: Text(
                    s.name.isNotEmpty ? s.name[0] : '?',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.blue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  s.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '취침 ${s.profile.sleep} · 기상 ${s.profile.wake} · 체류 ${s.profile.stayLabel}',
                ),
                trailing: _preferenceChip(s),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _preferenceChip(TeacherStudent s) {
    final label = s.profile.isSample
        ? '샘플'
        : (s.wantsAuto ? '자동 매칭 희망' : '미신청');
    final color = s.wantsAuto ? AppColors.blue : AppColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: s.wantsAuto ? AppColors.lightBlue : AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final count = _overview!.unmatched.length;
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
