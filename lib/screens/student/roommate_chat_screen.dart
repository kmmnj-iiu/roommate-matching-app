// 타이머·스트림 구독을 위해 가져온다
import 'dart:async';

// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 쪽지, 신청 기간, StudentRef 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 2단계 확정 흐름을 가져온다
import 'package:dorm_mate/screens/student/confirm_flow.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

// 두 학생 사이의 쪽지 화면 (위쪽에 확정 버튼)
class RoommateChatScreen extends StatefulWidget {
  // 내 학번
  final String myId;
  // 내 닉네임
  final String myName;
  // 상대 학번
  final String partnerId;
  // 상대 닉네임
  final String partnerName;

  // 생성자
  const RoommateChatScreen({
    // 위젯 키
    super.key,
    // 내 학번
    required this.myId,
    // 내 닉네임
    required this.myName,
    // 상대 학번
    required this.partnerId,
    // 상대 닉네임
    required this.partnerName,
  });

  // 상태 객체를 만든다
  @override
  State<RoommateChatScreen> createState() => _RoommateChatScreenState();
}

// 쪽지 화면 상태
class _RoommateChatScreenState extends State<RoommateChatScreen> {
  // 입력창 내용
  final TextEditingController _msgController = TextEditingController();
  // 목록 스크롤 위치
  final ScrollController _scrollController = ScrollController();
  // 쪽지 실시간 스트림
  late final Stream<List<ChatMessage>> _messageStream;
  // 지난번 쪽지 수 (새 쪽지면 아래로 스크롤)
  int _lastMessageCount = 0;
  // 내가 확정된 상대 (없으면 null)
  StudentRef? _confirmedPartner;
  // 신청 기간
  ApplicationPeriod? _period;
  // 수락 여부
  bool _accepted = false; // 두 사람 사이의 신청이 수락됐는지 (확정 가능 여부)
  // 확정 요청자
  String? _requestedBy; // 최종 확정을 요청한 학번 (2단계 확정)
  // 상대가 다른 사람과 확정됐는지
  bool _partnerMatchedElsewhere = false; // 상대가 다른 학생과 이미 확정됐는지

  // 내가 확정됐는지
  bool get _matched => _confirmedPartner != null;
  // 신청 기간이 끝났는지
  bool get _closed => _period != null && !_period!.isOpen;

  // 상대가 확정을 요청·승인·거절하면 바로 화면에 반영하기 위한 구독
  StreamSubscription<void>? _pairSub;
  // 다시 읽기 지연 타이머
  Timer? _reloadDebounce;
  // 전송 중 여부
  bool _sending = false; // 쪽지 전송 중 (중복 전송 방지)

  // 화면이 처음 만들어질 때
  @override
  void initState() {
    // 부모 처리
    super.initState();
    // 쪽지 스트림 준비
    _messageStream = UserStorageService.watchChatMessages(
      // 내 학번
      myId: widget.myId,
      // 상대 학번
      partnerId: widget.partnerId,
    );
    // 확정 상태 읽기
    _loadMatchState();
    // 두 사람의 신청·확정 문서 변화 구독
    _pairSub = UserStorageService.watchPairChanges(widget.partnerId).listen(
      // 바뀌면 다시 읽기 예약
      (_) => _scheduleReload(),
      // 오류는 로그만
      onError: (Object e) => debugPrint('확정 상태 구독 오류: $e'),
    );
  }

  // 문서 여러 개가 한꺼번에 바뀌어도 한 번만 다시 읽는다
  void _scheduleReload() {
    // 예약된 것 취소
    _reloadDebounce?.cancel();
    // 0.3초 뒤 다시 읽기
    _reloadDebounce = Timer(const Duration(milliseconds: 300), _loadMatchState);
  }

  // 확정 상태를 읽어 화면에 반영
  Future<void> _loadMatchState() async {
    // 시도
    try {
      // 내 확정 상대
      final confirmed = await UserStorageService.getConfirmedPartner();
      // 신청 기간
      final period = await UserStorageService.getApplicationPeriod();
      // 두 사람의 수락·확정 요청 상태
      final pair = await UserStorageService.getPairConfirmState(
        // 상대 학번
        widget.partnerId,
      );
      // 상대가 확정됐는지
      final partnerMatched = await UserStorageService.isStudentMatched(
        // 상대 학번
        widget.partnerId,
      );
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 상태 반영
      setState(() {
        // 확정 상대
        _confirmedPartner = confirmed;
        // 기간
        _period = period;
        // 수락 여부
        _accepted = pair.accepted;
        // 요청자
        _requestedBy = pair.requestedBy;
        // 상대가 나 아닌 다른 사람과 확정됐는지
        _partnerMatchedElsewhere =
            partnerMatched && confirmed?.id != widget.partnerId;
      });
      // 실패하면
    } catch (e) {
      // 로그만
      debugPrint('확정 상태 불러오기 실패: $e');
    }
  }

  // 목록 맨 아래로 스크롤
  void _scrollToBottom() {
    // 화면을 그린 다음에
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 목록이 붙어 있으면
      if (_scrollController.hasClients) {
        // 부드럽게 이동
        _scrollController.animateTo(
          // 맨 아래
          _scrollController.position.maxScrollExtent,
          // 0.2초
          duration: const Duration(milliseconds: 200),
          // 끝에서 느려지게
          curve: Curves.easeOut,
        );
      }
    });
  }

  // 쪽지 보내기: 전송이 성공한 뒤에만 입력창을 비운다 (실패하면 쓴 글이 그대로 남음)
  Future<void> _sendMessage() async {
    // 이미 보내는 중이면 무시
    if (_sending) return;
    // 입력한 원래 글
    final original = _msgController.text;
    // 앞뒤 공백 제거
    final text = original.trim();
    // 비었으면 무시
    if (text.isEmpty) return;

    // 전송 중 표시
    setState(() => _sending = true);
    // 시도
    try {
      // 쪽지 저장 (최대 15초 기다림)
      await UserStorageService.sendChatMessage(
        // 내 학번
        myId: widget.myId,
        // 내 닉네임
        myName: widget.myName,
        // 상대 학번
        partnerId: widget.partnerId,
        // 내용
        text: text,
      ).timeout(const Duration(seconds: 15));
      // 보내는 동안 글을 더 고쳤다면 지우지 않는다
      if (mounted && _msgController.text == original) _msgController.clear();
      // 시간 초과면
    } on TimeoutException {
      // 오프라인이면 Firestore가 실패 대신 대기하므로, 15초가 지나면 안내만 하고 글은 남겨 둔다
      // (연결이 돌아오면 늦게 전송될 수 있음)
      if (!mounted) return;
      // 안내
      showAppSnack(context, '전송이 확인되지 않았어요. 안 보이면 다시 보내 주세요.');
      // 그 밖의 실패
    } catch (e) {
      // 로그
      debugPrint('쪽지 전송 실패: $e');
      // 화면이 닫혔으면 끝
      if (!mounted) return;
      // 안내
      showAppSnack(context, '보내지 못했어요. 인터넷을 확인해 주세요.');
      // 성공이든 실패든
    } finally {
      // 전송 중 해제
      if (mounted) setState(() => _sending = false);
    }
  }

  // 확정 버튼을 눌렀을 때
  Future<void> _confirmFinalRoommate() async {
    // 이미 확정됐으면
    if (_matched) {
      // 안내
      showAppSnack(context, '이미 룸메이트가 확정됐어요.');
      // 끝
      return;
    }

    // 공용 확정 흐름 (요청/취소/승인·거절)
    await handleRoommateConfirm(
      // 화면
      context: context,
      // 내 학번
      myId: widget.myId,
      // 내 닉네임
      myName: widget.myName,
      // 상대 학번
      partnerId: widget.partnerId,
      // 상대 닉네임
      partnerName: widget.partnerName,
      // 요청자
      requestedBy: _requestedBy,
      // 마감 여부
      closed: _closed,
    );
    // 바뀐 상태 다시 읽기
    await _loadMatchState();
  }

  // 화면이 사라질 때 정리
  @override
  void dispose() {
    // 구독 해제
    _pairSub?.cancel();
    // 타이머 취소
    _reloadDebounce?.cancel();
    // 입력창 정리
    _msgController.dispose();
    // 스크롤 정리
    _scrollController.dispose();
    // 부모 처리
    super.dispose();
  }

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 내가 확정된 상대가 바로 이 상대인지
    final isThisPartnerConfirmed = _confirmedPartner?.id == widget.partnerId;

    // 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(
        // 제목 간격
        titleSpacing: 4,
        // Dorm Mate 제목
        title: const AppBrandTitle(),
        // 오른쪽 버튼
        actions: [
          // 오른쪽 여백
          Padding(
            // 12
            padding: const EdgeInsets.only(right: 12),
            // 확정할 수 없는 상태면 상태 칩, 아니면 확정 버튼
            child:
                (_matched ||
                    _partnerMatchedElsewhere ||
                    (_closed && _requestedBy == null) ||
                    !_accepted)
                // 상태 칩
                ? Chip(
                    // 칩 글자
                    label: Text(
                      // 상태에 따라 글자 고르기
                      _matched
                          ? (isThisPartnerConfirmed ? '매칭 확정됨' : '다른 룸메 확정됨')
                          : _partnerMatchedElsewhere
                          ? '상대 확정됨'
                          : _closed
                          ? '신청 마감'
                          : '수락 대기',
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 12
                        fontSize: 12,
                        // 굵게
                        fontWeight: FontWeight.w700,
                        // 파랑
                        color: AppColors.blue,
                      ),
                    ),
                    // 연한 파랑 배경
                    backgroundColor: AppColors.lightBlue,
                  )
                // 확정 버튼
                : FilledButton.icon(
                    // 버튼 모양
                    style: FilledButton.styleFrom(
                      // 안쪽 여백
                      padding: const EdgeInsets.symmetric(
                        // 좌우 12
                        horizontal: 12,
                        // 위아래 8
                        vertical: 8,
                      ),
                    ),
                    // 누르면 확정 흐름
                    onPressed: _confirmFinalRoommate,
                    // 악수 아이콘
                    icon: const Icon(Icons.handshake_rounded, size: 17),
                    // 버튼 글자
                    label: Text(
                      // 확정 요청 / 요청 취소 / 확정 승인
                      confirmButtonLabel(
                        // 내 학번
                        myId: widget.myId,
                        // 요청자
                        requestedBy: _requestedBy,
                      ),
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 13
                        fontSize: 13,
                        // 굵게
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ],
      ),
      // 본문
      body: Column(
        // 내용
        children: [
          // 위쪽 안내 띠
          Container(
            // 가로 꽉
            width: double.infinity,
            // 안쪽 여백
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            // 연한 파랑 배경
            color: AppColors.lightBlue,
            // 안내 글자
            child: Text(
              // 상태에 따라 안내 고르기
              _matched
                  ? (isThisPartnerConfirmed
                        ? '✅ 룸메이트로 확정됐어요.'
                        : '🔒 이미 다른 룸메이트가 확정됐어요.')
                  : _partnerMatchedElsewhere
                  ? '🔒 상대가 다른 학생과 확정됐어요.'
                  : (_closed && _requestedBy == null)
                  ? '⏰ 신청 기간이 끝나 확정할 수 없어요.'
                  : !_accepted
                  ? '💬 신청이 수락되면 확정을 요청할 수 있어요.'
                  : _requestedBy == widget.myId
                  ? '⏳ 확정 요청을 보냈어요. 승인을 기다려요.'
                  : _requestedBy == widget.partnerId
                  ? '📩 확정 요청이 왔어요. [확정 승인]을 눌러 주세요.'
                  : '💡 잘 맞으면 [확정 요청]을 눌러 보세요.',
              // 글자 모양
              style: const TextStyle(
                // 크기 13
                fontSize: 13,
                // 파랑
                color: AppColors.blue,
                // 조금 굵게
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // 남는 높이 전부
          Expanded(
            // Firestore 쪽지를 실시간으로 구독 (상대가 보낸 쪽지도 바로 표시됨)
            child: StreamBuilder<List<ChatMessage>>(
              // 쪽지 스트림
              stream: _messageStream,
              // 그리는 함수
              builder: (context, snapshot) {
                // 오류면
                if (snapshot.hasError) {
                  // 가운데 안내
                  return Center(
                    // 여백
                    child: Padding(
                      // 24
                      padding: const EdgeInsets.all(24),
                      // 오류 글자
                      child: Text(
                        // 한국어 안내
                        friendlyError(snapshot.error!),
                        // 가운데 정렬
                        textAlign: TextAlign.center,
                        // 글자 모양
                        style: const TextStyle(
                          // 크기 13
                          fontSize: 13,
                          // 회색
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  );
                }
                // 아직 데이터가 없으면
                if (!snapshot.hasData) {
                  // 빙글이
                  return const Center(
                    // 파란 빙글이
                    child: CircularProgressIndicator(color: AppColors.blue),
                  );
                }

                // 쪽지 목록
                final messages = snapshot.data!;
                // 쪽지 수가 바뀌었으면
                if (messages.length != _lastMessageCount) {
                  // 수 기억
                  _lastMessageCount = messages.length;
                  // 아래로 스크롤
                  _scrollToBottom();
                }

                // 쪽지가 없으면
                if (messages.isEmpty) {
                  // 가운데 안내
                  return const Center(
                    // 안내 글자
                    child: Text(
                      // 글자
                      '첫 인사를 건네 보세요!',
                      // 크기 14, 회색
                      style: TextStyle(fontSize: 14, color: AppColors.muted),
                    ),
                  );
                }

                // 쪽지 목록
                return ListView.builder(
                  // 스크롤 컨트롤러
                  controller: _scrollController,
                  // 여백
                  padding: const EdgeInsets.all(16),
                  // 개수
                  itemCount: messages.length,
                  // 한 줄 그리기
                  itemBuilder: (context, index) {
                    // 쪽지
                    final msg = messages[index];
                    // 내용
                    final text = msg.text;
                    // 시각 글자
                    final time = msg.timeText;

                    // 시스템 메시지면
                    if (msg.isSystem) {
                      // 가운데 안내 상자
                      return Container(
                        // 위아래 바깥 여백
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        // 안쪽 여백
                        padding: const EdgeInsets.all(12),
                        // 꾸미기
                        decoration: BoxDecoration(
                          // 흰 바탕
                          color: Colors.white,
                          // 둥근 모서리
                          borderRadius: BorderRadius.circular(12),
                          // 테두리
                          border: Border.all(color: AppColors.border),
                        ),
                        // 글자
                        child: Text(
                          // 내용
                          text,
                          // 가운데 정렬
                          textAlign: TextAlign.center,
                          // 글자 모양
                          style: const TextStyle(
                            // 크기 13
                            fontSize: 13,
                            // 굵게
                            fontWeight: FontWeight.w700,
                            // 파랑
                            color: AppColors.blue,
                          ),
                        ),
                      );
                    }

                    // 내가 보낸 쪽지인지
                    final isMe = msg.senderId == widget.myId;
                    // 내 것은 오른쪽, 상대 것은 왼쪽
                    return Align(
                      // 정렬
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      // 말풍선
                      child: Container(
                        // 아래 바깥 여백
                        margin: const EdgeInsets.only(bottom: 10),
                        // 최대 너비 제한
                        constraints: BoxConstraints(
                          // 화면 너비의 72%
                          maxWidth: MediaQuery.of(context).size.width * 0.72,
                        ),
                        // 안쪽 여백
                        padding: const EdgeInsets.symmetric(
                          // 좌우 14
                          horizontal: 14,
                          // 위아래 10
                          vertical: 10,
                        ),
                        // 꾸미기
                        decoration: BoxDecoration(
                          // 내 것은 파랑, 상대 것은 흰색
                          color: isMe ? AppColors.blue : Colors.white,
                          // 둥근 모서리
                          borderRadius: BorderRadius.circular(16),
                          // 상대 것만 테두리
                          border: isMe
                              ? null
                              : Border.all(color: AppColors.border),
                        ),
                        // 내용 + 시각
                        child: Column(
                          // 내 것은 오른쪽 정렬, 상대 것은 왼쪽 정렬
                          crossAxisAlignment: isMe
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          // 내용
                          children: [
                            // 쪽지 내용
                            Text(
                              // 글자
                              text,
                              // 글자 모양
                              style: TextStyle(
                                // 크기 15
                                fontSize: 15,
                                // 내 것은 흰 글자
                                color: isMe ? Colors.white : AppColors.text,
                                // 줄 간격
                                height: 1.35,
                              ),
                            ),
                            // 간격
                            const SizedBox(height: 4),
                            // 보낸 시각
                            Text(
                              // 글자
                              time,
                              // 글자 모양
                              style: TextStyle(
                                // 크기 11
                                fontSize: 11,
                                // 내 것은 반투명 흰색, 상대 것은 회색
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
          // 아래 입력 영역
          Container(
            // 여백
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
              // 가로 배치
              child: Row(
                // 내용
                children: [
                  // 남는 너비
                  Expanded(
                    // 입력창
                    child: TextField(
                      // 입력 내용
                      controller: _msgController,
                      // 안내 글자
                      decoration: const InputDecoration(hintText: '쪽지 입력'),
                      // 엔터로도 전송
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  // 간격
                  const SizedBox(width: 8),
                  // 보내기 버튼
                  FilledButton(
                    // 버튼 모양
                    style: FilledButton.styleFrom(
                      // 최소 크기
                      minimumSize: const Size(56, 50),
                      // 둥근 모서리
                      shape: RoundedRectangleBorder(
                        // 14
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    // 보내는 중이면 비활성
                    onPressed: _sending ? null : _sendMessage,
                    // 보내는 중이면 빙글이, 아니면 보내기 아이콘
                    child: _sending
                        ? const SizedBox(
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
                          )
                        // 보내기 아이콘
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
