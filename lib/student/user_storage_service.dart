import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import 'roommate.dart';

class RegisteredUserProfile {
  final String name;
  final String dorm;
  final String smoking;
  final String sleep;
  final String wake;
  final String firstClass;
  final List<String> dailyFirstClasses;
  final String stayInDorm;
  final int drinkingPerWeek;
  final int cleaningPerWeek;
  final String eatInRoom;
  final String callInRoom;
  final String lightSleeper;
  final String snoring;
  final List<String> rank3Priorities;

  RegisteredUserProfile({
    required this.name,
    required this.dorm,
    required this.smoking,
    required this.sleep,
    required this.wake,
    required this.firstClass,
    required this.dailyFirstClasses,
    required this.stayInDorm,
    required this.drinkingPerWeek,
    required this.cleaningPerWeek,
    required this.eatInRoom,
    required this.callInRoom,
    required this.lightSleeper,
    required this.snoring,
    required this.rank3Priorities,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'dorm': dorm,
    'smoking': smoking,
    'sleep': sleep,
    'wake': wake,
    'first_class': firstClass,
    'daily_first_classes': dailyFirstClasses,
    'stay_in_dorm': stayInDorm,
    'drinking_per_week': drinkingPerWeek,
    'cleaning_per_week': cleaningPerWeek,
    'eat_in_room': eatInRoom,
    'call_in_room': callInRoom,
    'light_sleeper': lightSleeper,
    'snoring': snoring,
    'rank3_priorities': rank3Priorities,
  };

  factory RegisteredUserProfile.fromJson(Map<String, dynamic> json) {
    final fallbackFirst = json['first_class']?.toString() ?? '09:00';

    final parsedDaily = (json['daily_first_classes'] as List?)
        ?.map((e) => e.toString())
        .toList();

    return RegisteredUserProfile(
      name: json['name']?.toString() ?? '',
      dorm: json['dorm']?.toString() ?? '101동',
      smoking: json['smoking']?.toString() ?? 'X',
      sleep: json['sleep']?.toString() ?? '00:30',
      wake: json['wake']?.toString() ?? '08:30',
      firstClass: fallbackFirst,
      dailyFirstClasses: (parsedDaily != null && parsedDaily.length == 5)
          ? parsedDaily
          : List<String>.filled(
              5,
              fallbackFirst == '오전수업 없음' ? '수업 없음' : fallbackFirst,
            ),
      stayInDorm: json['stay_in_dorm']?.toString() ?? '중간',
      drinkingPerWeek: (json['drinking_per_week'] as num?)?.toInt() ?? 1,
      cleaningPerWeek: (json['cleaning_per_week'] as num?)?.toInt() ?? 2,
      eatInRoom: json['eat_in_room']?.toString() ?? '상관없음',
      callInRoom: json['call_in_room']?.toString() ?? '상관없음',
      lightSleeper: json['light_sleeper']?.toString() ?? 'X',
      snoring: json['snoring']?.toString() ?? 'X',
      rank3Priorities:
          (json['rank3_priorities'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도'],
    );
  }

  Roommate toRoommate() {
    return Roommate.fromJson(toJson());
  }
}

/// 룸메이트 신청(likes 문서) 상태
class RequestStatus {
  static const pending = 'pending';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
}

/// 보낸/받은 룸메이트 신청 한 건
class RoommateRequest {
  final String fromUid;
  final String fromName;
  final String toName;
  final String status;

  RoommateRequest({
    required this.fromUid,
    required this.fromName,
    required this.toName,
    required this.status,
  });

  factory RoommateRequest.fromDoc(Map<String, dynamic> data) {
    return RoommateRequest(
      fromUid: data['fromUid']?.toString() ?? '',
      fromName: data['fromName']?.toString() ?? '',
      toName: data['toName']?.toString() ?? '',
      // 예전 문서에는 status 필드가 없으므로 대기 상태로 간주
      status: data['status']?.toString() ?? RequestStatus.pending,
    );
  }
}

/// 쪽지 한 건
class ChatMessage {
  static const systemSender = 'SYSTEM';

  final String sender;
  final String text;
  final DateTime? createdAt;

  ChatMessage({required this.sender, required this.text, this.createdAt});

  bool get isSystem => sender == systemSender;

  String get timeText {
    final t = createdAt ?? DateTime.now();
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }
}

/// 최종 매칭 확정 결과
enum ConfirmMatchResult {
  success,
  iAmAlreadyMatched,
  partnerAlreadyMatched,
  noProfile,
}

/// Firestore 데이터 접근 계층
///
/// 컬렉션 구조
/// - users/{uid}               : 학생 프로필 (+ matchedWith: 확정된 상대 이름)
/// - likes/{fromUid}_{toName}  : 룸메이트 신청 (status: pending / accepted / rejected)
/// - chats/{pairKey}/messages  : 두 사람 사이의 쪽지 (pairKey = 이름 2개를 정렬해 '__'로 연결)
/// - matches/{이름}             : 최종 확정 정보. 확정 시 두 사람 모두에게 문서가 생김
class UserStorageService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  static CollectionReference<Map<String, dynamic>> get _likes =>
      _db.collection('likes');
  static CollectionReference<Map<String, dynamic>> get _matches =>
      _db.collection('matches');

  // Firebase 익명 로그인 및 UID 확인
  static Future<String> _ensureSignedInUid() async {
    final current = _auth.currentUser;
    if (current != null) {
      return current.uid;
    }
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }

  // 두 사람의 이름으로 항상 같은 채팅방 ID를 만든다 (A-B, B-A 모두 같은 방)
  static String _pairKey(String a, String b) {
    final names = [a.trim(), b.trim()]..sort();
    return names.join('__');
  }

  // ---------------------------------------------------------------------------
  // 프로필
  // ---------------------------------------------------------------------------

  // 내 프로필 불러오기
  static Future<RegisteredUserProfile?> getMyProfile() async {
    final uid = await _ensureSignedInUid();
    final doc = await _users.doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      return null;
    }
    try {
      return RegisteredUserProfile.fromJson(doc.data()!);
    } catch (_) {
      return null;
    }
  }

  // 내 프로필 저장하기 (merge: 매칭 확정 정보 같은 다른 필드는 유지)
  static Future<void> saveMyProfile(RegisteredUserProfile profile) async {
    final uid = await _ensureSignedInUid();
    final data = profile.toJson()
      ..['uid'] = uid
      ..['updatedAt'] = FieldValue.serverTimestamp();
    await _users.doc(uid).set(data, SetOptions(merge: true));
  }

  // 초기화: 내 프로필, 내가 보낸 신청, 내 매칭 확정 정보 삭제
  static Future<void> clearMyProfile() async {
    final uid = await _ensureSignedInUid();
    final profile = await getMyProfile();

    if (profile != null && profile.name.isNotEmpty) {
      final myName = profile.name;
      final myMatch = await _matches.doc(myName).get();
      if (myMatch.exists) {
        final partner = myMatch.data()?['partnerName']?.toString();
        await myMatch.reference.delete();
        if (partner != null && partner.isNotEmpty) {
          // 상대의 확정 정보도 나를 가리키고 있을 때만 함께 해제
          final partnerMatch = await _matches.doc(partner).get();
          if (partnerMatch.data()?['partnerName'] == myName) {
            await partnerMatch.reference.delete();
          }
        }
      }
    }

    await _users.doc(uid).delete();

    final myLikes = await _likes.where('fromUid', isEqualTo: uid).get();
    for (final doc in myLikes.docs) {
      await doc.reference.delete();
    }
  }

  // ---------------------------------------------------------------------------
  // 룸메이트 신청 (likes)
  // ---------------------------------------------------------------------------

  // 내가 신청한 상대 이름 목록 (추천 화면의 하트 표시용)
  static Future<Set<String>> getLikedRoommates() async {
    final sent = await getSentRequests();
    return sent.map((r) => r.toName).where((n) => n.isNotEmpty).toSet();
  }

  // 내가 보낸 신청 목록 (상대의 수락/거절 상태 포함)
  static Future<List<RoommateRequest>> getSentRequests() async {
    final uid = await _ensureSignedInUid();
    final snap = await _likes.where('fromUid', isEqualTo: uid).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where((r) => r.toName.isNotEmpty)
        .toList();
  }

  // 룸메이트 신청 보내기 또는 취소 (토글)
  static Future<Set<String>> toggleLikedRoommate(String targetName) async {
    await ensureNotMatched();
    final uid = await _ensureSignedInUid();
    final myProfile = await getMyProfile();
    final docRef = _likes.doc('${uid}_$targetName');

    final snap = await docRef.get();
    if (snap.exists) {
      await docRef.delete();
    } else {
      await docRef.set({
        'fromUid': uid,
        'fromName': myProfile?.name ?? '익명 사용자',
        'toName': targetName,
        'status': RequestStatus.pending,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return getLikedRoommates();
  }

  // 다른 학생이 나에게 보낸 신청 목록 (거절한 신청은 제외)
  static Future<List<RoommateRequest>> getReceivedRequests() async {
    final profile = await getMyProfile();
    if (profile == null || profile.name.isEmpty) return [];

    final snap = await _likes.where('toName', isEqualTo: profile.name).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where((r) => r.status != RequestStatus.rejected)
        .toList();
  }

  // 받은 신청 수락 또는 거절
  static Future<void> respondReceivedRequest(
    RoommateRequest request,
    bool accept,
  ) async {
    await _ensureSignedInUid();
    await _likes.doc('${request.fromUid}_${request.toName}').update({
      'status': accept ? RequestStatus.accepted : RequestStatus.rejected,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // 쪽지 (chats)
  // ---------------------------------------------------------------------------

  // 상대방과의 쪽지를 실시간으로 받아오기
  static Stream<List<ChatMessage>> watchChatMessages({
    required String myName,
    required String partnerName,
  }) {
    return _db
        .collection('chats')
        .doc(_pairKey(myName, partnerName))
        .collection('messages')
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) {
            final data = d.data();
            return ChatMessage(
              sender: data['sender']?.toString() ?? '',
              text: data['text']?.toString() ?? '',
              createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
            );
          }).toList(),
        );
  }

  // 쪽지 보내기 (sender에 ChatMessage.systemSender를 넣으면 시스템 메시지)
  static Future<void> sendChatMessage({
    required String myName,
    required String partnerName,
    required String sender,
    required String text,
  }) async {
    final uid = await _ensureSignedInUid();
    final chatRef = _db.collection('chats').doc(_pairKey(myName, partnerName));

    await chatRef.set({
      'members': [myName, partnerName],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await chatRef.collection('messages').add({
      'sender': sender,
      'senderUid': uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // 최종 매칭 확정 (matches)
  // ---------------------------------------------------------------------------

  // 나와 확정된 룸메이트 이름 (없으면 null)
  static Future<String?> getConfirmedPartner() async {
    final profile = await getMyProfile();
    if (profile == null || profile.name.isEmpty) return null;
    final doc = await _matches.doc(profile.name).get();
    return doc.data()?['partnerName']?.toString();
  }

  // 이미 룸메이트가 확정된 학생이면 예외를 던진다 (추천·신청 기능 차단용)
  static Future<void> ensureNotMatched() async {
    final partner = await getConfirmedPartner();
    if (partner != null) {
      throw Exception(
        '이미 $partner님과 최종 룸메이트로 확정되어 추천과 신청 기능을 이용할 수 없습니다.',
      );
    }
  }

  // 최종 룸메이트 확정
  // - 두 사람 모두 matches 문서를 만들어 양쪽 앱에서 확정 상태가 보이게 한다.
  // - 트랜잭션으로 둘 중 한 명이라도 이미 다른 사람과 확정됐으면 실패시킨다.
  // - 프로필은 삭제하지 않고, 확정된 사람은 추천 후보(loadAllCandidates)에서 제외된다.
  static Future<ConfirmMatchResult> confirmMatch(String partnerName) async {
    final uid = await _ensureSignedInUid();
    final profile = await getMyProfile();
    if (profile == null || profile.name.isEmpty) {
      return ConfirmMatchResult.noProfile;
    }
    final myName = profile.name;

    // 상대가 실제 가입한 사용자라면 uid를 함께 기록
    final partnerUserSnap = await _users
        .where('name', isEqualTo: partnerName)
        .limit(1)
        .get();
    final partnerUid = partnerUserSnap.docs.isEmpty
        ? null
        : partnerUserSnap.docs.first.id;

    final myRef = _matches.doc(myName);
    final partnerRef = _matches.doc(partnerName);

    return _db.runTransaction<ConfirmMatchResult>((tx) async {
      final mine = await tx.get(myRef);
      final theirs = await tx.get(partnerRef);

      final myPartner = mine.data()?['partnerName'];
      final theirPartner = theirs.data()?['partnerName'];

      if (myPartner != null && myPartner != partnerName) {
        return ConfirmMatchResult.iAmAlreadyMatched;
      }
      if (theirPartner != null && theirPartner != myName) {
        return ConfirmMatchResult.partnerAlreadyMatched;
      }

      final now = FieldValue.serverTimestamp();
      tx.set(myRef, {
        'name': myName,
        'uid': uid,
        'partnerName': partnerName,
        'partnerUid': partnerUid,
        'confirmedBy': uid,
        'confirmedAt': now,
      });
      tx.set(partnerRef, {
        'name': partnerName,
        'uid': partnerUid,
        'partnerName': myName,
        'partnerUid': uid,
        'confirmedBy': uid,
        'confirmedAt': now,
      });
      tx.set(_users.doc(uid), {
        'matchedWith': partnerName,
      }, SetOptions(merge: true));
      return ConfirmMatchResult.success;
    });
  }

  // ---------------------------------------------------------------------------
  // 추천 후보
  // ---------------------------------------------------------------------------

  // JSON 파일과 Firestore에서 룸메이트 후보 불러오기 (이미 확정된 사람은 제외)
  static Future<List<Roommate>> loadAllCandidates({
    bool includeMatched = false,
  }) async {
    await _ensureSignedInUid();

    final raw = await rootBundle.loadString('assets/roommates.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    final List<Roommate> baseList = decoded
        .map((e) => Roommate.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    final snap = await _users.get();
    final existingNames = baseList.map((e) => e.name).toSet();
    final List<Roommate> merged = [...baseList];

    for (final doc in snap.docs) {
      final Roommate candidate;
      try {
        candidate = Roommate.fromJson(doc.data());
      } catch (_) {
        continue; // 필드가 빠진 문서는 건너뜀
      }
      if (candidate.name.isNotEmpty &&
          !existingNames.contains(candidate.name)) {
        merged.add(candidate);
        existingNames.add(candidate.name);
      }
    }

    if (includeMatched) return merged;

    final matchedNames = (await _matches.get()).docs.map((d) => d.id).toSet();
    return merged.where((r) => !matchedNames.contains(r.name)).toList();
  }
}
