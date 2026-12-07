import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/dorm_stay_service.dart';
import 'package:dorm_mate/services/firestore_refs.dart';

part 'user_storage/auth.dart';
part 'user_storage/profiles.dart';
part 'user_storage/requests.dart';
part 'user_storage/chats.dart';
part 'user_storage/matches.dart';

final FirebaseAuth _auth = FirebaseAuth.instance;

final FirebaseFirestore _db = FirebaseFirestore.instance;

const _emailDomain = 'student.roomfit.app';

CollectionReference<Map<String, dynamic>> get _users => FirestoreRefs.users;

CollectionReference<Map<String, dynamic>> get _likes => FirestoreRefs.likes;

CollectionReference<Map<String, dynamic>> get _matches => FirestoreRefs.matches;

DocumentReference<Map<String, dynamic>> get _applicationSettings =>
    FirestoreRefs.applicationSettings;

// 로그인 확인 후 uid 반환 (로그인 전이면 예외)
String _requireUid() {
  final user = _auth.currentUser;
  if (user == null || user.isAnonymous) {
    throw Exception('먼저 로그인해 주세요.');
  }
  return user.uid;
}

// 로그인 확인 후 내 학번 반환 (로그인 전이면 예외)
String _requireStudentId() {
  _requireUid();
  final id = _Auth.currentStudentId;
  if (id == null) {
    throw Exception('먼저 로그인해 주세요.');
  }
  return id;
}

// Firestore의 whereIn은 한 번에 30개까지만 받을 수 있어서 나눠서 조회한다
const _whereInLimit = 30;

List<List<String>> _chunks(Iterable<String> ids) {
  final list = ids.toSet().where((id) => id.isNotEmpty).toList();
  return [
    for (var i = 0; i < list.length; i += _whereInLimit)
      list.sublist(
        i,
        i + _whereInLimit > list.length ? list.length : i + _whereInLimit,
      ),
  ];
}

/// Firestore 데이터 접근 계층
///
/// 로그인: 학번 + 비밀번호 (Firebase Auth 이메일/비밀번호 방식.
///         학번을 `<학번>@student.roomfit.app` 형태의 내부용 이메일로 바꿔서 사용)
///
/// 컬렉션 구조 (모든 연결은 이름이 아니라 학번으로 한다)
/// - users/{uid}                 : 학생 프로필 (student_id, matching_preference 등)
/// - likes/{fromId}_{toId}       : 룸메이트 신청
///     status: pending / accepted / rejected / closed(둘 중 한 명이 다른 학생과 확정되어 자동 종료)
///     confirmRequestedBy: 최종 확정을 요청한 학번 (2단계 확정의 1단계, 없으면 요청 전)
/// - chats/{pairKey}/messages    : 두 사람 사이의 쪽지 (pairKey = 학번 2개를 정렬해 '__'로 연결)
/// - matches/{학번}               : 최종 확정 정보. 확정 시 두 사람 모두에게 문서가 생김
///                                 (requestedBy·confirmedBy, 선생님 배정은 confirmedBy: 'TEACHER')
/// - settings/application        : 신청 마감일(deadline). Firebase 콘솔에서 설정, 학생은 읽기만
/// - stay_analysis/{학번}         : GPS 기숙사 체류 AI 분석 결과 (DormStayService)
///
/// 실제 코드는 기능별로 user_storage/ 폴더의 파일에 있고, 이 클래스는 화면이 부르는 이름만 모아 둔다.
abstract final class UserStorageService {
  // 로그인 (학번 + 생년월일 6자리). 계정은 학교 명단으로 미리 만들어 두며 앱에서는 가입하지 않는다
  static const validateStudentId = _Auth.validateStudentId;
  static bool get isSignedIn => _Auth.isSignedIn;
  static String? get currentStudentId => _Auth.currentStudentId;
  static const validateBirthDate = _Auth.validateBirthDate;
  static const signIn = _Auth.signIn;
  static const signOut = _Auth.signOut;

  // 내 계정·생활 프로필, 신청 기간, 매칭 방식, 다른 학생 프로필 조회
  static const getMyAccount = _Profiles.getMyAccount;
  static const getMyProfile = _Profiles.getMyProfile;
  static const saveMyProfile = _Profiles.saveMyProfile;
  static const getApplicationPeriod = _Profiles.getApplicationPeriod;
  static const ensureApplicationOpen = _Profiles.ensureApplicationOpen;
  static const getMatchingPreference = _Profiles.getMatchingPreference;
  static const setMatchingPreference = _Profiles.setMatchingPreference;
  static const findStudentById = _Profiles.findStudentById;
  static const loadProfilesByIds = _Profiles.loadProfilesByIds;
  static const loadAllCandidates = _Profiles.loadAllCandidates;

  // 룸메이트 신청 (likes)과 2단계 확정의 1단계(확정 요청)
  static const getLikedRoommates = _Requests.getLikedRoommates;
  static const getSentRequests = _Requests.getSentRequests;
  static const toggleLikedRoommate = _Requests.toggleLikedRoommate;
  static const countActionNeeded = _Requests.countActionNeeded;
  static const getReceivedRequests = _Requests.getReceivedRequests;
  static const respondReceivedRequest = _Requests.respondReceivedRequest;
  static const watchPairChanges = _Requests.watchPairChanges;
  static const getPairConfirmState = _Requests.getPairConfirmState;
  static const requestConfirm = _Requests.requestConfirm;
  static const clearConfirmRequest = _Requests.clearConfirmRequest;

  // 쪽지 (chats)
  static const chatPairKey = _Chats.chatPairKey;
  static const watchChatMessages = _Chats.watchChatMessages;
  static const sendChatMessage = _Chats.sendChatMessage;
  static const addChatMessage = _Chats.addChatMessage;

  // 최종 매칭 확정 (matches)
  static const getConfirmedPartner = _Matches.getConfirmedPartner;
  static const isStudentMatched = _Matches.isStudentMatched;
  static const closeOtherRequests = _Matches.closeOtherRequests;
  static const ensureNotMatched = _Matches.ensureNotMatched;
  static const confirmMatch = _Matches.confirmMatch;
}
