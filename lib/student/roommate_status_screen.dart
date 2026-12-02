import 'dart:async';

import 'package:flutter/material.dart';

import 'clean_ui.dart';
import 'error_messages.dart';
import 'request_actions.dart';
import 'roommate.dart';
import 'user_storage_service.dart';

/// 룸메이트 신청 현황, 받은 신청 알림, 1:1 쪽지함 화면
class RoommateStatusScreen extends StatefulWidget {
  const RoommateStatusScreen({super.key});

  @override
  State<RoommateStatusScreen> createState() => _RoommateStatusScreenState();
}

class _RoommateStatusScreenState extends State<RoommateStatusScreen> {
  bool _loading = true;
  bool _hasProfile = true;
  String? _error;
  String _myId = '';
  String _myName = '나';
  StudentRef? _confirmedPartner;
  ApplicationPeriod? _period;

  List<RoommateRequest> _sentRequests = [];
  List<RoommateRequest> _receivedRequests = [];
  Map<String, Roommate> _candidateProfiles = {};

  bool get _isMatched => _confirmedPartner != null;
  bool get _closed => _period != null && !_period!.isOpen;

  // 서로 신청한 경우(A→B, B→A)는 '받은 신청' 카드 하나로 합쳐 보여준다
  Map<String, RoommateRequest> get _sentById => {
    for (final r in _sentRequests) r.toId: r,
  };
  Set<String> get _receivedFromIds => {
    for (final r in _receivedRequests) r.fromId,
  };
  // 받은 신청에 합쳐지지 않은 보낸 신청만 '보낸 신청' 목록에 보여준다
  List<RoommateRequest> get _visibleSent => _sentRequests
      .where((r) => !_receivedFromIds.contains(r.toId))
      .toList();

  @override
  void initState() {
    super.initState();
    _loadAllStatus();
  }

  Future<void> _loadAllStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await UserStorageService.getMyProfile();
      if (profile == null || profile.name.isEmpty) {
        if (!mounted) return;
        setState(() {
          _hasProfile = false;
          _loading = false;
        });
        return;
      }

      final period = await UserStorageService.getApplicationPeriod();
      final sent = await UserStorageService.getSentRequests();
      final matchedPartner = await UserStorageService.getConfirmedPartner();
      final received = await UserStorageService.getReceivedRequests();
      // 확정된 상대의 정보도 보여줘야 하므로 확정자까지 포함해서 불러온다
      final allCandidates = await UserStorageService.loadAllCandidates(
        includeMatched: true,
      );

      // 학번 → 프로필
      final profileMap = <String, Roommate>{
        for (final c in allCandidates) c.studentId: c,
      };

      if (!mounted) return;
      setState(() {
        _hasProfile = true;
        _myId = profile.studentId;
        _period = period;
        _myName = profile.name;
        _sentRequests = sent;
        _confirmedPartner = matchedPartner;
        _receivedRequests = received;
        _candidateProfiles = profileMap;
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

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showClosedWarning() {
    _showSnack('신청 기간이 끝나서 신청·수락·확정을 할 수 없습니다. (마감: ${_period?.deadlineText})');
  }

  Future<void> _cancelSentRequest(String targetId, String targetName) async {
    if (_isMatched) {
      _showAlreadyMatchedWarning();
      return;
    }
    if (_closed) {
      _showClosedWarning();
      return;
    }
    try {
      final updated = await toggleRoommateRequest(
        context,
        targetId: targetId,
        targetName: targetName,
      );
      if (updated == null) return; // 확인 창에서 그만둠
      _showSnack('$targetName님에게 보낸 신청을 취소했어요.');
    } catch (e) {
      _showSnack(friendlyError(e));
    }
    await _loadAllStatus();
  }

  Future<void> _respondReceivedRequest(
    RoommateRequest request,
    bool accept,
  ) async {
    if (_isMatched) {
      _showAlreadyMatchedWarning();
      return;
    }
    if (accept && _closed) {
      _showClosedWarning();
      return;
    }
    try {
      await UserStorageService.respondReceivedRequest(request, accept);
      if (accept) {
        await UserStorageService.sendChatMessage(
          myId: _myId,
          myName: _myName,
          partnerId: request.fromId,
          system: true,
          text:
              '$_myName님이 ${request.fromName}님의 룸메이트 신청을 수락했습니다. 쪽지로 생활 패턴을 맞춰보세요!',
        );
      }
    } catch (e) {
      _showSnack(friendlyError(e));
      await _loadAllStatus();
      return;
    }
    await _loadAllStatus();
    _showSnack(
      accept
          ? '${request.fromName}님의 신청을 수락했습니다. 이제 쪽지를 주고받을 수 있어요.'
          : '${request.fromName}님의 신청을 거절했습니다.',
    );
  }

  void _showAlreadyMatchedWarning() {
    _showSnack(
      '이미 ${_confirmedPartner?.name}님과 최종 룸메이트로 확정되어 다른 신청을 변경할 수 없습니다.',
    );
  }

  Future<void> _confirmPartnerDirectly(
    String partnerId,
    String partnerName,
    String? requestedBy,
  ) async {
    if (_isMatched) {
      _showAlreadyMatchedWarning();
      return;
    }
    // 마감 후에도 내가 보낸 요청 취소·받은 요청 거절은 할 수 있다
    if (_closed && requestedBy == null) {
      _showClosedWarning();
      return;
    }

    final changed = await handleRoommateConfirm(
      context: context,
      myId: _myId,
      myName: _myName,
      partnerId: partnerId,
      partnerName: partnerName,
      requestedBy: requestedBy,
      closed: _closed,
    );
    if (changed) {
      await _loadAllStatus();
    }
  }

  void _openChatWith(String partnerId, String partnerName) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoommateChatScreen(
          myId: _myId,
          myName: _myName,
          partnerId: partnerId,
          partnerName: partnerName,
        ),
      ),
    );
    await _loadAllStatus();
  }

  Widget _buildCandidateDetailSection(
    String studentId, {
    String? fallbackInfo,
  }) {
    final candidate = _candidateProfiles[studentId];

    if (candidate == null) {
      if (fallbackInfo != null && fallbackInfo.isNotEmpty) {
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            fallbackInfo,
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        );
      }
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text(
          '등록된 상세 프로필 정보가 없습니다.',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '등록된 생활 패턴 정보',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InfoPill(text: candidate.dorm),
              InfoPill(text: '흡연 ${candidate.smoking}'),
              InfoPill(text: '취침 ${candidate.sleep}'),
              InfoPill(text: '기상 ${candidate.wake}'),
              InfoPill(text: '체류 ${candidate.stayLabel}'),
              InfoPill(text: '음주 주 ${candidate.drinkingPerWeek}회'),
              InfoPill(text: '청소 주 ${candidate.cleaningPerWeek}회'),
              InfoPill(text: '식사 ${candidate.eatInRoom}'),
              InfoPill(text: '통화 ${candidate.callInRoom}'),
              InfoPill(text: '잠귀예민 ${candidate.lightSleeper}'),
              InfoPill(text: '코골이 ${candidate.snoring}'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '첫 수업: ${candidate.firstClass}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // 프로필을 등록하지 않은 상태로 들어온 경우
  Widget _buildNoProfileView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.person_add_alt_1_rounded,
              size: 48,
              color: AppColors.blue,
            ),
            const SizedBox(height: 14),
            const Text(
              '먼저 로그인하고 프로필을 등록해 주세요',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '룸메이트 신청과 쪽지는 학번으로 로그인하고 프로필을 등록한 학생만 이용할 수 있습니다.\n'
              '[학생으로 시작하기]에서 로그인과 프로필 등록을 마친 뒤 다시 들어와 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.muted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('첫 화면으로 돌아가기'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '신청 현황을 불러오지 못했습니다.',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadAllStatus, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: const Text(
          '룸메이트 신청 현황 · 쪽지함',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.blue),
            )
          : !_hasProfile
          ? _buildNoProfileView()
          : _error != null
          ? _buildErrorView()
          : RefreshIndicator(
              onRefresh: _loadAllStatus,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_closed && !_isMatched) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.warning,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '룸메이트 신청 기간이 끝났습니다 (마감: ${_period!.deadlineText}).\n'
                          '새 신청·수락·확정은 할 수 없고, 아직 룸메이트가 정해지지 않은 학생은 '
                          '기숙사에서 AI로 매칭합니다. 쪽지는 계속 볼 수 있어요.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (_isMatched && _confirmedPartner != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.blue.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  color: AppColors.blue,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_confirmedPartner!.name}님과 최종 룸메이트 매칭 완료!',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              '매칭이 확정되어 나와 상대방은 다른 학생의 추천 목록에서 제외되었습니다. 쪽지 기록은 아래에서 계속 확인할 수 있습니다.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.text,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.blue,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => _openChatWith(
                                  _confirmedPartner!.id,
                                  _confirmedPartner!.name,
                                ),
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('확정된 룸메이트와 쪽지 기록 보기'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    WhitePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                color: Color(0xFFFF8F00),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '받은 룸메이트 신청 알림 (${_receivedRequests.length}건)',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.text,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '다른 학생이 나에게 룸메이트를 신청한 내역입니다.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_receivedRequests.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                '아직 받은 룸메이트 신청이 없습니다.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            )
                          else
                            ..._receivedRequests.map((req) {
                              final senderId = req.fromId;
                              final sender = req.fromName.isNotEmpty
                                  ? req.fromName
                                  : '알 수 없음';
                              // 나도 이 학생에게 신청했으면 두 신청을 합쳐서 판단한다
                              final mySent = _sentById[senderId];
                              final isMutual = mySent != null;
                              final isAccepted =
                                  req.status == RequestStatus.accepted ||
                                  mySent?.status == RequestStatus.accepted;
                              final requestedBy =
                                  req.confirmRequestedBy ??
                                  mySent?.confirmRequestedBy;
                              final isThisPartnerConfirmed =
                                  _confirmedPartner?.id == senderId;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isThisPartnerConfirmed
                                        ? AppColors.blue
                                        : AppColors.border,
                                    width: isThisPartnerConfirmed ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 16,
                                              backgroundColor:
                                                  AppColors.lightBlue,
                                              child: Text(
                                                sender.isNotEmpty
                                                    ? sender[0]
                                                    : '?',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: AppColors.blue,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              isMutual
                                                  ? '$sender님과 서로 신청'
                                                  : '$sender님의 신청',
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.text,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isThisPartnerConfirmed
                                                ? AppColors.lightBlue
                                                : (isAccepted
                                                      ? AppColors.lightBlue
                                                      : const Color(
                                                          0xFFFFF8E1,
                                                        )),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            isThisPartnerConfirmed
                                                ? '매칭 확정됨'
                                                : (isAccepted
                                                      ? confirmStatusBadge(
                                                          myId: _myId,
                                                          requestedBy: requestedBy,
                                                        )
                                                      : '확인 대기'),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isThisPartnerConfirmed
                                                  ? AppColors.blue
                                                  : (isAccepted
                                                        ? AppColors.blue
                                                        : const Color(
                                                            0xFFF57C00,
                                                          )),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    _buildCandidateDetailSection(senderId),
                                    if (isMutual && !_isMatched && !_closed)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () => _cancelSentRequest(
                                            senderId,
                                            sender,
                                          ),
                                          child: const Text('내가 보낸 신청 취소'),
                                        ),
                                      ),
                                    const SizedBox(height: 12),
                                    // 대기 중인 신청: 거절 / 수락
                                    if (!isAccepted)
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: _isMatched
                                                  ? null
                                                  : () =>
                                                        _respondReceivedRequest(
                                                          req,
                                                          false,
                                                        ),
                                              child: const Text('거절'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: AppColors.blue,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: (_isMatched || _closed)
                                                  ? null
                                                  : () =>
                                                        _respondReceivedRequest(
                                                          req,
                                                          true,
                                                        ),
                                              icon: const Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                              ),
                                              label: const Text('수락'),
                                            ),
                                          ),
                                        ],
                                      )
                                    // 수락한 신청: 쪽지 / 룸메 확정
                                    else
                                      Row(
                                        children: [
                                          Expanded(
                                            child: FilledButton.tonalIcon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.lightBlue,
                                                foregroundColor: AppColors.blue,
                                              ),
                                              onPressed: () => _openChatWith(
                                                senderId,
                                                sender,
                                              ),
                                              icon: const Icon(
                                                Icons
                                                    .chat_bubble_outline_rounded,
                                                size: 16,
                                              ),
                                              label: const Text('쪽지'),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: AppColors.blue,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed:
                                                  (_isMatched ||
                                                      (_closed &&
                                                          requestedBy ==
                                                              null))
                                                  ? null
                                                  : () =>
                                                        _confirmPartnerDirectly(
                                                          senderId,
                                                          sender,
                                                          requestedBy,
                                                        ),
                                              icon: const Icon(
                                                Icons.handshake_rounded,
                                                size: 16,
                                              ),
                                              label: Text(
                                                isThisPartnerConfirmed
                                                    ? '확정 완료'
                                                    : (_isMatched ||
                                                          (_closed &&
                                                              requestedBy ==
                                                                  null))
                                                    ? '확정 불가'
                                                    : confirmButtonLabel(
                                                        myId: _myId,
                                                        requestedBy:
                                                            requestedBy,
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    WhitePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.send_rounded,
                                color: AppColors.blue,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '내가 신청한 룸메이트 현황 (${_visibleSent.length}명)',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.text,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '쪽지로 생활 패턴을 조율한 뒤 확정 요청을 보내세요. 상대방이 승인하면 최종 룸메이트로 확정됩니다.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_visibleSent.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _sentRequests.isEmpty
                                    ? '아직 룸메이트 신청을 보낸 상대가 없습니다.\n학생 추천 화면에서 마음에 드는 후보에게 신청해보세요!'
                                    : '보낸 신청은 모두 서로 신청한 경우라 위의 받은 신청에 함께 표시돼요.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.muted,
                                  height: 1.45,
                                ),
                              ),
                            )
                          else
                            ..._visibleSent.map((req) {
                              final targetId = req.toId;
                              final name = req.toName.isNotEmpty
                                  ? req.toName
                                  : targetId;
                              final isThisPartnerConfirmed =
                                  _confirmedPartner?.id == targetId;
                              final isRejected =
                                  req.status == RequestStatus.rejected;
                              final isAccepted =
                                  req.status == RequestStatus.accepted;
                              // 둘 중 한 명이 다른 학생과 확정되어 자동 종료된 신청
                              final isClosedRequest =
                                  req.status == RequestStatus.closed;
                              final requestedBy = req.confirmRequestedBy;
                              // 상대가 수락한 신청만 최종 확정(요청·승인)할 수 있음.
                              // 마감 후에는 이미 있는 요청의 취소·거절만 가능
                              final canConfirm =
                                  isAccepted &&
                                  !_isMatched &&
                                  (!_closed || requestedBy != null);
                              final confirmLabel = isThisPartnerConfirmed
                                  ? '확정 완료'
                                  : canConfirm
                                  ? confirmButtonLabel(
                                      myId: _myId,
                                      requestedBy: requestedBy,
                                    )
                                  : (!isAccepted &&
                                        !isRejected &&
                                        !isClosedRequest &&
                                        !_isMatched &&
                                        !_closed)
                                  ? '수락 대기'
                                  : '확정 불가';
                              final statusText = isThisPartnerConfirmed
                                  ? '최종 룸메이트 확정 완료'
                                  : isClosedRequest
                                  ? (_isMatched
                                        ? '내 룸메이트가 확정되어 종료된 신청이에요'
                                        : '상대방이 다른 학생과 룸메이트가 확정됐어요')
                                  : isRejected
                                  ? '상대방이 신청을 거절했습니다'
                                  : isAccepted
                                  ? (requestedBy == null
                                        ? '상대방이 수락했어요 · 확정 요청을 보낼 수 있어요'
                                        : requestedBy == _myId
                                        ? '확정 요청을 보냈어요 · 상대방 승인 대기 중'
                                        : '상대방이 확정을 요청했어요 · 승인하면 확정돼요')
                                  : '상대방 응답 대기 중 · 수락하면 확정할 수 있어요';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isThisPartnerConfirmed
                                        ? AppColors.blue
                                        : AppColors.border,
                                    width: isThisPartnerConfirmed ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: AppColors.lightBlue,
                                          child: Text(
                                            name.isNotEmpty ? name[0] : '?',
                                            style: const TextStyle(
                                              color: AppColors.blue,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.text,
                                                ),
                                              ),
                                              Text(
                                                statusText,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: isThisPartnerConfirmed
                                                      ? AppColors.blue
                                                      : (isRejected ||
                                                            isClosedRequest)
                                                      ? const Color(0xFFE53935)
                                                      : AppColors.muted,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (!_isMatched && !_closed)
                                          IconButton(
                                            tooltip: '신청 취소',
                                            onPressed: () => _cancelSentRequest(
                                              targetId,
                                              name,
                                            ),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              color: AppColors.muted,
                                              size: 20,
                                            ),
                                          ),
                                      ],
                                    ),
                                    _buildCandidateDetailSection(targetId),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.tonalIcon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.lightBlue,
                                              foregroundColor: AppColors.blue,
                                            ),
                                            onPressed: () =>
                                                _openChatWith(targetId, name),
                                            icon: const Icon(
                                              Icons.chat_bubble_outline_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('쪽지'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: AppColors.blue,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: canConfirm
                                                ? () => _confirmPartnerDirectly(
                                                    targetId,
                                                    name,
                                                    requestedBy,
                                                  )
                                                : null,
                                            icon: const Icon(
                                              Icons.handshake_rounded,
                                              size: 16,
                                            ),
                                            label: Text(confirmLabel),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// 확정 버튼 문구: 요청 전 '확정 요청' / 내가 요청함 '요청 취소' / 상대가 요청함 '확정 승인'
String confirmButtonLabel({required String myId, required String? requestedBy}) =>
    requestedBy == null
    ? '확정 요청'
    : requestedBy == myId
    ? '요청 취소'
    : '확정 승인';

/// 받은 신청 카드의 상태 배지
String confirmStatusBadge({required String myId, required String? requestedBy}) =>
    requestedBy == null
    ? '수락함'
    : requestedBy == myId
    ? '승인 대기'
    : '확정 요청 받음';

void _snack(ScaffoldMessengerState messenger, String text) =>
    messenger.showSnackBar(SnackBar(content: Text(text)));


/// 2단계 최종 확정 처리 (현황 화면과 쪽지 화면에서 함께 사용).
/// - 요청 전: 상대에게 확정 요청을 보낸다 (1단계)
/// - 내가 요청함: 요청을 취소할 수 있다
/// - 상대가 요청함: 승인하면 최종 확정(2단계), 거절하면 요청이 사라진다
/// 상태가 바뀌었으면 true를 반환한다.
Future<bool> handleRoommateConfirm({
  required BuildContext context,
  required String myId,
  required String myName,
  required String partnerId,
  required String partnerName,
  required String? requestedBy,
  bool closed = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);

  Future<void> system(String text) => UserStorageService.sendChatMessage(
    myId: myId,
    myName: myName,
    partnerId: partnerId,
    system: true,
    text: text,
  );

  // ---- 내가 보낸 요청 → 취소
  if (requestedBy == myId) {
    final cancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '확정 요청 취소',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '$partnerName님의 승인을 기다리는 중이에요.\n확정 요청을 취소할까요?',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('계속 기다리기'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('요청 취소'),
          ),
        ],
      ),
    );
    if (cancel != true) return false;
    try {
      await UserStorageService.clearConfirmRequest(partnerId: partnerId);
      await system('$myName님이 최종 룸메이트 확정 요청을 취소했습니다.');
      _snack(messenger, '확정 요청을 취소했어요.');
    } catch (e) {
      _snack(messenger, '요청 취소에 실패했습니다: ${friendlyError(e)}');
    }
    return true;
  }

  // ---- 상대가 보낸 요청 → 승인 또는 거절
  if (requestedBy == partnerId) {
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '확정 요청 승인',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '$partnerName님이 최종 룸메이트 확정을 요청했어요.\n\n'
          '• 승인하면 바로 최종 룸메이트로 확정됩니다.\n'
          '• 확정 후에는 다른 사람과 중복 확정할 수 없습니다.\n'
          '• 두 사람은 다른 학생의 추천 목록에서 제외됩니다.'
          '${closed ? '\n\n신청 기간이 끝나서 지금은 거절만 할 수 있어요.' : ''}',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'reject'),
            child: const Text('거절'),
          ),
          if (!closed)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, 'approve'),
              child: const Text('승인하고 확정'),
            ),
        ],
      ),
    );
    if (answer == null) return false;

    if (answer == 'reject') {
      try {
        await UserStorageService.clearConfirmRequest(partnerId: partnerId);
        await system('$myName님이 최종 룸메이트 확정 요청을 거절했습니다. 쪽지로 더 이야기해 보세요.');
        _snack(messenger, '확정 요청을 거절했어요.');
      } catch (e) {
        _snack(messenger, '거절에 실패했습니다: ${friendlyError(e)}');
      }
      return true;
    }

    final ConfirmMatchResult result;
    try {
      result = await UserStorageService.confirmMatch(
        partnerId: partnerId,
        partnerName: partnerName,
      );
    } catch (e) {
      _snack(messenger, '확정에 실패했습니다: ${friendlyError(e)}');
      return false;
    }
    switch (result) {
      case ConfirmMatchResult.success:
        await system('🎉 $partnerName님의 확정 요청을 $myName님이 승인해 최종 룸메이트로 확정되었습니다.');
        _snack(messenger, '$partnerName님과 최종 룸메이트 확정 완료!');
        return true;
      case ConfirmMatchResult.iAmAlreadyMatched:
        _snack(messenger, '이미 다른 사람과 최종 룸메이트로 확정되어 있습니다.');
        return true;
      case ConfirmMatchResult.partnerAlreadyMatched:
        _snack(messenger, '$partnerName님은 이미 다른 사람과 룸메이트로 확정되었습니다.');
        return true;
      case ConfirmMatchResult.notAccepted:
        _snack(messenger, '두 사람 사이의 룸메이트 신청이 수락된 상태가 아니에요.');
        return true;
      case ConfirmMatchResult.notRequested:
        _snack(messenger, '$partnerName님의 확정 요청이 취소되었어요.');
        return true;
      case ConfirmMatchResult.noProfile:
        _snack(messenger, '먼저 내 프로필을 등록해 주세요.');
        return false;
    }
  }

  // ---- 요청 전 → 확정 요청 보내기 (1단계)
  if (!context.mounted) return false;
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(
        '최종 룸메이트 확정 요청',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Text(
        '$partnerName님에게 최종 룸메이트 확정을 요청할까요?\n\n'
        '• $partnerName님이 승인하면 최종 룸메이트로 확정됩니다.\n'
        '• 승인 전까지는 요청을 취소할 수 있어요.\n'
        '• 확정 후에는 다른 사람과 중복 확정할 수 없습니다.',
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
          child: const Text('확정 요청 보내기'),
        ),
      ],
    ),
  );
  if (send != true) return false;

  final ConfirmRequestResult result;
  try {
    result = await UserStorageService.requestConfirm(partnerId: partnerId);
  } catch (e) {
    _snack(messenger, '확정 요청에 실패했습니다: ${friendlyError(e)}');
    return false;
  }
  switch (result) {
    case ConfirmRequestResult.requested:
      await system(
        '$myName님이 최종 룸메이트 확정을 요청했습니다. $partnerName님이 승인하면 확정됩니다.',
      );
      _snack(messenger, '$partnerName님에게 확정 요청을 보냈어요. 승인을 기다려 주세요.');
      return true;
    case ConfirmRequestResult.alreadyRequested:
      _snack(messenger, '이미 확정 요청을 보냈어요. $partnerName님의 승인을 기다려 주세요.');
      return true;
    case ConfirmRequestResult.partnerRequested:
      _snack(messenger, '$partnerName님이 먼저 확정을 요청했어요. [확정 승인]을 눌러 주세요.');
      return true;
    case ConfirmRequestResult.iAmAlreadyMatched:
      _snack(messenger, '이미 다른 사람과 최종 룸메이트로 확정되어 있습니다.');
      return true;
    case ConfirmRequestResult.partnerAlreadyMatched:
      _snack(messenger, '$partnerName님은 이미 다른 사람과 룸메이트로 확정되었습니다.');
      return true;
    case ConfirmRequestResult.notAccepted:
      _snack(messenger, '$partnerName님이 룸메이트 신청을 수락해야 확정을 요청할 수 있어요.');
      return true;
  }
}

class RoommateChatScreen extends StatefulWidget {
  final String myId;
  final String myName;
  final String partnerId;
  final String partnerName;

  const RoommateChatScreen({
    super.key,
    required this.myId,
    required this.myName,
    required this.partnerId,
    required this.partnerName,
  });

  @override
  State<RoommateChatScreen> createState() => _RoommateChatScreenState();
}

class _RoommateChatScreenState extends State<RoommateChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final Stream<List<ChatMessage>> _messageStream;
  int _lastMessageCount = 0;
  StudentRef? _confirmedPartner;
  ApplicationPeriod? _period;
  bool _accepted = false; // 두 사람 사이의 신청이 수락됐는지 (확정 가능 여부)
  String? _requestedBy; // 최종 확정을 요청한 학번 (2단계 확정)
  bool _partnerMatchedElsewhere = false; // 상대가 다른 학생과 이미 확정됐는지

  bool get _matched => _confirmedPartner != null;
  bool get _closed => _period != null && !_period!.isOpen;

  // 상대가 확정을 요청·승인·거절하면 바로 화면에 반영하기 위한 구독
  StreamSubscription<void>? _pairSub;
  Timer? _reloadDebounce;
  bool _sending = false; // 쪽지 전송 중 (중복 전송 방지)

  @override
  void initState() {
    super.initState();
    _messageStream = UserStorageService.watchChatMessages(
      myId: widget.myId,
      partnerId: widget.partnerId,
    );
    _loadMatchState();
    _pairSub = UserStorageService.watchPairChanges(widget.partnerId).listen(
      (_) => _scheduleReload(),
      onError: (Object e) => debugPrint('확정 상태 구독 오류: $e'),
    );
  }

  // 문서 여러 개가 한꺼번에 바뀌어도 한 번만 다시 읽는다
  void _scheduleReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 300), _loadMatchState);
  }

  Future<void> _loadMatchState() async {
    try {
      final confirmed = await UserStorageService.getConfirmedPartner();
      final period = await UserStorageService.getApplicationPeriod();
      final pair = await UserStorageService.getPairConfirmState(
        widget.partnerId,
      );
      final partnerMatched = await UserStorageService.isStudentMatched(
        widget.partnerId,
      );
      if (!mounted) return;
      setState(() {
        _confirmedPartner = confirmed;
        _period = period;
        _accepted = pair.accepted;
        _requestedBy = pair.requestedBy;
        _partnerMatchedElsewhere =
            partnerMatched && confirmed?.id != widget.partnerId;
      });
    } catch (e) {
      debugPrint('확정 상태 불러오기 실패: $e');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // 쪽지 보내기: 전송이 성공한 뒤에만 입력창을 비운다 (실패하면 쓴 글이 그대로 남음)
  Future<void> _sendMessage() async {
    if (_sending) return;
    final original = _msgController.text;
    final text = original.trim();
    if (text.isEmpty) return;

    setState(() => _sending = true);
    try {
      await UserStorageService.sendChatMessage(
        myId: widget.myId,
        myName: widget.myName,
        partnerId: widget.partnerId,
        text: text,
      ).timeout(const Duration(seconds: 15));
      // 보내는 동안 글을 더 고쳤다면 지우지 않는다
      if (mounted && _msgController.text == original) _msgController.clear();
    } on TimeoutException {
      // 오프라인이면 Firestore가 실패 대신 대기하므로, 15초가 지나면 안내만 하고 글은 남겨 둔다
      // (연결이 돌아오면 늦게 전송될 수 있음)
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('전송이 확인되지 않았어요. 연결이 돌아오면 늦게 전송될 수 있으니, 잠시 뒤 대화에 나타나지 않으면 다시 보내 주세요.'),
          ),
        );
    } catch (e) {
      debugPrint('쪽지 전송 실패: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('쪽지를 보내지 못했어요. 인터넷 연결을 확인한 뒤 다시 보내 주세요. (쓴 글은 그대로 남아 있어요)'),
          ),
        );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmFinalRoommate() async {
    if (_matched) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '이미 ${_confirmedPartner?.name}님과 최종 룸메이트로 확정되어 중복 확정할 수 없습니다.',
          ),
        ),
      );
      return;
    }

    await handleRoommateConfirm(
      context: context,
      myId: widget.myId,
      myName: widget.myName,
      partnerId: widget.partnerId,
      partnerName: widget.partnerName,
      requestedBy: _requestedBy,
      closed: _closed,
    );
    await _loadMatchState();
  }

  @override
  void dispose() {
    _pairSub?.cancel();
    _reloadDebounce?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isThisPartnerConfirmed = _confirmedPartner?.id == widget.partnerId;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Text(
          '${widget.partnerName}님과의 쪽지',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child:
                (_matched ||
                    _partnerMatchedElsewhere ||
                    (_closed && _requestedBy == null) ||
                    !_accepted)
                ? Chip(
                    label: Text(
                      _matched
                          ? (isThisPartnerConfirmed ? '매칭 확정됨' : '다른 룸메 확정됨')
                          : _partnerMatchedElsewhere
                          ? '상대 확정됨'
                          : _closed
                          ? '신청 마감'
                          : '수락 대기',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.blue,
                      ),
                    ),
                    backgroundColor: AppColors.lightBlue,
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onPressed: _confirmFinalRoommate,
                    icon: const Icon(Icons.handshake_rounded, size: 17),
                    label: Text(
                      confirmButtonLabel(
                        myId: widget.myId,
                        requestedBy: _requestedBy,
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.lightBlue,
            child: Text(
              _matched
                  ? (isThisPartnerConfirmed
                        ? '✅ ${widget.partnerName}님과 최종 룸메이트로 확정되었습니다.'
                        : '🔒 이미 ${_confirmedPartner?.name}님과 룸메이트가 확정되어 추가 확정은 불가합니다.')
                  : _partnerMatchedElsewhere
                  ? '🔒 ${widget.partnerName}님은 이미 다른 학생과 룸메이트가 확정됐어요. 이전 쪽지는 계속 볼 수 있어요.'
                  : (_closed && _requestedBy == null)
                  ? '⏰ 신청 기간이 끝나 룸메이트 확정은 할 수 없어요. 쪽지는 계속 주고받을 수 있어요.'
                  : !_accepted
                  ? '💬 신청이 수락되면 확정 요청을 보낼 수 있어요. 그 전에도 쪽지로 생활 패턴을 이야기해 보세요.'
                  : _requestedBy == widget.myId
                  ? '⏳ 확정 요청을 보냈어요. ${widget.partnerName}님이 승인하면 최종 룸메이트로 확정돼요.'
                  : _requestedBy == widget.partnerId
                  ? '📩 ${widget.partnerName}님이 최종 확정을 요청했어요. 우측 상단 [확정 승인]에서 승인하거나 거절할 수 있어요.'
                  : '💡 대화로 생활 패턴을 확인한 뒤, 우측 상단 [확정 요청]을 보내세요. 상대가 승인하면 최종 확정돼요.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.blue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            // Firestore 쪽지를 실시간으로 구독 (상대가 보낸 쪽지도 바로 표시됨)
            child: StreamBuilder<List<ChatMessage>>(
              stream: _messageStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        '쪽지를 불러오지 못했습니다.\n${friendlyError(snapshot.error!)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  );
                }

                final messages = snapshot.data!;
                if (messages.length != _lastMessageCount) {
                  _lastMessageCount = messages.length;
                  _scrollToBottom();
                }

                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      '첫 쪽지를 보내 인사를 건네보세요!',
                      style: TextStyle(fontSize: 14, color: AppColors.muted),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final text = msg.text;
                    final time = msg.timeText;

                    if (msg.isSystem) {
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          text,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.blue,
                          ),
                        ),
                      );
                    }

                    final isMe = msg.senderId == widget.myId;
                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.72,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? AppColors.blue : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: isMe
                              ? null
                              : Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: isMe
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Text(
                              text,
                              style: TextStyle(
                                fontSize: 14.5,
                                color: isMe ? Colors.white : AppColors.text,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              time,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: isMe
                                    ? Colors.white.withValues(alpha: 0.75)
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: const InputDecoration(
                        hintText: '상대방에게 보낼 쪽지를 입력하세요...',
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(56, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _sending ? null : _sendMessage,
                    child: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
