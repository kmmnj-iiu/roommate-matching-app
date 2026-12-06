import 'dart:async';

import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/confirm_flow.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 두 학생의 쪽지 화면. 오른쪽 위 버튼으로 최종 확정 요청·취소·승인을 하고,
/// 상대의 확정 진행 상태가 바뀌면 바로 반영한다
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
  late Stream<List<ChatMessage>> _messageStream;
  int _lastMessageCount = 0;
  StudentRef? _confirmedPartner;
  ApplicationPeriod? _period;
  bool _accepted = false; // 두 사람 사이의 신청이 수락됐는지 (확정 가능 여부)
  String? _requestedBy; // 최종 확정을 요청한 학번 (2단계 확정)
  bool _partnerMatchedElsewhere = false; // 상대가 다른 학생과 이미 확정됐는지

  // 상대가 확정을 요청·승인·거절하면 바로 화면에 반영하기 위한 구독
  StreamSubscription<void>? _pairSub;
  Timer? _reloadDebounce;
  bool _sending = false; // 쪽지 전송 중 (중복 전송 방지)

  bool get _matched => _confirmedPartner != null;
  bool get _closed => _period != null && !_period!.isOpen;
  bool get _isThisPartnerConfirmed => _confirmedPartner?.id == widget.partnerId;

  /// 확정 버튼 대신 보여줄 상태 칩 문구. null이면 확정 버튼을 보여준다
  String? get _statusChipText {
    if (_matched) return _isThisPartnerConfirmed ? '매칭 확정됨' : '다른 룸메 확정됨';
    if (_partnerMatchedElsewhere) return '상대 확정됨';
    if (_closed && _requestedBy == null) return '신청 마감';
    if (!_accepted) return _closed ? '신청 마감' : '수락 대기';
    return null;
  }

  /// 대화 위 파란 안내 띠 문구 (지금 할 수 있는 일)
  String get _guideText {
    final partner = widget.partnerName;
    if (_matched) {
      return _isThisPartnerConfirmed
          ? '✅ $partner님과 최종 룸메이트로 확정되었습니다.'
          : '🔒 이미 ${_confirmedPartner?.name}님과 룸메이트가 확정되어 추가 확정은 불가합니다.';
    }
    if (_partnerMatchedElsewhere) {
      return '🔒 $partner님은 이미 다른 학생과 룸메이트가 확정됐어요. 이전 쪽지는 계속 볼 수 있어요.';
    }
    if (_closed && _requestedBy == null) {
      return '⏰ 신청 기간이 끝나 룸메이트 확정은 할 수 없어요. 쪽지는 계속 주고받을 수 있어요.';
    }
    if (!_accepted) {
      return '💬 신청이 수락되면 확정 요청을 보낼 수 있어요. 그 전에도 쪽지로 생활 패턴을 이야기해 보세요.';
    }
    if (_requestedBy == widget.myId) {
      return '⏳ 확정 요청을 보냈어요. $partner님이 승인하면 최종 룸메이트로 확정돼요.';
    }
    if (_requestedBy == widget.partnerId) {
      return '📩 $partner님이 최종 확정을 요청했어요. 우측 상단 [확정 승인]에서 승인하거나 거절할 수 있어요.';
    }
    return '💡 대화로 생활 패턴을 확인한 뒤, 우측 상단 [확정 요청]을 보내세요. 상대가 승인하면 최종 확정돼요.';
  }

  void _showSnack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  // 두 사람의 쪽지를 실시간으로 구독한다 (불러오기 실패 후 '다시 시도'에서도 사용)
  Stream<List<ChatMessage>> _watchMessages() =>
      UserStorageService.watchChatMessages(
        myId: widget.myId,
        partnerId: widget.partnerId,
      );

  @override
  void initState() {
    super.initState();
    _messageStream = _watchMessages();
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

  /// 확정 상태(내 확정 상대, 신청 기간, 두 사람의 수락·확정 요청, 상대의 확정 여부)를 다시 읽는다
  Future<void> _loadMatchState() async {
    try {
      final (confirmed, period, pair, partnerMatched) = await (
        UserStorageService.getConfirmedPartner(),
        UserStorageService.getApplicationPeriod(),
        UserStorageService.getPairConfirmState(widget.partnerId),
        UserStorageService.isStudentMatched(widget.partnerId),
      ).wait;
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
      _showSnack(
        '전송이 확인되지 않았어요. 연결이 돌아오면 늦게 전송될 수 있으니, 잠시 뒤 대화에 나타나지 않으면 다시 보내 주세요.',
      );
    } catch (e) {
      debugPrint('쪽지 전송 실패: $e');
      if (!mounted) return;
      _showSnack('쪽지를 보내지 못했어요. 인터넷 연결을 확인한 뒤 다시 보내 주세요. (쓴 글은 그대로 남아 있어요)');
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

  /// 쪽지 한 건: 시스템 안내는 가운데 상자, 내 쪽지는 오른쪽 파란 말풍선, 상대 쪽지는 왼쪽 흰 말풍선
  Widget _buildMessage(ChatMessage msg) {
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
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.blue : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: isMe ? null : Border.all(color: AppColors.border),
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
  }

  @override
  Widget build(BuildContext context) {
    final chipText = _statusChipText;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Text(
          '${widget.partnerName}님과의 쪽지',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: chipText != null
                ? Chip(
                    label: Text(
                      chipText,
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
              _guideText,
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
                  return ErrorRetryView(
                    title: '쪽지를 불러오지 못했어요',
                    message: friendlyError(snapshot.error!),
                    onRetry: () =>
                        setState(() => _messageStream = _watchMessages()),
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
                  itemBuilder: (context, index) =>
                      _buildMessage(messages[index]),
                );
              },
            ),
          ),

          BottomBar(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
                    minimumSize: const Size(56, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _sending ? null : _sendMessage,
                  child: _sending
                      ? const ButtonSpinner()
                      : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
