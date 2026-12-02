import 'package:flutter/material.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/request_actions.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 원하는 친구가 있는 학생이 학번 또는 이름으로 친구를 찾아 직접 룸메이트를 신청하는 화면
class FriendRequestScreen extends StatefulWidget {
  final RegisteredUserProfile me;

  const FriendRequestScreen({super.key, required this.me});

  @override
  State<FriendRequestScreen> createState() => _FriendRequestScreenState();
}

class _FriendRequestScreenState extends State<FriendRequestScreen> {
  final _query = TextEditingController();

  bool _searching = false;
  bool _searched = false;
  String? _error;
  List<Roommate> _results = [];
  Set<String> _matchedIds = {}; // 결과 중 이미 확정된 학생의 학번
  Set<String> _likedIds = {}; // 내가 이미 신청한 학생의 학번
  final Set<String> _busyIds = {}; // 신청/취소 처리 중인 학번
  ApplicationPeriod? _period;

  bool get _applicationClosed => _period != null && !_period!.isOpen;

  @override
  void initState() {
    super.initState();
    _loadPeriod();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadPeriod() async {
    try {
      final period = await UserStorageService.getApplicationPeriod();
      if (!mounted) return;
      setState(() => _period = period);
    } catch (_) {
      // 기간을 못 불러와도 검색은 할 수 있음 (신청 시 서비스에서 다시 확인)
    }
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    FocusScope.of(context).unfocus();
    if (q.isEmpty) {
      setState(() => _error = '친구의 학번이나 이름을 입력해 주세요.');
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
    });

    try {
      final results = await UserStorageService.searchStudents(q);
      final matched = <String>{};
      for (final r in results) {
        if (await UserStorageService.isStudentMatched(r.studentId)) {
          matched.add(r.studentId);
        }
      }
      final liked = await UserStorageService.getLikedRoommates();
      if (!mounted) return;
      setState(() {
        _results = results;
        _matchedIds = matched;
        _likedIds = liked;
        _searched = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _toggleRequest(Roommate friend) async {
    final wasLiked = _likedIds.contains(friend.studentId);
    setState(() => _busyIds.add(friend.studentId));
    try {
      final updated = await toggleRoommateRequest(
        context,
        targetId: friend.studentId,
        targetName: friend.name,
      );
      if (!mounted || updated == null) return;
      setState(() => _likedIds = updated);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              wasLiked
                  ? '${friend.name}님에게 보낸 신청을 취소했어요.'
                  : '${friend.name}님에게 룸메이트 신청을 보냈어요! 친구가 수락하면 확정할 수 있어요.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busyIds.remove(friend.studentId));
    }
  }

  // 학번 가운데를 가린다 (예: 2022136001 → 2022****01)
  String _maskId(String id) {
    if (id.length <= 6) return id;
    return '${id.substring(0, 4)}${'*' * (id.length - 6)}${id.substring(id.length - 2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: const Text(
          '친구에게 직접 신청',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const Text(
            '룸메이트로 함께하고 싶은\n친구가 있나요?',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '친구의 학번이나 이름으로 찾아서 바로 신청하세요. '
            '친구도 앱에 프로필을 등록해야 검색돼요.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          if (_applicationClosed) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warning,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '신청 기간이 끝나 새 신청은 할 수 없어요 (마감: ${_period!.deadlineText}).',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: const InputDecoration(
                    hintText: '학번 또는 이름 (예: 2022136001, 김민준)',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(64, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _searching ? null : _search,
                child: _searching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('찾기'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            '이름은 정확히 일치해야 검색돼요.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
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
          if (_searched && _results.isEmpty && _error == null)
            const WhitePanel(
              child: Text(
                '검색 결과가 없어요.\n학번이나 이름을 다시 확인하거나, 친구에게 먼저 앱에서 프로필을 등록해 달라고 해 주세요.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.muted,
                  height: 1.5,
                ),
              ),
            ),
          for (final r in _results) ...[
            _buildResultCard(r),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildResultCard(Roommate r) {
    final me = widget.me;
    final isMatched = _matchedIds.contains(r.studentId);
    final isLiked = _likedIds.contains(r.studentId);
    final isBusy = _busyIds.contains(r.studentId);
    final dormDiffers = r.dorm != me.dorm;
    final smokingDiffers = r.smoking != me.smoking;

    // 신청 버튼 상태
    String buttonLabel;
    VoidCallback? onPressed;
    if (isMatched) {
      buttonLabel = '이미 룸메이트가 확정된 학생이에요';
    } else if (isLiked) {
      buttonLabel = '신청 취소';
      onPressed = _applicationClosed ? null : () => _toggleRequest(r);
    } else if (dormDiffers) {
      buttonLabel = '희망 동이 달라 신청할 수 없어요';
    } else if (_applicationClosed) {
      buttonLabel = '신청 기간이 끝났어요';
    } else {
      buttonLabel = '룸메이트 신청하기';
      onPressed = () => _toggleRequest(r);
    }
    if (isBusy) onPressed = null;

    return WhitePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.lightBlue,
                child: Text(
                  r.name.isNotEmpty ? r.name[0] : '?',
                  style: const TextStyle(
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
                    Text(
                      r.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      '학번 ${_maskId(r.studentId)} · ${r.dorm} · ${r.smoking == 'O' ? '흡연' : '비흡연'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLiked && !isMatched)
                const Icon(
                  Icons.favorite_rounded,
                  color: Color(0xFFE53935),
                  size: 20,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InfoPill(text: '취침 ${r.sleep}'),
              InfoPill(text: '기상 ${r.wake}'),
              InfoPill(text: '체류 ${r.stayLabel}'),
              InfoPill(text: '음주 주 ${r.drinkingPerWeek}회'),
              InfoPill(text: '청소 주 ${r.cleaningPerWeek}회'),
              InfoPill(text: '식사 ${r.eatInRoom}'),
              InfoPill(text: '통화 ${r.callInRoom}'),
              InfoPill(text: '잠귀예민 ${r.lightSleeper}'),
              InfoPill(text: '코골이 ${r.snoring}'),
            ],
          ),
          if (dormDiffers && !isMatched) ...[
            const SizedBox(height: 10),
            Text(
              '희망 동이 달라요 (친구 ${r.dorm} / 나 ${me.dorm}). '
              '같은 동이어야 룸메이트가 될 수 있으니, 한 명이 [내 정보 수정]에서 희망 동을 맞춘 뒤 신청해 주세요.',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFFE53935),
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ] else if (smokingDiffers && !isMatched) ...[
            const SizedBox(height: 10),
            const Text(
              '흡연 여부가 서로 달라요. 신청은 할 수 있지만, 생활 방식을 미리 이야기해 보세요.',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFFF57C00),
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: isLiked && !isMatched
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onPressed,
                    child: Text(buttonLabel),
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onPressed,
                    icon: const Icon(Icons.favorite_border_rounded, size: 18),
                    label: Text(buttonLabel),
                  ),
          ),
          if (isLiked && !isMatched) ...[
            const SizedBox(height: 8),
            const Text(
              '신청을 보냈어요. 친구가 수락하면 홈의 [룸메이트 신청 현황 · 쪽지함]에서 확정 요청을 보낼 수 있어요.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
