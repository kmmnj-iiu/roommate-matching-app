part of '../user_storage_service.dart';

/// 쪽지 (chats)
abstract final class _Chats {
  // 두 사람의 학번으로 항상 같은 채팅방 ID를 만든다 (A-B, B-A 모두 같은 방)
  static String chatPairKey(String a, String b) {
    final ids = [a.trim(), b.trim()]..sort();
    return ids.join('__');
  }

  // 상대방과의 쪽지를 실시간으로 받아오기
  static Stream<List<ChatMessage>> watchChatMessages({
    required String myId,
    required String partnerId,
  }) {
    return FirestoreRefs.messages(chatPairKey(myId, partnerId))
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) {
            final data = d.data();
            return ChatMessage(
              senderId: data['senderId']?.toString() ?? '',
              senderName: data['senderName']?.toString() ?? '',
              text: data['text']?.toString() ?? '',
              createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
            );
          }).toList(),
        );
  }

  // 쪽지 보내기 (system: true 이면 시스템 메시지로 보냄)
  static Future<void> sendChatMessage({
    required String myId,
    required String myName,
    required String partnerId,
    required String text,
    bool system = false,
  }) async {
    final uid = _requireUid();
    await addChatMessage(
      idA: myId,
      idB: partnerId,
      senderId: system ? ChatMessage.systemSender : myId,
      senderName: system ? ChatMessage.systemSender : myName,
      senderUid: uid,
      text: text,
    );
  }

  // 두 사람의 쪽지방에 메시지 한 건을 저장한다 (학생 쪽지와 선생님 배정 안내 공용).
  // 쪽지방 문서(members, lastMessage)도 함께 갱신한다. 로그인 확인은 부르는 쪽에서 한다.
  static Future<void> addChatMessage({
    required String idA,
    required String idB,
    required String senderId,
    required String senderName,
    String? senderUid,
    required String text,
  }) async {
    final key = chatPairKey(idA, idB);
    final chatRef = FirestoreRefs.chats.doc(key);
    await chatRef.set({
      'members': [idA, idB],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await FirestoreRefs.messages(key).add({
      'senderId': senderId,
      'senderName': senderName,
      'senderUid': senderUid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
