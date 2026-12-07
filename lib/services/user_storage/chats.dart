// 이 파일은 user_storage_service.dart의 일부(part)다
part of '../user_storage_service.dart';

/// 쪽지 (chats)
abstract final class _Chats {
  // 두 사람의 학번으로 항상 같은 채팅방 ID를 만든다 (A-B, B-A 모두 같은 방)
  static String chatPairKey(String a, String b) {
    // 두 학번의 앞뒤 공백을 지우고 정렬한다 (순서가 달라도 결과가 같도록)
    final ids = [a.trim(), b.trim()]..sort();
    // '__'로 이어 붙인 값이 방 ID
    return ids.join('__');
  }

  // 상대방과의 쪽지를 실시간으로 받아오기
  static Stream<List<ChatMessage>> watchChatMessages({
    // 내 학번
    required String myId,
    // 상대 학번
    required String partnerId,
  }) {
    // 두 사람의 쪽지방 메시지 컬렉션에서
    return FirestoreRefs.messages(chatPairKey(myId, partnerId))
        // 보낸 시간 순으로 정렬해서
        .orderBy('createdAt')
        // 바뀔 때마다 새 결과를 받는다
        .snapshots()
        // 받은 문서 묶음을 ChatMessage 목록으로 바꾼다
        .map(
          // 문서 하나하나를
          (snap) => snap.docs.map((d) {
            // 문서 내용
            final data = d.data();
            // 메시지 객체로 만든다
            return ChatMessage(
              // 보낸 사람 학번 (없으면 빈 글자)
              senderId: data['senderId']?.toString() ?? '',
              // 보낸 사람 닉네임
              senderName: data['senderName']?.toString() ?? '',
              // 내용
              text: data['text']?.toString() ?? '',
              // 서버 시간 (방금 보낸 메시지는 아직 null일 수 있다)
              createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
            );
            // 리스트로 모은다
          }).toList(),
        );
  }

  // 쪽지 보내기 (system: true 이면 시스템 메시지로 보냄)
  static Future<void> sendChatMessage({
    // 내 학번
    required String myId,
    // 내 닉네임
    required String myName,
    // 상대 학번
    required String partnerId,
    // 보낼 내용
    required String text,
    // 시스템 안내 메시지인지
    bool system = false,
  }) async {
    // 로그인했는지 확인하고 uid를 받는다
    final uid = _requireUid();
    // 실제 저장은 공용 함수가 한다
    await addChatMessage(
      // 한쪽 학번
      idA: myId,
      // 다른 쪽 학번
      idB: partnerId,
      // 시스템 메시지면 보낸 사람을 'SYSTEM'으로
      senderId: system ? ChatMessage.systemSender : myId,
      // 이름도 마찬가지
      senderName: system ? ChatMessage.systemSender : myName,
      // 실제로 쓴 계정 uid (기록용)
      senderUid: uid,
      // 내용
      text: text,
    );
  }

  // 두 사람의 쪽지방에 메시지 한 건을 저장한다 (학생 쪽지와 선생님 배정 안내 공용).
  // 쪽지방 문서(members, lastMessage)도 함께 갱신한다. 로그인 확인은 부르는 쪽에서 한다.
  static Future<void> addChatMessage({
    // 한쪽 학번
    required String idA,
    // 다른 쪽 학번
    required String idB,
    // 보낸 사람 학번 (또는 'SYSTEM')
    required String senderId,
    // 보낸 사람 이름
    required String senderName,
    // 보낸 계정 uid (선생님 익명 계정일 수도 있다)
    String? senderUid,
    // 내용
    required String text,
  }) async {
    // 쪽지방 ID
    final key = chatPairKey(idA, idB);
    // 쪽지방 문서 위치
    final chatRef = FirestoreRefs.chats.doc(key);
    // 쪽지방 문서에 참여자와 마지막 메시지를 저장한다 (merge: 다른 필드는 유지)
    await chatRef.set({
      // 두 사람 학번
      'members': [idA, idB],
      // 마지막 메시지 내용
      'lastMessage': text,
      // 갱신 시각 (서버 시간)
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    // 메시지 컬렉션에 새 문서를 추가한다
    await FirestoreRefs.messages(key).add({
      // 보낸 사람 학번
      'senderId': senderId,
      // 보낸 사람 이름
      'senderName': senderName,
      // 보낸 계정 uid
      'senderUid': senderUid,
      // 내용
      'text': text,
      // 보낸 시각 (서버 시간)
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
