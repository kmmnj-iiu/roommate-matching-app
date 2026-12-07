// 비동기 도구를 가져온다
import 'dart:async';

// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 신청·기간·StudentRef 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 2단계 확정 흐름을 가져온다
import 'package:dorm_mate/screens/student/confirm_flow.dart';
// 신청 취소(확인 창 포함)를 가져온다
import 'package:dorm_mate/screens/student/request_actions.dart';
// 학생 프로필 시트를 가져온다
import 'package:dorm_mate/screens/student/student_profile_sheet.dart';
// 쪽지 화면을 가져온다
import 'package:dorm_mate/screens/student/roommate_chat_screen.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 신청 카드 위젯을 가져온다
import 'package:dorm_mate/screens/student/request_cards.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 룸메이트 신청 현황, 받은 신청 알림, 1:1 쪽지함 화면
class RoommateStatusScreen extends StatefulWidget {
  // 생성자
  const RoommateStatusScreen({super.key});

  // 상태 객체를 만든다
  @override
  State<RoommateStatusScreen> createState() => _RoommateStatusScreenState();
}

// 신청 현황 화면 상태
class _RoommateStatusScreenState extends State<RoommateStatusScreen> {
  // 불러오는 중인지
  bool _loading = true;
  // 프로필이 있는지
  bool _hasProfile = true;
  // 오류 문구
  String? _error;
  // 내 학번
  String _myId = '';
  // 내 닉네임
  String _myName = '나';
  // 확정된 상대
  StudentRef? _confirmedPartner;
  // 신청 기간
  ApplicationPeriod? _period;

  // 보낸 신청
  List<RoommateRequest> _sentRequests = [];
  // 받은 신청
  List<RoommateRequest> _receivedRequests = [];
  // 학번 → 프로필 (카드에 나오는 학생들)
  Map<String, Roommate> _candidateProfiles = {};

  // 내가 확정됐는지
  bool get _isMatched => _confirmedPartner != null;
  // 신청 기간이 끝났는지
  bool get _closed => _period != null && !_period!.isOpen;

  // 서로 신청한 경우(A→B, B→A)는 '받은 신청' 카드 하나로 합쳐 보여준다
  Map<String, RoommateRequest> get _sentById => {
    // 보낸 신청을 상대 학번으로 찾게
    for (final r in _sentRequests) r.toId: r,
  };
  // 나에게 신청한 학번들
  Set<String> get _receivedFromIds => {
    // 받은 신청의 보낸 사람
    for (final r in _receivedRequests) r.fromId,
  };
  // 받은 신청에 합쳐지지 않은 보낸 신청만 '보낸 신청' 목록에 보여준다
  List<RoommateRequest> get _visibleSent =>
      // 상대가 나에게도 신청한 경우는 뺀다
      _sentRequests.where((r) => !_receivedFromIds.contains(r.toId)).toList();

  // 화면이 처음 만들어질 때
  @override
  void initState() {
    // 부모 처리
    super.initState();
    // 전체 불러오기
    _loadAllStatus();
  }

  // 신청·확정·기간·프로필을 모두 불러온다
  Future<void> _loadAllStatus() async {
    // 불러오는 중 표시
    setState(() {
      // 진행 중
      _loading = true;
      // 오류 지우기
      _error = null;
    });
    // 시도
    try {
      // 내 프로필
      final profile = await UserStorageService.getMyProfile();
      // 프로필이 없으면
      if (profile == null || profile.name.isEmpty) {
        // 화면이 닫혔으면 끝
        if (!mounted) return;
        // '프로필 먼저' 화면
        setState(() {
          // 프로필 없음
          _hasProfile = false;
          // 끝
          _loading = false;
        });
        // 끝
        return;
      }

      // 서로 상관없는 조회는 동시에 한다
      final results = await Future.wait<Object?>([
        // 신청 기간
        UserStorageService.getApplicationPeriod(),
        // 보낸 신청
        UserStorageService.getSentRequests(),
        // 확정 상대
        UserStorageService.getConfirmedPartner(),
        // 받은 신청
        UserStorageService.getReceivedRequests(),
      ]);
      // 기간
      final period = results[0] as ApplicationPeriod;
      // 보낸 신청
      final sent = results[1] as List<RoommateRequest>;
      // 확정 상대
      final matchedPartner = results[2] as StudentRef?;
      // 받은 신청
      final received = results[3] as List<RoommateRequest>;

      // 카드에 보여줄 학생(보낸·받은 신청 상대, 확정된 상대)의 프로필만 불러온다
      final profileMap = await UserStorageService.loadProfilesByIds([
        // 보낸 신청 상대
        for (final r in sent) r.toId,
        // 받은 신청 보낸 사람
        for (final r in received) r.fromId,
        // 확정 상대 (있을 때만)
        ?matchedPartner?.id,
      ]);

      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 반영
      setState(() {
        // 프로필 있음
        _hasProfile = true;
        // 내 학번
        _myId = profile.studentId;
        // 기간
        _period = period;
        // 내 닉네임
        _myName = profile.displayName;
        // 보낸 신청
        _sentRequests = sent;
        // 확정 상대
        _confirmedPartner = matchedPartner;
        // 받은 신청
        _receivedRequests = received;
        // 프로필들
        _candidateProfiles = profileMap;
        // 끝
        _loading = false;
      });
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 오류 화면
      setState(() {
        // 오류 문구
        _error = friendlyError(e);
        // 끝
        _loading = false;
      });
    }
  }

  // 아래 안내 띄우기
  void _showSnack(String text) {
    // 화면이 닫혔으면 무시
    if (!mounted) return;
    // 안내
    showAppSnack(context, text);
  }

  // 마감 안내
  void _showClosedWarning() {
    // 안내
    _showSnack('신청 기간이 끝났어요.');
  }

  // 내가 보낸 신청 취소
  Future<void> _cancelSentRequest(String targetId, String targetName) async {
    // 이미 확정됐으면
    if (_isMatched) {
      // 안내
      _showAlreadyMatchedWarning();
      // 끝
      return;
    }
    // 마감이면
    if (_closed) {
      // 안내
      _showClosedWarning();
      // 끝
      return;
    }
    // 시도
    try {
      // 신청 토글 (수락된 신청이면 확인 창)
      final updated = await toggleRoommateRequest(
        // 화면
        context,
        // 상대 학번
        targetId: targetId,
        // 상대 닉네임
        targetName: targetName,
      );
      // 그만뒀으면 끝
      if (updated == null) return; // 확인 창에서 그만둠
      // 안내
      _showSnack('신청을 취소했어요.');
      // 실패하면
    } catch (e) {
      // 안내
      _showSnack(friendlyError(e));
    }
    // 다시 읽기
    await _loadAllStatus();
  }

  // 받은 신청 수락/거절
  Future<void> _respondReceivedRequest(
    // 신청
    RoommateRequest request,
    // 수락이면 true
    bool accept,
  ) async {
    // 이미 확정됐으면
    if (_isMatched) {
      // 안내
      _showAlreadyMatchedWarning();
      // 끝
      return;
    }
    // 마감 후 수락은 막는다 (거절은 가능)
    if (accept && _closed) {
      // 안내
      _showClosedWarning();
      // 끝
      return;
    }
    // 시도
    try {
      // 수락/거절 저장
      await UserStorageService.respondReceivedRequest(request, accept);
      // 수락이면
      if (accept) {
        // 쪽지방에 시스템 안내
        await UserStorageService.sendChatMessage(
          // 내 학번
          myId: _myId,
          // 내 닉네임
          myName: _myName,
          // 상대 학번
          partnerId: request.fromId,
          // 시스템 메시지
          system: true,
          // 내용
          text: '$_myName님이 신청을 수락했어요.',
        );
      }
      // 실패하면
    } catch (e) {
      // 안내
      _showSnack(friendlyError(e));
      // 다시 읽기
      await _loadAllStatus();
      // 끝
      return;
    }
    // 다시 읽기
    await _loadAllStatus();
    // 결과 안내
    _showSnack(accept ? '신청을 수락했어요.' : '신청을 거절했어요.');
  }

  // 이미 확정 안내
  void _showAlreadyMatchedWarning() {
    // 안내
    _showSnack('이미 룸메이트가 확정됐어요.');
  }

  // 확정 버튼 처리
  Future<void> _confirmPartnerDirectly(
    // 상대 학번
    String partnerId,
    // 상대 닉네임
    String partnerName,
    // 확정 요청자
    String? requestedBy,
  ) async {
    // 이미 확정됐으면
    if (_isMatched) {
      // 안내
      _showAlreadyMatchedWarning();
      // 끝
      return;
    }
    // 마감 후에도 내가 보낸 요청 취소·받은 요청 거절은 할 수 있다
    if (_closed && requestedBy == null) {
      // 안내
      _showClosedWarning();
      // 끝
      return;
    }

    // 공용 확정 흐름
    final changed = await handleRoommateConfirm(
      // 화면
      context: context,
      // 내 학번
      myId: _myId,
      // 내 닉네임
      myName: _myName,
      // 상대 학번
      partnerId: partnerId,
      // 상대 닉네임
      partnerName: partnerName,
      // 요청자
      requestedBy: requestedBy,
      // 마감 여부
      closed: _closed,
    );
    // 바뀌었으면
    if (changed) {
      // 다시 읽기
      await _loadAllStatus();
    }
  }

  // 쪽지 화면 열기
  void _openChatWith(String partnerId, String partnerName) async {
    // 쪽지 화면으로
    await Navigator.of(context).push(
      // 화면 전환
      MaterialPageRoute(
        // 쪽지 화면
        builder: (_) => RoommateChatScreen(
          // 내 학번
          myId: _myId,
          // 내 닉네임
          myName: _myName,
          // 상대 학번
          partnerId: partnerId,
          // 상대 닉네임
          partnerName: partnerName,
        ),
      ),
    );
    // 돌아오면 다시 읽기
    await _loadAllStatus();
  }

  // 학생 프로필을 모달로 보여준다 (신청 카드를 눌렀을 때)
  void _openProfile(String studentId) {
    // 그 학생 프로필
    final student = _candidateProfiles[studentId];
    // 없으면
    if (student == null) {
      // 안내
      _showSnack('등록된 프로필 정보가 없어요.');
      // 끝
      return;
    }
    // 프로필 시트
    showStudentProfileSheet(context, student);
  }

  // 프로필을 등록하지 않은 상태로 들어온 경우
  Widget _buildNoProfileView() {
    // 가운데
    return Center(
      // 여백
      child: Padding(
        // 28
        padding: const EdgeInsets.all(28),
        // 세로 배치
        child: Column(
          // 내용만큼만
          mainAxisSize: MainAxisSize.min,
          // 내용
          children: [
            // 사람 추가 아이콘
            const Icon(
              // 아이콘
              Icons.person_add_alt_1_rounded,
              // 크기
              size: 48,
              // 파랑
              color: AppColors.blue,
            ),
            // 간격
            const SizedBox(height: 14),
            // 제목
            const Text(
              // 글자
              '먼저 프로필을 등록해 주세요',
              // 글자 모양
              style: TextStyle(
                // 크기 18
                fontSize: 18,
                // 아주 굵게
                fontWeight: FontWeight.w800,
                // 기본 글자색
                color: AppColors.text,
              ),
            ),
            // 간격
            const SizedBox(height: 8),
            // 설명
            const Text(
              // 글자
              '프로필을 등록하면 신청과 쪽지를 쓸 수 있어요.',
              // 가운데 정렬
              textAlign: TextAlign.center,
              // 글자 모양
              style: TextStyle(
                // 크기 14
                fontSize: 14,
                // 회색
                color: AppColors.muted,
                // 줄 간격
                height: 1.45,
              ),
            ),
            // 간격
            const SizedBox(height: 20),
            // 돌아가기 버튼
            FilledButton(
              // 누르면 닫기
              onPressed: () => Navigator.of(context).pop(),
              // 글자
              child: const Text('첫 화면으로 돌아가기'),
            ),
          ],
        ),
      ),
    );
  }

  // 불러오기 실패 화면
  Widget _buildErrorView() => ErrorStateView(
    // 제목
    title: '불러오지 못했어요.',
    // 설명
    message: _error ?? '',
    // 다시 시도
    onRetry: _loadAllStatus,
  );

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(titleSpacing: 8, title: const AppBrandTitle()),
      // 로딩 / 프로필 없음 / 오류 / 본문
      body: _loading
          ? const Center(
              // 빙글이
              child: CircularProgressIndicator(color: AppColors.blue),
            )
          : !_hasProfile
          ? _buildNoProfileView()
          : _error != null
          ? _buildErrorView()
          // 당겨서 새로고침
          : RefreshIndicator(
              // 당기면 다시 읽기
              onRefresh: _loadAllStatus,
              // 스크롤 본문
              child: SingleChildScrollView(
                // 내용이 짧아도 당길 수 있게
                physics: const AlwaysScrollableScrollPhysics(),
                // 여백
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                // 세로 배치
                child: Column(
                  // 가로 꽉
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  // 내용
                  children: [
                    // 마감됐고 확정 전이면
                    if (_closed && !_isMatched) ...[
                      // 노란 안내
                      WarningBanner(
                        // 글자
                        '신청 기간이 끝났어요. 쪽지만 볼 수 있어요.',
                        // 크기 13
                        fontSize: 13,
                        // 안쪽 여백
                        padding: 16,
                        // 모서리
                        radius: 16,
                        // 줄 간격
                        lineHeight: 1.45,
                      ),
                      // 간격
                      const SizedBox(height: 18),
                    ],
                    // 확정됐으면
                    if (_isMatched && _confirmedPartner != null) ...[
                      // 매칭 완료 상자
                      Container(
                        // 안쪽 여백
                        padding: const EdgeInsets.all(16),
                        // 꾸미기
                        decoration: BoxDecoration(
                          // 연한 파랑
                          color: AppColors.lightBlue,
                          // 둥근 모서리
                          borderRadius: BorderRadius.circular(16),
                          // 테두리
                          border: Border.all(
                            // 반투명 파랑
                            color: AppColors.blue.withValues(alpha: 0.4),
                          ),
                        ),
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
                                // 인증 아이콘
                                const Icon(
                                  // 아이콘
                                  Icons.verified_rounded,
                                  // 파랑
                                  color: AppColors.blue,
                                  // 크기
                                  size: 22,
                                ),
                                // 간격
                                const SizedBox(width: 8),
                                // 남는 너비
                                Expanded(
                                  // 제목
                                  child: Text(
                                    // '이름님과 매칭 완료!'
                                    '${_confirmedPartner!.name}님과 매칭 완료!',
                                    // 글자 모양
                                    style: const TextStyle(
                                      // 크기 16
                                      fontSize: 16,
                                      // 아주 굵게
                                      fontWeight: FontWeight.w800,
                                      // 파랑
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // 간격
                            const SizedBox(height: 12),
                            // 가로 꽉
                            SizedBox(
                              // 너비 최대
                              width: double.infinity,
                              // 쪽지 버튼
                              child: FilledButton.icon(
                                // 버튼 모양
                                style: FilledButton.styleFrom(
                                  // 둥근 모서리
                                  shape: RoundedRectangleBorder(
                                    // 12
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                // 누르면 쪽지 화면
                                onPressed: () => _openChatWith(
                                  // 상대 학번
                                  _confirmedPartner!.id,
                                  // 상대 이름
                                  _confirmedPartner!.name,
                                ),
                                // 말풍선 아이콘
                                icon: const Icon(
                                  // 아이콘
                                  Icons.chat_bubble_outline_rounded,
                                  // 크기
                                  size: 18,
                                ),
                                // 글자
                                label: const Text('룸메이트와 쪽지'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // 간격
                      const SizedBox(height: 18),
                    ],
                    // 받은 신청 카드
                    WhitePanel(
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
                              // 종 아이콘
                              const Icon(
                                // 아이콘
                                Icons.notifications_active_rounded,
                                // 알림색
                                color: AppColors.notice,
                                // 크기
                                size: 20,
                              ),
                              // 간격
                              const SizedBox(width: 8),
                              // 남는 너비
                              Expanded(
                                // 제목
                                child: Text(
                                  // '받은 신청 (n건)'
                                  '받은 신청 (${_receivedRequests.length}건)',
                                  // 글자 모양
                                  style: const TextStyle(
                                    // 크기 17
                                    fontSize: 17,
                                    // 아주 굵게
                                    fontWeight: FontWeight.w800,
                                    // 기본 글자색
                                    color: AppColors.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // 간격
                          const SizedBox(height: 12),
                          // 받은 신청이 없으면
                          if (_receivedRequests.isEmpty)
                            // 빈 안내 상자
                            Container(
                              // 가로 꽉
                              width: double.infinity,
                              // 위아래 여백
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              // 꾸미기
                              decoration: BoxDecoration(
                                // 회색 바탕
                                color: AppColors.background,
                                // 둥근 모서리
                                borderRadius: BorderRadius.circular(12),
                              ),
                              // 안내 글자
                              child: const Text(
                                // 글자
                                '아직 받은 신청이 없어요.',
                                // 가운데 정렬
                                textAlign: TextAlign.center,
                                // 글자 모양
                                style: TextStyle(
                                  // 크기 14
                                  fontSize: 14,
                                  // 회색
                                  color: AppColors.muted,
                                ),
                              ),
                            )
                          // 있으면 카드들
                          else
                            // 신청마다
                            ..._receivedRequests.map((req) {
                              // 보낸 사람 학번
                              final senderId = req.fromId;
                              // 학생끼리는 닉네임만 보인다 (예전 신청에 남은 이름 대신 최신 닉네임)
                              final sender =
                                  _candidateProfiles[senderId]?.displayName ??
                                  req.fromName;
                              // 나도 이 학생에게 신청했으면 두 신청을 합쳐서 판단한다
                              final mySent = _sentById[senderId];
                              // 서로 신청했는지
                              final isMutual = mySent != null;
                              // 둘 중 하나라도 수락됐는지
                              final isAccepted =
                                  req.status == RequestStatus.accepted ||
                                  mySent?.status == RequestStatus.accepted;
                              // 확정 요청자 (둘 중 있는 것)
                              final requestedBy =
                                  req.confirmRequestedBy ??
                                  mySent?.confirmRequestedBy;
                              // 이 학생이 내 확정 상대인지
                              final isThisPartnerConfirmed =
                                  _confirmedPartner?.id == senderId;

                              // 받은 신청 카드
                              return ReceivedRequestCard(
                                // 닉네임
                                sender: sender,
                                // 서로 신청
                                isMutual: isMutual,
                                // 수락됨
                                isAccepted: isAccepted,
                                // 요청자
                                requestedBy: requestedBy,
                                // 확정 상대
                                isConfirmedPartner: isThisPartnerConfirmed,
                                // 내 학번
                                myId: _myId,
                                // 내가 확정됐는지
                                isMatched: _isMatched,
                                // 마감
                                closed: _closed,
                                // 카드 누르면 프로필
                                onOpenProfile: () => _openProfile(senderId),
                                // 내가 보낸 신청 취소
                                onCancelMine: () =>
                                    _cancelSentRequest(senderId, sender),
                                // 수락/거절
                                onRespond: (accept) =>
                                    _respondReceivedRequest(req, accept),
                                // 쪽지
                                onChat: () => _openChatWith(senderId, sender),
                                // 확정
                                onConfirm: () => _confirmPartnerDirectly(
                                  // 상대 학번
                                  senderId,
                                  // 닉네임
                                  sender,
                                  // 요청자
                                  requestedBy,
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    // 간격
                    const SizedBox(height: 16),
                    // 보낸 신청 카드
                    WhitePanel(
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
                              // 보내기 아이콘
                              const Icon(
                                // 아이콘
                                Icons.send_rounded,
                                // 파랑
                                color: AppColors.blue,
                                // 크기
                                size: 19,
                              ),
                              // 간격
                              const SizedBox(width: 8),
                              // 남는 너비
                              Expanded(
                                // 제목
                                child: Text(
                                  // '보낸 신청 (n명)'
                                  '보낸 신청 (${_visibleSent.length}명)',
                                  // 글자 모양
                                  style: const TextStyle(
                                    // 크기 17
                                    fontSize: 17,
                                    // 아주 굵게
                                    fontWeight: FontWeight.w800,
                                    // 기본 글자색
                                    color: AppColors.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // 간격
                          const SizedBox(height: 12),
                          // 보여줄 보낸 신청이 없으면
                          if (_visibleSent.isEmpty)
                            // 빈 안내 상자
                            Container(
                              // 가로 꽉
                              width: double.infinity,
                              // 위아래 여백
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              // 꾸미기
                              decoration: BoxDecoration(
                                // 회색 바탕
                                color: AppColors.background,
                                // 둥근 모서리
                                borderRadius: BorderRadius.circular(12),
                              ),
                              // 안내 글자
                              child: Text(
                                // 아예 없으면 / 서로 신청이라 위에 있으면
                                _sentRequests.isEmpty
                                    ? '아직 보낸 신청이 없어요.'
                                    : '서로 신청한 경우는 위에 함께 보여요.',
                                // 가운데 정렬
                                textAlign: TextAlign.center,
                                // 글자 모양
                                style: TextStyle(
                                  // 크기 14
                                  fontSize: 14,
                                  // 회색
                                  color: AppColors.muted,
                                  // 줄 간격
                                  height: 1.45,
                                ),
                              ),
                            )
                          // 있으면 카드들
                          else
                            // 신청마다
                            ..._visibleSent.map((req) {
                              // 상대 학번
                              final targetId = req.toId;
                              // 상대 닉네임 (최신 프로필 우선)
                              final name =
                                  _candidateProfiles[targetId]?.displayName ??
                                  req.toName;
                              // 이 학생이 내 확정 상대인지
                              final isThisPartnerConfirmed =
                                  _confirmedPartner?.id == targetId;
                              // 거절됐는지
                              final isRejected =
                                  req.status == RequestStatus.rejected;
                              // 수락됐는지
                              final isAccepted =
                                  req.status == RequestStatus.accepted;
                              // 둘 중 한 명이 다른 학생과 확정되어 자동 종료된 신청
                              final isClosedRequest =
                                  req.status == RequestStatus.closed;
                              // 확정 요청자
                              final requestedBy = req.confirmRequestedBy;
                              // 상대가 수락한 신청만 최종 확정(요청·승인)할 수 있음.
                              // 마감 후에는 이미 있는 요청의 취소·거절만 가능
                              final canConfirm =
                                  isAccepted &&
                                  !_isMatched &&
                                  (!_closed || requestedBy != null);
                              // 확정 버튼 글자 (상태별)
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
                              // 상태 설명 글자 (상태별)
                              final statusText = isThisPartnerConfirmed
                                  ? '확정 완료'
                                  : isClosedRequest
                                  ? (_isMatched
                                        ? '내 룸메이트가 정해져 종료됐어요'
                                        : '상대가 다른 학생과 확정됐어요')
                                  : isRejected
                                  ? '상대가 거절했어요'
                                  : isAccepted
                                  ? (requestedBy == null
                                        ? '상대가 수락했어요'
                                        : requestedBy == _myId
                                        ? '수락 대기 중'
                                        : '상대가 확정을 요청했어요')
                                  : '확정 대기 중';

                              // 보낸 신청 카드
                              return SentRequestCard(
                                // 닉네임
                                name: name,
                                // 상태 글자
                                statusText: statusText,
                                // 버튼 글자
                                confirmLabel: confirmLabel,
                                // 확정 가능
                                canConfirm: canConfirm,
                                // 확정 상대
                                isConfirmedPartner: isThisPartnerConfirmed,
                                // 거절됨
                                isRejected: isRejected,
                                // 자동 종료됨
                                isClosedRequest: isClosedRequest,
                                // 내가 확정됐는지
                                isMatched: _isMatched,
                                // 마감
                                closed: _closed,
                                // 카드 누르면 프로필
                                onOpenProfile: () => _openProfile(targetId),
                                // 취소
                                onCancel: () =>
                                    _cancelSentRequest(targetId, name),
                                // 쪽지
                                onChat: () => _openChatWith(targetId, name),
                                // 확정
                                onConfirm: () => _confirmPartnerDirectly(
                                  // 상대 학번
                                  targetId,
                                  // 닉네임
                                  name,
                                  // 요청자
                                  requestedBy,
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
