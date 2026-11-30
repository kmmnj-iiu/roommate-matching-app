import 'package:flutter/material.dart';
import 'clean_ui.dart';
import 'user_storage_service.dart';

/// 룸메이트 신청 현황, 받은 신청 알림, 1:1 쪽지함 화면
class RoommateStatusScreen extends StatefulWidget {
  const RoommateStatusScreen({super.key});

  @override
  State<RoommateStatusScreen> createState() => _RoommateStatusScreenState();
}

class _RoommateStatusScreenState extends State<RoommateStatusScreen> {
  bool _loading = true;
  String _myName = '나';
  bool _isMatched = false;
  String? _confirmedPartner;

  Set<String> _sentRequests = {};
  List<Map<String, dynamic>> _receivedRequests = [];

  @override
  void initState() {
    super.initState();
    _loadAllStatus();
  }

  Future<void> _loadAllStatus() async {
    setState(() => _loading = true);
    try {
      final profile = await UserStorageService.getMyProfile();
      final liked = await UserStorageService.getLikedRoommates();
      final matchedPartner = await UserStorageService.getConfirmedPartner();
      final received = await UserStorageService.getReceivedRequests();

      if (!mounted) return;
      setState(() {
        if (profile != null) _myName = profile.name;
        _sentRequests = liked;
        _confirmedPartner = matchedPartner;
        _isMatched = matchedPartner != null;
        _receivedRequests = received;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancelSentRequest(String targetName) async {
    final updated = await UserStorageService.toggleLikedRoommate(targetName);
    if (!mounted) return;
    setState(() => _sentRequests = updated);
  }

  Future<void> _respondReceivedRequest(String senderName, bool accept) async {
    await UserStorageService.respondReceivedRequest(senderName, accept);
    await _loadAllStatus();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          accept
              ? '$senderName님의 신청을 수락했습니다. 쪽지로 대화를 나눠보세요!'
              : '$senderName님의 신청을 거절했습니다.',
        ),
      ),
    );
  }

  void _openChatWith(String partnerName) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoommateChatScreen(
          myName: _myName,
          partnerName: partnerName,
          isAlreadyMatched: _isMatched,
          onMatchConfirmed: () async {
            await _loadAllStatus();
          },
        ),
      ),
    );
    await _loadAllStatus();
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
          : RefreshIndicator(
        onRefresh: _loadAllStatus,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                              '$_confirmedPartner님과 최종 룸메이트 매칭 완료!',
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
                        '매칭이 확정되어 내 프로필은 다른 사용자에게 노출되지 않도록 자동 삭제되었습니다. 쪽지 기록은 아래에서 계속 확인할 수 있습니다.',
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
                          onPressed: () =>
                              _openChatWith(_confirmedPartner!),
                          icon: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18),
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
                      style:
                      TextStyle(fontSize: 13, color: AppColors.muted),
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
                        final sender = req['name'] ?? '알 수 없음';
                        final info = req['info'] ?? '';
                        final status = req['status'] ?? 'pending';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '$sender님의 신청',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.text,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: status == 'accepted'
                                          ? AppColors.lightBlue
                                          : const Color(0xFFFFF8E1),
                                      borderRadius:
                                      BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      status == 'accepted'
                                          ? '수락됨'
                                          : '확인 대기',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: status == 'accepted'
                                            ? AppColors.blue
                                            : const Color(0xFFF57C00),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (info.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  info,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              if (status == 'accepted')
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.blue,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        _openChatWith(sender),
                                    icon: const Icon(
                                        Icons.mail_outline_rounded,
                                        size: 18),
                                    label: const Text('쪽지 보내기'),
                                  ),
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            _respondReceivedRequest(
                                                sender, false),
                                        child: const Text('거절'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.blue,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () =>
                                            _respondReceivedRequest(
                                                sender, true),
                                        child: const Text('수락하고 쪽지하기'),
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
                          '내가 신청한 룸메이트 현황 (${_sentRequests.length}명)',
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
                      '상대방에게 쪽지를 보내 생활 패턴을 조율하고 최종 룸메이트를 확정할 수 있습니다.',
                      style:
                      TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    if (_sentRequests.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          '아직 룸메이트 신청을 보낸 상대가 없습니다.\n학생 추천 화면에서 마음에 드는 후보에게 신청해보세요!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppColors.muted,
                            height: 1.45,
                          ),
                        ),
                      )
                    else
                      ..._sentRequests.map((name) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.lightBlue,
                                child: Text(
                                  name.isNotEmpty ? name[0] : '?',
                                  style: const TextStyle(
                                    color: AppColors.blue,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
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
                                    const SizedBox(height: 2),
                                    const Text(
                                      '신청 완료 · 쪽지 대화 가능',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.blue,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.blue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                ),
                                onPressed: () => _openChatWith(name),
                                icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 16),
                                label: const Text('쪽지'),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: '신청 취소',
                                onPressed: () => _cancelSentRequest(name),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.muted,
                                  size: 20,
                                ),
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

class RoommateChatScreen extends StatefulWidget {
  final String myName;
  final String partnerName;
  final bool isAlreadyMatched;
  final VoidCallback onMatchConfirmed;

  const RoommateChatScreen({
    super.key,
    required this.myName,
    required this.partnerName,
    required this.isAlreadyMatched,
    required this.onMatchConfirmed,
  });

  @override
  State<RoommateChatScreen> createState() => _RoommateChatScreenState();
}

class _RoommateChatScreenState extends State<RoommateChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _matched = false;

  @override
  void initState() {
    super.initState();
    _matched = widget.isAlreadyMatched;
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    final msgs = await UserStorageService.getChatMessages(widget.partnerName);
    if (!mounted) return;
    setState(() => _messages = msgs);
    _scrollToBottom();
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

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();

    await UserStorageService.sendChatMessage(
      partnerName: widget.partnerName,
      sender: widget.myName,
      text: text,
    );
    await _loadMessages();
  }

  Future<void> _confirmFinalRoommate() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '최종 룸메이트 확정',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '${widget.partnerName}님과 서로 합의하여 최종 룸메이트가 되시겠습니까?\n\n'
              '확정 시 다른 사람에게 추천되지 않도록 내 등록 프로필 정보가 앱에서 자동 삭제되며, 지금까지 나눈 쪽지 기록은 유지됩니다.',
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
            child: const Text('최종 룸메이트 확정'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await UserStorageService.confirmMatchAndDeleteMyProfile(widget.partnerName);

    await UserStorageService.sendChatMessage(
      partnerName: widget.partnerName,
      sender: 'SYSTEM',
      text: '🎉 ${widget.myName}님과 ${widget.partnerName}님이 최종 룸메이트로 확정되었습니다. (내 프로필 정보 자동 비공개/삭제 완료)',
    );

    if (!mounted) return;
    setState(() => _matched = true);
    widget.onMatchConfirmed();
    await _loadMessages();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('최종 룸메이트 확정 완료! 내 프로필 정보가 자동 삭제되었습니다.'),
      ),
    );
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            child: _matched
                ? const Chip(
              label: Text(
                '매칭 확정됨',
                style: TextStyle(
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
                    horizontal: 12, vertical: 8),
              ),
              onPressed: _confirmFinalRoommate,
              icon: const Icon(Icons.handshake_rounded, size: 17),
              label: const Text(
                '룸메 확정',
                style:
                TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
            child: const Text(
              '💡 대화를 통해 생활 패턴을 확인한 후, 우측 상단 [룸메 확정] 버튼을 누르면 내 프로필이 자동 삭제됩니다.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.blue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? const Center(
              child: Text(
                '첫 쪽지를 보내 인사를 건네보세요!',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            )
                : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final sender = msg['sender'] ?? '';
                final text = msg['text'] ?? '';
                final time = msg['time'] ?? '';

                if (sender == 'SYSTEM') {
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

                final isMe = sender == widget.myName;
                return Align(
                  alignment:
                  isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.72,
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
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
                    onPressed: _sendMessage,
                    child: const Icon(Icons.send_rounded),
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