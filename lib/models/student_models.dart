// 생활 프로필 모델(Roommate)을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 화면에 보여도 되는 오류 표시(UserFacingException)를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 습관 항목·시간 변환·요일 이름을 가져온다
import 'package:dorm_mate/models/profile_constants.dart';

// 내가 등록한 생활 프로필 (Roommate보다 요일별 첫 수업과 중요도 순서가 더 있다)
class RegisteredUserProfile {
  // 학번
  final String studentId; // 학번 (로그인 계정에서 결정되며 수정 불가)
  // 실명
  final String name; // 실명 (학교 명단에서 오며 학생이 바꿀 수 없음)
  // 닉네임
  final String nickname; // 학생끼리 보는 이름
  // 동
  final String dorm;
  // 흡연 여부 (O/X)
  final String smoking;
  // 취침 'HH:MM'
  final String sleep;
  // 기상 'HH:MM'
  final String wake;
  // 요일별 첫 수업 요약 글자
  final String firstClass;
  // 월~금 첫 수업 5개
  final List<String> dailyFirstClasses;
  // 주당 음주
  final int drinkingPerWeek;
  // 주당 청소
  final int cleaningPerWeek;
  // 방 안 식사
  final String eatInRoom;
  // 방 안 통화
  final String callInRoom;
  // 잠귀 예민
  final String lightSleeper;
  // 코골이
  final String snoring;
  // 생활습관 중요도 순서 (6개)
  final List<String> rank3Priorities;

  // 생성자
  RegisteredUserProfile({
    // 학번
    required this.studentId,
    // 실명
    required this.name,
    // 닉네임 (기본 빈 글자)
    this.nickname = '',
    // 동
    required this.dorm,
    // 흡연
    required this.smoking,
    // 취침
    required this.sleep,
    // 기상
    required this.wake,
    // 첫 수업 요약
    required this.firstClass,
    // 요일별 첫 수업
    required this.dailyFirstClasses,
    // 음주
    required this.drinkingPerWeek,
    // 청소
    required this.cleaningPerWeek,
    // 방 안 식사
    required this.eatInRoom,
    // 방 안 통화
    required this.callInRoom,
    // 잠귀
    required this.lightSleeper,
    // 코골이
    required this.snoring,
    // 중요도 순서
    required this.rank3Priorities,
  });

  // 화면에 보이는 이름 (닉네임, 없으면 '닉네임 없음')
  String get displayName => Roommate.displayNameOf(nickname);

  /// users 문서에 생활 프로필까지 등록됐는지 (학교 명단만 있으면 false)
  static bool isRegistered(Map<String, dynamic> json) => json['sleep'] != null;

  // Firestore에 저장할 Map (snake_case 키)
  Map<String, dynamic> toJson() => {
    // 학번
    'student_id': studentId,
    // 실명
    'name': name,
    // 닉네임
    'nickname': nickname,
    // 동
    'dorm': dorm,
    // 흡연
    'smoking': smoking,
    // 취침
    'sleep': sleep,
    // 기상
    'wake': wake,
    // 첫 수업 요약
    'first_class': firstClass,
    // 요일별 첫 수업
    'daily_first_classes': dailyFirstClasses,
    // 음주
    'drinking_per_week': drinkingPerWeek,
    // 청소
    'cleaning_per_week': cleaningPerWeek,
    // 방 안 식사
    'eat_in_room': eatInRoom,
    // 방 안 통화
    'call_in_room': callInRoom,
    // 잠귀
    'light_sleeper': lightSleeper,
    // 코골이
    'snoring': snoring,
    // 중요도 순서
    'rank3_priorities': rank3Priorities,
  };

  // Firestore Map → 프로필 (빠진 값은 기본값으로 채운다)
  factory RegisteredUserProfile.fromJson(Map<String, dynamic> json) {
    // 요일별 값이 없을 때 쓸 첫 수업 값
    final fallbackFirst = json['first_class']?.toString() ?? '09:00';

    // 저장된 요일별 첫 수업 목록 (없으면 null)
    final parsedDaily = (json['daily_first_classes'] as List?)
        // 각 값을 글자로
        ?.map((e) => e.toString())
        // 목록으로
        .toList();

    // 프로필을 만든다
    return RegisteredUserProfile(
      // 학번
      studentId: json['student_id']?.toString() ?? '',
      // 실명
      name: json['name']?.toString() ?? '',
      // 닉네임
      nickname: json['nickname']?.toString() ?? '',
      // 동 (목록 밖이면 101동)
      dorm: Roommate.normalizeDorm(json['dorm']),
      // 흡연 (기본 X)
      smoking: json['smoking']?.toString() ?? 'X',
      // 취침 (기본 00:30)
      sleep: json['sleep']?.toString() ?? '00:30',
      // 기상 (기본 08:30)
      wake: json['wake']?.toString() ?? '08:30',
      // 첫 수업 요약
      firstClass: fallbackFirst,
      // 요일별 값이 5개 있으면 그대로
      dailyFirstClasses: (parsedDaily != null && parsedDaily.length == 5)
          ? parsedDaily
          // 없으면 요약 값을 5칸에 채운다
          : List<String>.filled(
              // 5칸
              5,
              // 수업 없음이면 표준 글자로
              isNoClass(fallbackFirst) ? noClassText : fallbackFirst,
            ),
      // 음주 (기본 1)
      drinkingPerWeek: (json['drinking_per_week'] as num?)?.toInt() ?? 1,
      // 청소 (기본 2)
      cleaningPerWeek: (json['cleaning_per_week'] as num?)?.toInt() ?? 2,
      // 방 안 식사 (기본 상관없음)
      eatInRoom: json['eat_in_room']?.toString() ?? '상관없음',
      // 방 안 통화 (기본 상관없음)
      callInRoom: json['call_in_room']?.toString() ?? '상관없음',
      // 잠귀 (기본 X)
      lightSleeper: json['light_sleeper']?.toString() ?? 'X',
      // 코골이 (기본 X)
      snoring: json['snoring']?.toString() ?? 'X',
      // 중요도 순서 (없으면 기본 순서)
      rank3Priorities:
          (json['rank3_priorities'] as List?)
              // 각 값을 글자로
              ?.map((e) => e.toString())
              // 목록으로
              .toList() ??
          habitItems,
    );
  }

  // AI·화면이 쓰는 Roommate로 바꾼다
  Roommate toRoommate() {
    // 같은 Map을 거쳐 변환
    return Roommate.fromJson(toJson());
  }
}

/// 학교 명단으로 만든 학생 계정 (users 문서의 학번·실명·닉네임)
class StudentAccount {
  // 학번
  final String studentId;
  // 실명
  final String name;
  // 닉네임
  final String nickname;

  // 생성자
  const StudentAccount({
    // 학번
    required this.studentId,
    // 실명
    required this.name,
    // 닉네임
    required this.nickname,
  });
}

/// 학번 + 이름 한 쌍 (학번이 식별자, 이름은 화면 표시용)
class StudentRef {
  // 학번
  final String id;
  // 이름
  final String name;

  // 생성자
  const StudentRef({required this.id, required this.name});
}

/// 룸메이트 신청(likes 문서) 상태
class RequestStatus {
  // 대기
  static const pending = 'pending';
  // 수락
  static const accepted = 'accepted';
  // 거절
  static const rejected = 'rejected';
  // 둘 중 한 명이 다른 학생과 확정되어 자동으로 종료된 신청
  static const closed = 'closed';
}

/// 보낸/받은 룸메이트 신청 한 건
class RoommateRequest {
  // 보낸 학번
  final String fromId;
  // 보낸 닉네임
  final String fromName;
  // 받는 학번
  final String toId;
  // 받는 닉네임
  final String toName;
  // 상태
  final String status;

  /// 최종 확정을 요청한 학번 (2단계 확정의 1단계). 요청이 없으면 null
  final String? confirmRequestedBy;

  // 생성자
  RoommateRequest({
    // 보낸 학번
    required this.fromId,
    // 보낸 닉네임
    required this.fromName,
    // 받는 학번
    required this.toId,
    // 받는 닉네임
    required this.toName,
    // 상태
    required this.status,
    // 확정 요청자
    this.confirmRequestedBy,
  });

  // likes 문서 Map → 신청 객체
  factory RoommateRequest.fromDoc(Map<String, dynamic> data) {
    // 각 필드를 읽는다 (없으면 빈 글자)
    return RoommateRequest(
      // 보낸 학번
      fromId: data['fromId']?.toString() ?? '',
      // 보낸 닉네임
      fromName: data['fromName']?.toString() ?? '',
      // 받는 학번
      toId: data['toId']?.toString() ?? '',
      // 받는 닉네임
      toName: data['toName']?.toString() ?? '',
      // status 필드가 없는 문서는 대기 상태로 간주
      status: data['status']?.toString() ?? RequestStatus.pending,
      // 확정 요청자
      confirmRequestedBy: data['confirmRequestedBy']?.toString(),
    );
  }
}

/// 쪽지 한 건
class ChatMessage {
  // 시스템 메시지의 보낸 사람 값
  static const systemSender = 'SYSTEM';

  // 보낸 학번
  final String senderId; // 보낸 사람 학번 (시스템 메시지는 'SYSTEM')
  // 보낸 이름
  final String senderName;
  // 내용
  final String text;
  // 보낸 시각 (서버 시각이 아직 없으면 null)
  final DateTime? createdAt;

  // 생성자
  ChatMessage({
    // 보낸 학번
    required this.senderId,
    // 보낸 이름
    required this.senderName,
    // 내용
    required this.text,
    // 시각
    this.createdAt,
  });

  // 시스템 메시지인지
  bool get isSystem => senderId == systemSender;

  // 'HH:MM' 시각 글자
  String get timeText {
    // 시각이 없으면 지금 시각
    final t = createdAt ?? DateTime.now();
    // 두 자리 시:분
    return formatHhmm(t.hour, t.minute);
  }
}

/// 학생이 고른 매칭 방식 (users 문서의 matching_preference 필드에 저장)
class MatchingPreference {
  // 직접 고르기
  static const choose = 'choose'; // 추천을 보고 직접 고를게요
  // 자동 매칭
  static const auto = 'auto'; // 기숙사에서 AI로 자동 매칭해 주세요 (기본값)

  /// 저장된 값을 읽는다. 'choose'가 아니면 (없을 때 포함) 기본값인 자동 매칭
  static String normalize(Object? value) => value == choose ? choose : auto;
}

/// 룸메이트 신청 기간 (settings/application 문서의 deadline 필드)
class ApplicationPeriod {
  /// 신청 마감 시각. null 이면 마감일이 아직 정해지지 않은 것(신청 가능)
  final DateTime? deadline;

  // 생성자
  const ApplicationPeriod({this.deadline});

  // 지금 신청할 수 있는지 (마감일이 없거나 아직 안 지났으면)
  bool get isOpen => deadline == null || DateTime.now().isBefore(deadline!);

  /// 예: "12월 15일 (화) 23:59"
  String get deadlineText {
    // 마감일
    final d = deadline;
    // 없으면 미정
    if (d == null) return '마감일 미정';
    // '월 일 (요일) 시:분' (두 글자를 이어 붙인 문자열)
    return '${d.month}월 ${d.day}일 (${weekdayShort[d.weekday - 1]}) '
        '${formatHhmm(d.hour, d.minute)}';
  }

  /// 예: "D-3", "D-DAY", "마감" (마감일이 없으면 빈 문자열)
  String get dDayText {
    // 마감일
    final d = deadline;
    // 없으면 빈 글자
    if (d == null) return '';
    // 지났으면 '마감'
    if (!isOpen) return '마감';
    // 지금
    final now = DateTime.now();
    // 날짜만 비교한 남은 일수
    final days = DateTime(
      // 마감 연도
      d.year,
      // 마감 월
      d.month,
      // 마감 일
      d.day,
      // 오늘 날짜와의 차이 (일)
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    // 0이면 D-DAY, 아니면 D-n
    return days == 0 ? 'D-DAY' : 'D-$days';
  }
}

/// 상대가 이미 수락한 신청을 확인 없이 취소하려 할 때 던진다.
/// 화면은 확인 창을 띄운 뒤 confirmCancelAccepted: true로 다시 호출한다.
class AcceptedRequestCancelException implements UserFacingException {
  // 상대 닉네임
  final String targetName;

  // 생성자
  AcceptedRequestCancelException(this.targetName);

  // 화면에 보일 문구
  @override
  String toString() => '이미 수락된 신청이에요.';
}

/// 최종 매칭 확정(승인) 결과
enum ConfirmMatchResult {
  // 성공
  success,
  // 내가 이미 다른 사람과 확정
  iAmAlreadyMatched,
  // 상대가 이미 다른 사람과 확정
  partnerAlreadyMatched,
  // 수락 전
  notAccepted, // 두 사람 사이에 수락된 신청이 없음
  // 요청 없음
  notRequested, // 상대가 확정을 요청하지 않았음 (요청한 사람은 스스로 승인할 수 없음)
  // 내 프로필 없음
  noProfile,
}

/// 최종 확정 요청(1단계) 결과
enum ConfirmRequestResult {
  // 요청 성공
  requested,
  // 이미 요청함
  alreadyRequested, // 내가 이미 요청함 (상대 승인 대기)
  // 상대가 먼저 요청
  partnerRequested, // 상대가 먼저 요청함 → 내가 승인하면 됨
  // 내가 이미 확정
  iAmAlreadyMatched,
  // 상대가 이미 확정
  partnerAlreadyMatched,
  // 수락 전
  notAccepted,
}

/// 두 사람 사이의 확정 진행 상태
class PairConfirmState {
  // 수락 여부
  final bool accepted; // 두 사람 사이의 신청이 수락됐는지
  // 확정 요청자
  final String? requestedBy; // 확정을 요청한 학번 (없으면 null)

  // 생성자
  const PairConfirmState({required this.accepted, this.requestedBy});
}
