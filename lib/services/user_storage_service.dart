// StreamSubscription 등 비동기 도구를 쓰기 위해 가져온다 (part 파일들이 쓴다)
import 'dart:async';

// Firestore를 쓰기 위해 가져온다
import 'package:cloud_firestore/cloud_firestore.dart';
// Firebase 로그인을 쓰기 위해 가져온다
import 'package:firebase_auth/firebase_auth.dart';

// 학생 생활 프로필 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 신청·쪽지·확정 관련 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// GPS 체류 분석 결과를 붙이기 위해 가져온다
import 'package:dorm_mate/services/dorm_stay_service.dart';
// Firestore 경로 모음을 가져온다
import 'package:dorm_mate/services/firestore_refs.dart';
// 학생 명단 읽기(공통 규칙)를 가져온다
import 'package:dorm_mate/services/student_directory.dart';

// 로그인 관련 코드
part 'user_storage/auth.dart';
// 프로필·신청 기간·후보 조회 코드
part 'user_storage/profiles.dart';
// 룸메이트 신청·확정 요청 코드
part 'user_storage/requests.dart';
// 쪽지 코드
part 'user_storage/chats.dart';
// 최종 확정 코드
part 'user_storage/matches.dart';

// Firebase 로그인 인스턴스 (part 파일들이 같이 쓴다)
final FirebaseAuth _auth = FirebaseAuth.instance;

// Firestore 인스턴스 (트랜잭션·배치에 쓴다)
final FirebaseFirestore _db = FirebaseFirestore.instance;

// 학번을 이메일로 바꿀 때 붙이는 도메인
const _emailDomain = 'student.roomfit.app';

// users 컬렉션 줄임말
CollectionReference<Map<String, dynamic>> get _users => FirestoreRefs.users;

// likes 컬렉션 줄임말
CollectionReference<Map<String, dynamic>> get _likes => FirestoreRefs.likes;

// matches 컬렉션 줄임말
CollectionReference<Map<String, dynamic>> get _matches => FirestoreRefs.matches;

// 신청 기간 설정 문서 줄임말
DocumentReference<Map<String, dynamic>> get _applicationSettings =>
    // settings/application
    FirestoreRefs.applicationSettings;

// 로그인 확인 후 uid 반환 (로그인 전이면 예외)
String _requireUid() {
  // 지금 로그인한 사용자
  final user = _auth.currentUser;
  // 없거나 익명(예전 세션·선생님)이면
  if (user == null || user.isAnonymous) {
    // 로그인 안내 예외
    throw Exception('먼저 로그인해 주세요.');
  }
  // uid 반환
  return user.uid;
}

// 로그인 확인 후 내 학번 반환 (로그인 전이면 예외)
String _requireStudentId() {
  // 먼저 로그인했는지 확인
  _requireUid();
  // 이메일에서 학번을 읽는다
  final id = _Auth.currentStudentId;
  // 학번을 못 읽으면
  if (id == null) {
    // 로그인 안내 예외
    throw Exception('먼저 로그인해 주세요.');
  }
  // 학번 반환
  return id;
}

// Firestore의 whereIn은 한 번에 30개까지만 받을 수 있어서 나눠서 조회한다
const _whereInLimit = 30;

// 학번 목록을 30개씩 묶음으로 나눈다
List<List<String>> _chunks(Iterable<String> ids) {
  // 중복과 빈 값을 뺀 목록
  final list = ids.toSet().where((id) => id.isNotEmpty).toList();
  // 30개씩 잘라 담는다
  return [
    // 0, 30, 60, ... 위치마다
    for (var i = 0; i < list.length; i += _whereInLimit)
      // i부터 최대 30개 (끝을 넘지 않게)
      list.sublist(
        // 시작 위치
        i,
        // 끝 위치 (목록 길이를 넘으면 목록 끝)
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
  // 학번 형식 검사
  static const validateStudentId = _Auth.validateStudentId;
  // 로그인 상태인지
  static bool get isSignedIn => _Auth.isSignedIn;
  // 로그인한 학번
  static String? get currentStudentId => _Auth.currentStudentId;
  // 생년월일 형식 검사
  static const validateBirthDate = _Auth.validateBirthDate;
  // 로그인
  static const signIn = _Auth.signIn;
  // 로그아웃
  static const signOut = _Auth.signOut;

  // 내 계정·생활 프로필, 신청 기간, 매칭 방식, 다른 학생 프로필 조회
  // 내 명단 정보 (학번·이름·닉네임)
  static const getMyAccount = _Profiles.getMyAccount;
  // 내 생활 프로필
  static const getMyProfile = _Profiles.getMyProfile;
  // 생활 프로필 저장
  static const saveMyProfile = _Profiles.saveMyProfile;
  // 신청 기간 (마감일)
  static const getApplicationPeriod = _Profiles.getApplicationPeriod;
  // 마감 후면 예외
  static const ensureApplicationOpen = _Profiles.ensureApplicationOpen;
  // 내 매칭 방식 읽기
  static const getMatchingPreference = _Profiles.getMatchingPreference;
  // 내 매칭 방식 바꾸기
  static const setMatchingPreference = _Profiles.setMatchingPreference;
  // 학번으로 학생 찾기
  static const findStudentById = _Profiles.findStudentById;
  // 여러 학번의 프로필 한꺼번에 읽기
  static const loadProfilesByIds = _Profiles.loadProfilesByIds;
  // 추천 후보 전체 읽기
  static const loadAllCandidates = _Profiles.loadAllCandidates;

  // 룸메이트 신청 (likes)과 2단계 확정의 1단계(확정 요청)
  // 내가 신청한 학번 목록
  static const getLikedRoommates = _Requests.getLikedRoommates;
  // 내가 보낸 신청 목록
  static const getSentRequests = _Requests.getSentRequests;
  // 신청 보내기/취소
  static const toggleLikedRoommate = _Requests.toggleLikedRoommate;
  // 확인이 필요한 개수 (빨간 배지)
  static const countActionNeeded = _Requests.countActionNeeded;
  // 받은 신청 목록
  static const getReceivedRequests = _Requests.getReceivedRequests;
  // 받은 신청 수락/거절
  static const respondReceivedRequest = _Requests.respondReceivedRequest;
  // 두 사람 사이 신청·확정 변화 실시간 감시
  static const watchPairChanges = _Requests.watchPairChanges;
  // 두 사람의 확정 진행 상태
  static const getPairConfirmState = _Requests.getPairConfirmState;
  // 확정 요청 보내기
  static const requestConfirm = _Requests.requestConfirm;
  // 확정 요청 취소/거절
  static const clearConfirmRequest = _Requests.clearConfirmRequest;

  // 쪽지 (chats)
  // 쪽지방 ID 만들기
  static const chatPairKey = _Chats.chatPairKey;
  // 쪽지 실시간 받기
  static const watchChatMessages = _Chats.watchChatMessages;
  // 쪽지 보내기
  static const sendChatMessage = _Chats.sendChatMessage;
  // 쪽지 저장 (공용)
  static const addChatMessage = _Chats.addChatMessage;

  // 최종 매칭 확정 (matches)
  // 내 확정 상대
  static const getConfirmedPartner = _Matches.getConfirmedPartner;
  // 이 학생이 확정됐는지
  static const isStudentMatched = _Matches.isStudentMatched;
  // 확정 후 다른 신청 자동 종료
  static const closeOtherRequests = _Matches.closeOtherRequests;
  // 확정됐으면 예외
  static const ensureNotMatched = _Matches.ensureNotMatched;
  // 확정 승인
  static const confirmMatch = _Matches.confirmMatch;
}
