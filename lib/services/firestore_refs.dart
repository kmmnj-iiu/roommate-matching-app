import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore 컬렉션·문서 위치를 한곳에 모아 둔다 (학생·선생님·체류 분석 서비스가 같이 쓴다).
/// 이름을 바꾸면 firestore.rules와 tools/demo_accounts.py도 같이 바꿔야 한다.
abstract final class FirestoreRefs {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// 학생 프로필 (문서 id = Firebase uid)
  static CollectionReference<Map<String, dynamic>> get users =>
      _db.collection('users');

  /// 룸메이트 신청 (문서 id = '보낸 학번_받은 학번')
  static CollectionReference<Map<String, dynamic>> get likes =>
      _db.collection('likes');

  /// 최종 확정 (문서 id = 학번)
  static CollectionReference<Map<String, dynamic>> get matches =>
      _db.collection('matches');

  /// 쪽지방 (문서 id = 두 학번을 정렬해 '__'로 이은 값)
  static CollectionReference<Map<String, dynamic>> get chats =>
      _db.collection('chats');

  /// 한 쪽지방의 메시지
  static CollectionReference<Map<String, dynamic>> messages(String pairKey) =>
      chats.doc(pairKey).collection('messages');

  /// GPS 체류 AI 분석 결과 (문서 id = 학번)
  static CollectionReference<Map<String, dynamic>> get stayAnalysis =>
      _db.collection('stay_analysis');

  /// 신청 기간 설정 (deadline)
  static DocumentReference<Map<String, dynamic>> get applicationSettings =>
      _db.collection('settings').doc('application');
}
