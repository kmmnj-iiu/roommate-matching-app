import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import 'dorm_stay_service.dart';
import 'error_messages.dart';
import 'roommate.dart';

class RegisteredUserProfile {
  final String studentId; // 학번 (로그인 계정에서 결정되며 수정 불가)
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
    required this.studentId,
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
    'student_id': studentId,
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
      studentId: json['student_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      dorm: Roommate.normalizeDorm(json['dorm']),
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

/// 학번 + 이름 한 쌍 (학번이 식별자, 이름은 화면 표시용)
class StudentRef {
  final String id;
  final String name;

  const StudentRef({required this.id, required this.name});
}

/// 룸메이트 신청(likes 문서) 상태
class RequestStatus {
  static const pending = 'pending';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  // 둘 중 한 명이 다른 학생과 확정되어 자동으로 종료된 신청
  static const closed = 'closed';
}

/// 보낸/받은 룸메이트 신청 한 건
class RoommateRequest {
  final String fromId;
  final String fromName;
  final String toId;
  final String toName;
  final String status;

  /// 최종 확정을 요청한 학번 (2단계 확정의 1단계). 요청이 없으면 null
  final String? confirmRequestedBy;

  RoommateRequest({
    required this.fromId,
    required this.fromName,
    required this.toId,
    required this.toName,
    required this.status,
    this.confirmRequestedBy,
  });

  factory RoommateRequest.fromDoc(Map<String, dynamic> data) {
    return RoommateRequest(
      fromId: data['fromId']?.toString() ?? '',
      fromName: data['fromName']?.toString() ?? '',
      toId: data['toId']?.toString() ?? '',
      toName: data['toName']?.toString() ?? '',
      // status 필드가 없는 문서는 대기 상태로 간주
      status: data['status']?.toString() ?? RequestStatus.pending,
      confirmRequestedBy: data['confirmRequestedBy']?.toString(),
    );
  }
}

/// 쪽지 한 건
class ChatMessage {
  static const systemSender = 'SYSTEM';

  final String senderId; // 보낸 사람 학번 (시스템 메시지는 'SYSTEM')
  final String senderName;
  final String text;
  final DateTime? createdAt;

  ChatMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    this.createdAt,
  });

  bool get isSystem => senderId == systemSender;

  String get timeText {
    final t = createdAt ?? DateTime.now();
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }
}

/// 학생이 고른 매칭 방식 (users 문서의 matching_preference 필드에 저장)
class MatchingPreference {
  static const choose = 'choose'; // 추천을 보고 직접 고를게요 (기본값)
  static const auto = 'auto'; // 기숙사에서 AI로 자동 매칭해 주세요
}

/// 학생의 현재 매칭 상태
/// - matched 는 matches 컬렉션 기준으로 판단한다 (따로 저장하지 않음)
enum StudentMatchStatus {
  choosing, // 직접 선택 중
  autoRequested, // 자동 매칭 희망
  matched, // 확정됨
}

extension StudentMatchStatusLabel on StudentMatchStatus {
  String get label {
    switch (this) {
      case StudentMatchStatus.choosing:
        return '직접 선택 중';
      case StudentMatchStatus.autoRequested:
        return '자동 매칭 희망';
      case StudentMatchStatus.matched:
        return '확정됨';
    }
  }
}

/// 룸메이트 신청 기간 (settings/application 문서의 deadline 필드)
class ApplicationPeriod {
  /// 신청 마감 시각. null 이면 마감일이 아직 정해지지 않은 것(신청 가능)
  final DateTime? deadline;

  const ApplicationPeriod({this.deadline});

  bool get isOpen => deadline == null || DateTime.now().isBefore(deadline!);

  /// 예: "12월 15일 (화) 23:59"
  String get deadlineText {
    final d = deadline;
    if (d == null) return '마감일 미정';
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.month}월 ${d.day}일 (${weekdays[d.weekday - 1]}) $hh:$mm';
  }

  /// 예: "D-3", "D-DAY", "마감" (마감일이 없으면 빈 문자열)
  String get dDayText {
    final d = deadline;
    if (d == null) return '';
    if (!isOpen) return '마감';
    final now = DateTime.now();
    final days = DateTime(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    return days == 0 ? 'D-DAY' : 'D-$days';
  }
}

/// 상대가 이미 수락한 신청을 확인 없이 취소하려 할 때 던진다.
/// 화면은 확인 창을 띄운 뒤 confirmCancelAccepted: true로 다시 호출한다.
class AcceptedRequestCancelException implements UserFacingException {
  final String targetName;

  AcceptedRequestCancelException(this.targetName);

  @override
  String toString() => '$targetName님이 이미 수락한 신청이에요. 취소하려면 한 번 더 확인해 주세요.';
}

/// 최종 매칭 확정(승인) 결과
enum ConfirmMatchResult {
  success,
  iAmAlreadyMatched,
  partnerAlreadyMatched,
  notAccepted, // 두 사람 사이에 수락된 신청이 없음
  notRequested, // 상대가 확정을 요청하지 않았음 (요청한 사람은 스스로 승인할 수 없음)
  noProfile,
}

/// 최종 확정 요청(1단계) 결과
enum ConfirmRequestResult {
  requested,
  alreadyRequested, // 내가 이미 요청함 (상대 승인 대기)
  partnerRequested, // 상대가 먼저 요청함 → 내가 승인하면 됨
  iAmAlreadyMatched,
  partnerAlreadyMatched,
  notAccepted,
}

/// 두 사람 사이의 확정 진행 상태
class PairConfirmState {
  final bool accepted; // 두 사람 사이의 신청이 수락됐는지
  final String? requestedBy; // 확정을 요청한 학번 (없으면 null)

  const PairConfirmState({required this.accepted, this.requestedBy});
}

/// Firestore 데이터 접근 계층
///
/// 로그인: 학번 + 비밀번호 (Firebase Auth 이메일/비밀번호 방식.
///         학번을 `<학번>@student.roomfit.app` 형태의 내부용 이메일로 바꿔서 사용)
///
/// 컬렉션 구조 (모든 연결은 이름이 아니라 학번으로 한다)
/// - users/{uid}                 : 학생 프로필 (student_id 포함, + matchedWith: 확정된 상대 학번)
/// - likes/{fromId}_{toId}       : 룸메이트 신청 (status: pending / accepted / rejected)
/// - chats/{pairKey}/messages    : 두 사람 사이의 쪽지 (pairKey = 학번 2개를 정렬해 '__'로 연결)
/// - matches/{학번}               : 최종 확정 정보. 확정 시 두 사람 모두에게 문서가 생김
class UserStorageService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const _emailDomain = 'student.roomfit.app';

  /// 테스트 모드: `flutter run --dart-define=USE_SEED_DATA=true` 로 실행하면
  /// assets/roommates.json 의 샘플 학생 60명을 추천 후보에 포함한다.
  /// 기본값(false)에서는 실제 가입한 학생만 후보가 된다.
  static const bool useSeedData = bool.fromEnvironment('USE_SEED_DATA');

  static bool _isSampleId(String studentId) =>
      Roommate.isSampleId(studentId);

  static CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  static CollectionReference<Map<String, dynamic>> get _likes =>
      _db.collection('likes');
  static CollectionReference<Map<String, dynamic>> get _matches =>
      _db.collection('matches');
  static DocumentReference<Map<String, dynamic>> get _applicationSettings =>
      _db.collection('settings').doc('application');

  // ---------------------------------------------------------------------------
  // 로그인 (학번 + 비밀번호)
  // ---------------------------------------------------------------------------

  static String _emailFor(String studentId) => '$studentId@$_emailDomain';

  /// 학번 형식 검사 (숫자 6~12자리). 문제가 없으면 null, 있으면 안내 문구.
  static String? validateStudentId(String studentId) {
    if (!RegExp(r'^\d{6,12}$').hasMatch(studentId)) {
      return '학번은 숫자 6~12자리로 입력해 주세요.';
    }
    return null;
  }

  /// 학번으로 로그인한 상태인지 (예전 익명 로그인 세션은 로그인으로 보지 않음)
  static bool get isSignedIn {
    final user = _auth.currentUser;
    return user != null && !user.isAnonymous && currentStudentId != null;
  }

  /// 로그인한 학생의 학번 (로그인 전이면 null)
  static String? get currentStudentId {
    final email = _auth.currentUser?.email;
    if (email == null || !email.endsWith('@$_emailDomain')) return null;
    return email.substring(0, email.indexOf('@'));
  }

  static Future<void> signUp(String studentId, String password) async {
    await _signOutAnonymous();
    await _auth.createUserWithEmailAndPassword(
      email: _emailFor(studentId),
      password: password,
    );
  }

  static Future<void> signIn(String studentId, String password) async {
    await _signOutAnonymous();
    await _auth.signInWithEmailAndPassword(
      email: _emailFor(studentId),
      password: password,
    );
  }

  static Future<void> signOut() => _auth.signOut();

  static Future<void> _signOutAnonymous() async {
    if (_auth.currentUser?.isAnonymous ?? false) {
      await _auth.signOut();
    }
  }

  /// Firebase 로그인 오류를 학생에게 보여줄 한국어 문구로 바꾼다
  static String authErrorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return '이미 가입된 학번입니다. 로그인해 주세요.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'invalid-login-credentials':
          return '학번 또는 비밀번호가 올바르지 않습니다.';
        case 'weak-password':
          return '비밀번호는 6자 이상으로 입력해 주세요.';
        case 'too-many-requests':
          return '시도가 너무 많습니다. 잠시 후 다시 시도해 주세요.';
        case 'network-request-failed':
          return '네트워크 연결을 확인해 주세요.';
        case 'operation-not-allowed':
          return 'Firebase 콘솔에서 이메일/비밀번호 로그인이 꺼져 있습니다. 관리자에게 문의해 주세요.';
      }
      return '로그인 오류: ${error.message ?? error.code}';
    }
    return '로그인 오류: $error';
  }

  // 로그인 확인 후 uid 반환 (로그인 전이면 예외)
  static String _requireUid() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw Exception('학번으로 로그인한 뒤 이용해 주세요.');
    }
    return user.uid;
  }

  // 로그인 확인 후 내 학번 반환 (로그인 전이면 예외)
  static String _requireStudentId() {
    _requireUid();
    final id = currentStudentId;
    if (id == null) {
      throw Exception('학번으로 로그인한 뒤 이용해 주세요.');
    }
    return id;
  }

  // 두 사람의 학번으로 항상 같은 채팅방 ID를 만든다 (A-B, B-A 모두 같은 방)
  static String chatPairKey(String a, String b) {
    final ids = [a.trim(), b.trim()]..sort();
    return ids.join('__');
  }

  // ---------------------------------------------------------------------------
  // 프로필
  // ---------------------------------------------------------------------------

  // 내 프로필 불러오기 (로그인 전이거나 프로필이 없으면 null)
  static Future<RegisteredUserProfile?> getMyProfile() async {
    if (!isSignedIn) return null;
    final uid = _requireUid();
    final doc = await _users.doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      return null;
    }
    try {
      final profile = RegisteredUserProfile.fromJson(doc.data()!);
      // 학번은 항상 로그인 계정 기준으로 맞춘다
      return profile.studentId == currentStudentId
          ? profile
          : RegisteredUserProfile.fromJson({
              ...doc.data()!,
              'student_id': currentStudentId,
            });
    } catch (_) {
      return null;
    }
  }

  // 내 프로필 저장하기 (merge: 매칭 확정 정보 같은 다른 필드는 유지)
  static Future<void> saveMyProfile(RegisteredUserProfile profile) async {
    final uid = _requireUid();
    final data = profile.toJson()
      ..['student_id'] =
          _requireStudentId() // 학번은 화면 입력값이 아니라 계정에서 가져옴
      ..['uid'] = uid
      ..['updatedAt'] = FieldValue.serverTimestamp();
    await _users.doc(uid).set(data, SetOptions(merge: true));
  }

  // 초기화: 내 프로필과 나와 관련된 신청(보낸 신청·받은 신청, 그 안의 확정 요청)을 모두 지운다.
  // - 로그인 계정과 쪽지 기록은 남긴다.
  // - 룸메이트가 확정된 학생은 초기화할 수 없다 (상대의 확정까지 깨지기 때문).
  // - 한 번에(batch) 지워서 일부만 지워진 상태가 남지 않게 한다.
  static Future<void> clearMyProfile() async {
    final uid = _requireUid();
    final myId = _requireStudentId();
    if (await isStudentMatched(myId)) {
      throw Exception('룸메이트가 확정된 상태에서는 초기화할 수 없어요.');
    }

    final sent = await _likes.where('fromId', isEqualTo: myId).get();
    final received = await _likes.where('toId', isEqualTo: myId).get();

    final batch = _db.batch();
    batch.delete(_users.doc(uid));
    for (final doc in [...sent.docs, ...received.docs]) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // 신청 기간 (settings/application)
  // ---------------------------------------------------------------------------

  // 신청 기간 불러오기. 문서나 deadline 필드가 없으면 마감일 미정(신청 가능)
  static Future<ApplicationPeriod> getApplicationPeriod() async {
    _requireUid();
    final data = (await _applicationSettings.get()).data();
    final deadline = data?['deadline'];
    return ApplicationPeriod(
      deadline: deadline is Timestamp ? deadline.toDate() : null,
    );
  }

  // 신청 기간이 끝났으면 예외를 던진다 (추천·신청·수락·확정·매칭 방식 변경 차단용)
  static Future<void> ensureApplicationOpen() async {
    final period = await getApplicationPeriod();
    if (!period.isOpen) {
      throw Exception(
        '룸메이트 신청 기간이 끝났습니다 (마감: ${period.deadlineText}). '
        '아직 룸메이트가 정해지지 않은 학생은 기숙사에서 AI로 매칭합니다.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 매칭 방식 / 상태
  // ---------------------------------------------------------------------------

  // 내가 고른 매칭 방식 (기본값: 직접 선택)
  static Future<String> getMatchingPreference() async {
    final uid = _requireUid();
    final data = (await _users.doc(uid).get()).data();
    return data?['matching_preference'] == MatchingPreference.auto
        ? MatchingPreference.auto
        : MatchingPreference.choose;
  }

  // 매칭 방식 변경 (확정 후나 마감 후에는 바꿀 수 없음)
  static Future<void> setMatchingPreference(String preference) async {
    final uid = _requireUid();
    await ensureNotMatched();
    await ensureApplicationOpen();
    await _users.doc(uid).set({
      'matching_preference': preference == MatchingPreference.auto
          ? MatchingPreference.auto
          : MatchingPreference.choose,
      'preferenceUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // 내 현재 매칭 상태 (확정 여부가 매칭 방식보다 우선)
  static Future<StudentMatchStatus> getMyMatchStatus() async {
    if (await getConfirmedPartner() != null) return StudentMatchStatus.matched;
    return await getMatchingPreference() == MatchingPreference.auto
        ? StudentMatchStatus.autoRequested
        : StudentMatchStatus.choosing;
  }

  // ---------------------------------------------------------------------------
  // 룸메이트 신청 (likes)
  // ---------------------------------------------------------------------------

  // 내가 신청한 상대 학번 목록 (추천 화면의 하트 표시용)
  static Future<Set<String>> getLikedRoommates() async {
    final sent = await getSentRequests();
    return sent.map((r) => r.toId).where((id) => id.isNotEmpty).toSet();
  }

  // 내가 보낸 신청 목록 (상대의 수락/거절 상태 포함)
  static Future<List<RoommateRequest>> getSentRequests() async {
    final myId = _requireStudentId();
    final snap = await _likes.where('fromId', isEqualTo: myId).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where((r) => r.toId.isNotEmpty)
        .toList();
  }

  // 룸메이트 신청 보내기 또는 취소 (토글). 내가 신청한 상대 학번 목록을 반환
  // - 확정 요청이 진행 중인 신청은 취소할 수 없다 (먼저 확정 요청을 취소·거절해야 함).
  // - 상대가 이미 수락한 신청은 confirmCancelAccepted가 true일 때만 취소한다
  //   (아니면 AcceptedRequestCancelException → 화면에서 확인 창을 띄움).
  static Future<Set<String>> toggleLikedRoommate({
    required String targetId,
    required String targetName,
    bool confirmCancelAccepted = false,
  }) async {
    await ensureNotMatched();
    await ensureApplicationOpen();
    final uid = _requireUid();
    final myId = _requireStudentId();
    if (targetId == myId) {
      throw Exception('자기 자신에게는 신청할 수 없습니다.');
    }
    if (_isSampleId(targetId)) {
      throw Exception('샘플 학생에게는 룸메이트 신청을 보낼 수 없어요. (테스트 모드 전용 데이터)');
    }
    final myProfile = await getMyProfile();
    final docRef = _likes.doc('${myId}_$targetId');

    final snap = await docRef.get();
    if (snap.exists) {
      final data = snap.data() ?? const <String, dynamic>{};
      if (data['confirmRequestedBy'] != null) {
        throw Exception(
          '$targetName님과 최종 확정 요청이 진행 중이라 신청을 취소할 수 없어요. '
          '쪽지 화면에서 확정 요청을 먼저 취소하거나 거절해 주세요.',
        );
      }
      final wasAccepted = data['status'] == RequestStatus.accepted;
      if (wasAccepted && !confirmCancelAccepted) {
        throw AcceptedRequestCancelException(targetName);
      }
      await docRef.delete();
      if (wasAccepted) {
        // 수락했던 상대에게 취소 사실을 알린다 (실패해도 취소는 유지)
        try {
          await sendChatMessage(
            myId: myId,
            myName: myProfile?.name ?? myId,
            partnerId: targetId,
            system: true,
            text: '${myProfile?.name ?? myId}님이 $targetName님에게 보낸 룸메이트 신청을 취소했습니다.',
          );
        } catch (_) {}
      }
    } else {
      if (await isStudentMatched(targetId)) {
        throw Exception('$targetName님은 이미 다른 학생과 룸메이트가 확정되어 신청할 수 없어요.');
      }
      final target = await findStudentById(targetId);
      if (target == null) {
        throw Exception('프로필을 등록한 학생에게만 신청할 수 있어요.');
      }
      // 같은 방을 쓰려면 같은 동이어야 함 (흡연 여부가 다른 건 화면에서 경고만 함)
      if (myProfile != null && myProfile.dorm != target.dorm) {
        throw Exception(
          '$targetName님의 희망 동(${target.dorm})이 내 희망 동(${myProfile.dorm})과 달라요. '
          '같은 동이어야 룸메이트가 될 수 있어요.',
        );
      }
      await docRef.set({
        'fromId': myId,
        'fromUid': uid,
        'fromName': myProfile?.name ?? '이름 없음',
        'toId': targetId,
        'toName': targetName,
        'status': RequestStatus.pending,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return getLikedRoommates();
  }

  // 학번으로 프로필을 등록한 학생 한 명 찾기 (없으면 null)
  static Future<Roommate?> findStudentById(String studentId) async {
    _requireUid();
    final snap = await _users
        .where('student_id', isEqualTo: studentId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    try {
      return Roommate.fromJson(snap.docs.first.data());
    } catch (_) {
      return null; // 필드가 빠진 문서
    }
  }

  // 친구 직접 신청용 검색: 숫자만 입력하면 학번, 아니면 이름(정확히 일치)으로 찾는다.
  // 나 자신은 결과에서 뺀다. 샘플 학생은 Firestore에 없으므로 나오지 않는다.
  static Future<List<Roommate>> searchStudents(String query) async {
    final myId = _requireStudentId();
    final q = query.trim();
    if (q.isEmpty) return [];

    final isIdQuery = RegExp(r'^\d+$').hasMatch(q);
    final snap = await _users
        .where(isIdQuery ? 'student_id' : 'name', isEqualTo: q)
        .limit(20)
        .get();

    final results = <Roommate>[];
    for (final doc in snap.docs) {
      try {
        final r = Roommate.fromJson(doc.data());
        if (r.studentId != myId) results.add(r);
      } catch (_) {
        // 학번 등 필드가 빠진 문서는 건너뜀
      }
    }
    return results;
  }

  // 다른 학생이 나에게 보낸 신청 목록 (거절했거나 자동 종료된 신청은 제외)
  static Future<List<RoommateRequest>> getReceivedRequests() async {
    final myId = _requireStudentId();
    final snap = await _likes.where('toId', isEqualTo: myId).get();
    return snap.docs
        .map((d) => RoommateRequest.fromDoc(d.data()))
        .where(
          (r) =>
              r.status != RequestStatus.rejected &&
              r.status != RequestStatus.closed,
        )
        .toList();
  }

  // 받은 신청 수락 또는 거절 (마감 후에는 수락만 막고 거절은 허용)
  static Future<void> respondReceivedRequest(
    RoommateRequest request,
    bool accept,
  ) async {
    _requireUid();
    if (accept) {
      await ensureApplicationOpen();
      if (await isStudentMatched(request.fromId)) {
        throw Exception(
          '${request.fromName}님은 이미 다른 학생과 룸메이트가 확정되어 수락할 수 없어요.',
        );
      }
    }
    await _likes.doc('${request.fromId}_${request.toId}').update({
      'status': accept ? RequestStatus.accepted : RequestStatus.rejected,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // 두 사람 사이에 수락된 신청이 있는지 (어느 쪽이 보냈든 상관없음)
  static bool _hasAcceptedRequest(
    DocumentSnapshot<Map<String, dynamic>> mineToTheirs,
    DocumentSnapshot<Map<String, dynamic>> theirsToMine,
  ) {
    return mineToTheirs.data()?['status'] == RequestStatus.accepted ||
        theirsToMine.data()?['status'] == RequestStatus.accepted;
  }

  // 상대와의 신청이 수락된 상태인지 (최종 확정 버튼을 켤지 판단)
  static Future<bool> isRequestAccepted(String partnerId) async {
    final myId = _requireStudentId();
    final mine = await _likes.doc('${myId}_$partnerId').get();
    final theirs = await _likes.doc('${partnerId}_$myId').get();
    return _hasAcceptedRequest(mine, theirs);
  }

  // 두 사람 사이의 신청 문서에 적힌 확정 요청자 (어느 방향 문서든)
  static String? _confirmRequester(
    DocumentSnapshot<Map<String, dynamic>> a,
    DocumentSnapshot<Map<String, dynamic>> b,
  ) {
    for (final d in [a, b]) {
      final by = d.data()?['confirmRequestedBy']?.toString();
      if (by != null && by.isNotEmpty) return by;
    }
    return null;
  }

  // 상대와의 수락 여부 + 확정 요청 상태 (쪽지 화면의 확정 버튼용)
  // 두 사람의 확정 진행 상태가 바뀔 수 있는 문서(서로의 신청 2개, 두 사람의 확정 문서)를
  // 실시간으로 지켜보다가 하나라도 바뀌면 알린다. (쪽지 화면이 상태를 다시 읽는 신호)
  static Stream<void> watchPairChanges(String partnerId) {
    final myId = _requireStudentId();
    final refs = [
      _likes.doc('${myId}_$partnerId'),
      _likes.doc('${partnerId}_$myId'),
      _matches.doc(myId),
      _matches.doc(partnerId),
    ];
    final subs = <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    late final StreamController<void> controller;
    controller = StreamController<void>(
      onListen: () {
        for (final ref in refs) {
          subs.add(
            ref.snapshots().listen(
              (_) => controller.add(null),
              onError: controller.addError,
            ),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  static Future<PairConfirmState> getPairConfirmState(String partnerId) async {
    final myId = _requireStudentId();
    final mine = await _likes.doc('${myId}_$partnerId').get();
    final theirs = await _likes.doc('${partnerId}_$myId').get();
    return PairConfirmState(
      accepted: _hasAcceptedRequest(mine, theirs),
      requestedBy: _confirmRequester(mine, theirs),
    );
  }

  // 최종 확정 1단계: 상대에게 확정을 요청한다 (상대가 승인해야 확정됨)
  // 요청은 두 사람 사이의 신청(likes) 문서에 confirmRequestedBy로 기록한다.
  static Future<ConfirmRequestResult> requestConfirm({
    required String partnerId,
  }) async {
    if (_isSampleId(partnerId)) {
      throw Exception('샘플 학생과는 룸메이트를 확정할 수 없어요. (테스트 모드 전용 데이터)');
    }
    await ensureApplicationOpen();
    final myId = _requireStudentId();
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    return _db.runTransaction<ConfirmRequestResult>((tx) async {
      final myLike = await tx.get(myLikeRef);
      final theirLike = await tx.get(theirLikeRef);
      final myMatch = await tx.get(_matches.doc(myId));
      final theirMatch = await tx.get(_matches.doc(partnerId));

      if (!_hasAcceptedRequest(myLike, theirLike)) {
        return ConfirmRequestResult.notAccepted;
      }
      if (myMatch.exists) return ConfirmRequestResult.iAmAlreadyMatched;
      if (theirMatch.exists) return ConfirmRequestResult.partnerAlreadyMatched;

      final by = _confirmRequester(myLike, theirLike);
      if (by == myId) return ConfirmRequestResult.alreadyRequested;
      if (by == partnerId) return ConfirmRequestResult.partnerRequested;

      for (final doc in [myLike, theirLike]) {
        if (!doc.exists) continue;
        tx.update(doc.reference, {
          'confirmRequestedBy': myId,
          'confirmRequestedAt': FieldValue.serverTimestamp(),
        });
      }
      return ConfirmRequestResult.requested;
    });
  }

  // 확정 요청 지우기: 요청한 사람의 '요청 취소' 또는 받은 사람의 '거절'
  // (마감 후에도 가능)
  static Future<void> clearConfirmRequest({required String partnerId}) async {
    final myId = _requireStudentId();
    for (final ref in [
      _likes.doc('${myId}_$partnerId'),
      _likes.doc('${partnerId}_$myId'),
    ]) {
      final doc = await ref.get();
      if (!doc.exists || doc.data()?['confirmRequestedBy'] == null) continue;
      await ref.update({
        'confirmRequestedBy': FieldValue.delete(),
        'confirmRequestedAt': FieldValue.delete(),
      });
    }
  }

  // ---------------------------------------------------------------------------
  // 쪽지 (chats)
  // ---------------------------------------------------------------------------

  // 상대방과의 쪽지를 실시간으로 받아오기
  static Stream<List<ChatMessage>> watchChatMessages({
    required String myId,
    required String partnerId,
  }) {
    return _db
        .collection('chats')
        .doc(chatPairKey(myId, partnerId))
        .collection('messages')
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
    final chatRef = _db.collection('chats').doc(chatPairKey(myId, partnerId));

    await chatRef.set({
      'members': [myId, partnerId],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await chatRef.collection('messages').add({
      'senderId': system ? ChatMessage.systemSender : myId,
      'senderName': system ? ChatMessage.systemSender : myName,
      'senderUid': uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // 최종 매칭 확정 (matches)
  // ---------------------------------------------------------------------------

  // 나와 확정된 룸메이트 (없으면 null)
  static Future<StudentRef?> getConfirmedPartner() async {
    final myId = currentStudentId;
    if (!isSignedIn || myId == null) return null;
    final data = (await _matches.doc(myId).get()).data();
    final partnerId = data?['partnerId']?.toString();
    if (partnerId == null || partnerId.isEmpty) return null;
    return StudentRef(
      id: partnerId,
      name: data?['partnerName']?.toString() ?? partnerId,
    );
  }

  // 해당 학번의 학생이 이미 누군가와 확정됐는지
  static Future<bool> isStudentMatched(String studentId) async {
    _requireUid();
    return (await _matches.doc(studentId).get()).exists;
  }

  // 확정된 두 사람이 얽힌 나머지 신청을 모두 'closed'로 바꾼다
  // (두 사람끼리의 신청은 그대로 둠). 쿼리는 트랜잭션 안에서 쓸 수 없어서
  // 확정 트랜잭션이 끝난 뒤 따로 실행한다.
  static Future<void> closeOtherRequests(String idA, String idB) async {
    final pairDocIds = {'${idA}_$idB', '${idB}_$idA'};
    final snaps = await Future.wait([
      _likes.where('fromId', isEqualTo: idA).get(),
      _likes.where('toId', isEqualTo: idA).get(),
      _likes.where('fromId', isEqualTo: idB).get(),
      _likes.where('toId', isEqualTo: idB).get(),
    ]);

    final batch = _db.batch();
    final seen = <String>{};
    var updates = 0;
    for (final snap in snaps) {
      for (final doc in snap.docs) {
        if (pairDocIds.contains(doc.id) || !seen.add(doc.id)) continue;
        if (doc.data()['status'] == RequestStatus.closed) continue;
        batch.update(doc.reference, {
          'status': RequestStatus.closed,
          'closedReason': 'matched',
          'closedAt': FieldValue.serverTimestamp(),
        });
        updates++;
      }
    }
    if (updates > 0) await batch.commit();
  }

  // 이미 룸메이트가 확정된 학생이면 예외를 던진다 (추천·신청 기능 차단용)
  static Future<void> ensureNotMatched() async {
    final partner = await getConfirmedPartner();
    if (partner != null) {
      throw Exception(
        '이미 ${partner.name}님과 최종 룸메이트로 확정되어 추천과 신청 기능을 이용할 수 없습니다.',
      );
    }
  }

  // 최종 룸메이트 확정 2단계: 상대의 확정 요청을 승인한다
  // - 상대가 requestConfirm으로 확정을 요청한 상태여야 한다 (요청한 사람은 스스로 승인할 수 없음).
  // - 두 사람 모두 matches 문서를 만들어 양쪽 앱에서 확정 상태가 보이게 한다.
  // - 두 사람 사이의 신청이 수락된 상태여야만 확정할 수 있다.
  // - 트랜잭션으로 둘 중 한 명이라도 이미 다른 사람과 확정됐으면 실패시킨다.
  // - 프로필은 삭제하지 않고, 확정된 사람은 추천 후보(loadAllCandidates)에서 제외된다.
  static Future<ConfirmMatchResult> confirmMatch({
    required String partnerId,
    required String partnerName,
  }) async {
    final uid = _requireUid();
    if (_isSampleId(partnerId)) {
      throw Exception('샘플 학생과는 룸메이트를 확정할 수 없어요. (테스트 모드 전용 데이터)');
    }
    await ensureApplicationOpen();
    final profile = await getMyProfile();
    if (profile == null || profile.name.isEmpty) {
      return ConfirmMatchResult.noProfile;
    }
    final myId = profile.studentId;
    final myName = profile.name;

    // 상대가 실제 가입한 사용자라면 uid를 함께 기록
    final partnerUserSnap = await _users
        .where('student_id', isEqualTo: partnerId)
        .limit(1)
        .get();
    final partnerUid = partnerUserSnap.docs.isEmpty
        ? null
        : partnerUserSnap.docs.first.id;

    final myRef = _matches.doc(myId);
    final partnerRef = _matches.doc(partnerId);
    final myLikeRef = _likes.doc('${myId}_$partnerId');
    final theirLikeRef = _likes.doc('${partnerId}_$myId');

    final result = await _db.runTransaction<ConfirmMatchResult>((tx) async {
      final mine = await tx.get(myRef);
      final theirs = await tx.get(partnerRef);
      final myLike = await tx.get(myLikeRef);
      final theirLike = await tx.get(theirLikeRef);

      if (!_hasAcceptedRequest(myLike, theirLike)) {
        return ConfirmMatchResult.notAccepted;
      }
      if (_confirmRequester(myLike, theirLike) != partnerId) {
        return ConfirmMatchResult.notRequested;
      }

      final myPartner = mine.data()?['partnerId'];
      final theirPartner = theirs.data()?['partnerId'];

      if (myPartner != null && myPartner != partnerId) {
        return ConfirmMatchResult.iAmAlreadyMatched;
      }
      if (theirPartner != null && theirPartner != myId) {
        return ConfirmMatchResult.partnerAlreadyMatched;
      }

      final now = FieldValue.serverTimestamp();
      tx.set(myRef, {
        'studentId': myId,
        'name': myName,
        'uid': uid,
        'partnerId': partnerId,
        'partnerName': partnerName,
        'partnerUid': partnerUid,
        'requestedBy': partnerId, // 1단계: 확정을 요청한 사람
        'confirmedBy': myId, // 2단계: 승인한 사람
        'confirmedAt': now,
      });
      tx.set(partnerRef, {
        'studentId': partnerId,
        'name': partnerName,
        'uid': partnerUid,
        'partnerId': myId,
        'partnerName': myName,
        'partnerUid': uid,
        'requestedBy': partnerId,
        'confirmedBy': myId,
        'confirmedAt': now,
      });
      tx.set(_users.doc(uid), {
        'matchedWith': partnerId,
      }, SetOptions(merge: true));
      return ConfirmMatchResult.success;
    });

    if (result == ConfirmMatchResult.success) {
      // 확정 자체는 이미 끝났으므로 정리에 실패해도 확정 실패로 보지 않는다.
      // (남은 신청은 수락·확정 단계의 isStudentMatched/트랜잭션 검사로 계속 막힘)
      try {
        await closeOtherRequests(myId, partnerId);
      } catch (_) {}
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 추천 후보
  // ---------------------------------------------------------------------------

  // 룸메이트 후보 불러오기 (학번 기준 중복 제거, 확정된 사람은 제외)
  // - 기본: Firestore에 가입한 실제 학생만
  // - 테스트 모드(useSeedData): assets/roommates.json 샘플 학생도 포함
  static Future<List<Roommate>> loadAllCandidates({
    bool includeMatched = false,
  }) async {
    _requireUid();

    final List<Roommate> baseList = [];
    if (useSeedData) {
      final raw = await rootBundle.loadString('assets/roommates.json');
      final decoded = jsonDecode(raw) as List<dynamic>;
      baseList.addAll(
        decoded.map(
          (e) => Roommate.fromJson(Map<String, dynamic>.from(e as Map)),
        ),
      );
    }

    final snap = await _users.get();
    final existingIds = baseList.map((e) => e.studentId).toSet();
    final List<Roommate> merged = [...baseList];

    for (final doc in snap.docs) {
      final Roommate candidate;
      try {
        candidate = Roommate.fromJson(doc.data());
      } catch (_) {
        continue; // 학번 등 필드가 빠진 문서(예전 익명 사용자 포함)는 건너뜀
      }
      if (candidate.studentId.isNotEmpty &&
          candidate.name.isNotEmpty &&
          !existingIds.contains(candidate.studentId)) {
        merged.add(candidate);
        existingIds.add(candidate.studentId);
      }
    }

    // 이미 AI가 분석해 둔 GPS 기숙사 체류 결과를 붙인다 (여기서는 AI를 새로 부르지 않음)
    await DormStayService.applyCached(merged);

    if (includeMatched) return merged;

    final matchedIds = (await _matches.get()).docs.map((d) => d.id).toSet();
    return merged.where((r) => !matchedIds.contains(r.studentId)).toList();
  }
}
