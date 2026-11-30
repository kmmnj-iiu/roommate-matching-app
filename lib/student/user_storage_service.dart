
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

  factory RegisteredUserProfile.fromJson(
      Map<String, dynamic> json,
      ) {
    final fallbackFirst =
        json['first_class']?.toString() ?? '09:00';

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
      dailyFirstClasses:
      (parsedDaily != null && parsedDaily.length == 5)
          ? parsedDaily
          : List<String>.filled(
        5,
        fallbackFirst == '오전수업 없음'
            ? '수업 없음'
            : fallbackFirst,
      ),
      stayInDorm: json['stay_in_dorm']?.toString() ?? '중간',
      drinkingPerWeek:
      (json['drinking_per_week'] as num?)?.toInt() ?? 1,
      cleaningPerWeek:
      (json['cleaning_per_week'] as num?)?.toInt() ?? 2,
      eatInRoom: json['eat_in_room']?.toString() ?? '상관없음',
      callInRoom: json['call_in_room']?.toString() ?? '상관없음',
      lightSleeper: json['light_sleeper']?.toString() ?? 'X',
      snoring: json['snoring']?.toString() ?? 'X',
      rank3Priorities: (json['rank3_priorities'] as List?)
          ?.map((e) => e.toString())
          .toList() ??
          const [
            '잠귀 예민도',
            '코골이 여부',
            '청소 빈도',
            '방 안 식사',
            '방 안 통화',
            '음주 빈도',
          ],
    );
  }

  Roommate toRoommate() {
    return Roommate.fromJson(toJson());
  }
}

class UserStorageService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 받은 룸메이트 신청 목록
  static final List<Map<String, dynamic>> _receivedRequests = [
    {
      'name': '최유진',
      'info': '101동 · 비흡연 · 취침 00:00 · 기상 08:00',
      'status': 'pending',
    },
  ];

  // 상대방별 채팅 기록
  static final Map<String, List<Map<String, dynamic>>> _chatHistory = {};

  // 최종 확정된 룸메이트
  static String? _confirmedPartner;

  // Firebase 익명 로그인 및 UID 확인
  static Future<String> _ensureSignedInUid() async {
    final current = _auth.currentUser;

    if (current != null) {
      return current.uid;
    }

    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }

  // 내 프로필 불러오기
  static Future<RegisteredUserProfile?> getMyProfile() async {
    final uid = await _ensureSignedInUid();

    final doc = await _db.collection('users').doc(uid).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    try {
      return RegisteredUserProfile.fromJson(doc.data()!);
    } catch (_) {
      return null;
    }
  }

  // 내 프로필 저장하기
  static Future<void> saveMyProfile(
      RegisteredUserProfile profile,
      ) async {
    final uid = await _ensureSignedInUid();

    final data = profile.toJson()
      ..['uid'] = uid
      ..['updatedAt'] = FieldValue.serverTimestamp();

    await _db.collection('users').doc(uid).set(data);
  }

  // 내 프로필 및 내가 보낸 좋아요 삭제
  static Future<void> clearMyProfile() async {
    final uid = await _ensureSignedInUid();

    await _db.collection('users').doc(uid).delete();

    final myLikes = await _db
        .collection('likes')
        .where('fromUid', isEqualTo: uid)
        .get();

    for (final doc in myLikes.docs) {
      await doc.reference.delete();
    }
  }

  // 내가 좋아요한 룸메이트 목록 가져오기
  static Future<Set<String>> getLikedRoommates() async {
    final uid = await _ensureSignedInUid();

    final snap = await _db
        .collection('likes')
        .where('fromUid', isEqualTo: uid)
        .get();

    return snap.docs
        .map((d) => d.data()['toName']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();
  }

  // 룸메이트 좋아요 추가 또는 취소
  static Future<Set<String>> toggleLikedRoommate(
      String targetName,
      ) async {
    final uid = await _ensureSignedInUid();
    final myProfile = await getMyProfile();

    final docId = '${uid}_$targetName';
    final docRef = _db.collection('likes').doc(docId);

    final snap = await docRef.get();

    if (snap.exists) {
      await docRef.delete();
    } else {
      await docRef.set({
        'fromUid': uid,
        'fromName': myProfile?.name ?? '익명 사용자',
        'toName': targetName,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    return getLikedRoommates();
  }

  // 받은 룸메이트 신청 목록 가져오기
  static Future<List<Map<String, dynamic>>> getReceivedRequests() async {
    return _receivedRequests
        .map((request) => Map<String, dynamic>.from(request))
        .toList();
  }

  // 받은 신청 수락 또는 거절
  static Future<void> respondReceivedRequest(
      String senderName,
      bool accept,
      ) async {
    final idx = _receivedRequests.indexWhere(
          (element) => element['name'] == senderName,
    );

    if (idx != -1) {
      if (accept) {
        _receivedRequests[idx]['status'] = 'accepted';
      } else {
        _receivedRequests.removeAt(idx);
      }
    }
  }

  // 특정 상대방과의 채팅 메시지 가져오기
  static Future<List<Map<String, dynamic>>> getChatMessages(
      String partnerName,
      ) async {
    return (_chatHistory[partnerName] ?? [])
        .map((message) => Map<String, dynamic>.from(message))
        .toList();
  }

  // 채팅 메시지 전송
  static Future<void> sendChatMessage({
    required String partnerName,
    required String sender,
    required String text,
  }) async {
    final now = DateTime.now();

    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';

    _chatHistory.putIfAbsent(partnerName, () => []);

    _chatHistory[partnerName]!.add({
      'sender': sender,
      'text': text,
      'time': timeStr,
    });
  }

  // 현재 확정된 룸메이트 가져오기
  static Future<String?> getConfirmedPartner() async {
    return _confirmedPartner;
  }

  // 최종 매칭 확정 및 내 프로필 삭제
  static Future<bool> confirmMatchAndDeleteMyProfile(
      String partnerName,
      ) async {
    // 이미 다른 사람과 매칭된 경우
    if (_confirmedPartner != null &&
        _confirmedPartner != partnerName) {
      return false;
    }

    try {
      _confirmedPartner = partnerName;

      await clearMyProfile();

      return true;
    } catch (e) {
      // 프로필 삭제에 실패한 경우
      _confirmedPartner = null;
      return false;
    }
  }

  // JSON 파일과 Firestore에서 룸메이트 후보 불러오기
  static Future<List<Roommate>> loadAllCandidates() async {
    await _ensureSignedInUid();

    final raw = await rootBundle.loadString(
      'assets/roommates.json',
    );

    final decoded = jsonDecode(raw) as List<dynamic>;

    final List<Roommate> baseList = decoded
        .map(
          (e) => Roommate.fromJson(
        Map<String, dynamic>.from(e as Map),
      ),
    )
        .toList();

    final snap = await _db.collection('users').get();

    final existingNames = baseList.map((e) => e.name).toSet();

    final List<Roommate> merged = [...baseList];

    for (final doc in snap.docs) {
      final candidate = Roommate.fromJson(doc.data());

      if (candidate.name.isNotEmpty &&
          !existingNames.contains(candidate.name)) {
        merged.add(candidate);
        existingNames.add(candidate.name);
      }
    }

    return merged;
  }
}
