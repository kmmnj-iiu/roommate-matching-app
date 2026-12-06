import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/models/profile_constants.dart';

class RegisteredUserProfile {
  final String studentId; // 학번 (로그인 계정에서 결정되며 수정 불가)
  final String name; // 실명 (학교 명단에서 오며 학생이 바꿀 수 없음)
  final String nickname; // 학생끼리 보는 이름
  final String dorm;
  final String smoking;
  final String sleep;
  final String wake;
  final String firstClass;
  final List<String> dailyFirstClasses;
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
    this.nickname = '',
    required this.dorm,
    required this.smoking,
    required this.sleep,
    required this.wake,
    required this.firstClass,
    required this.dailyFirstClasses,
    required this.drinkingPerWeek,
    required this.cleaningPerWeek,
    required this.eatInRoom,
    required this.callInRoom,
    required this.lightSleeper,
    required this.snoring,
    required this.rank3Priorities,
  });

  String get displayName => Roommate.displayNameOf(nickname);

  /// users 문서에 생활 프로필까지 등록됐는지 (학교 명단만 있으면 false)
  static bool isRegistered(Map<String, dynamic> json) => json['sleep'] != null;

  Map<String, dynamic> toJson() => {
    'student_id': studentId,
    'name': name,
    'nickname': nickname,
    'dorm': dorm,
    'smoking': smoking,
    'sleep': sleep,
    'wake': wake,
    'first_class': firstClass,
    'daily_first_classes': dailyFirstClasses,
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
      nickname: json['nickname']?.toString() ?? '',
      dorm: Roommate.normalizeDorm(json['dorm']),
      smoking: json['smoking']?.toString() ?? 'X',
      sleep: json['sleep']?.toString() ?? '00:30',
      wake: json['wake']?.toString() ?? '08:30',
      firstClass: fallbackFirst,
      dailyFirstClasses: (parsedDaily != null && parsedDaily.length == 5)
          ? parsedDaily
          : List<String>.filled(
              5,
              isNoClass(fallbackFirst) ? noClassText : fallbackFirst,
            ),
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
          habitItems,
    );
  }

  Roommate toRoommate() {
    return Roommate.fromJson(toJson());
  }
}

/// 학교 명단으로 만든 학생 계정 (users 문서의 학번·실명·닉네임)
class StudentAccount {
  final String studentId;
  final String name;
  final String nickname;

  const StudentAccount({
    required this.studentId,
    required this.name,
    required this.nickname,
  });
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
    return formatHhmm(t.hour, t.minute);
  }

  /// 날짜 구분선용 날짜 (보내는 중이라 시각이 아직 없으면 오늘)
  DateTime get day {
    final t = createdAt ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  /// 날짜 구분선 문구, 예: 12월 6일 (토)
  String get dayText {
    final d = day;
    return '${d.month}월 ${d.day}일 (${weekdayShort[d.weekday - 1]})';
  }
}

/// 학생이 고른 매칭 방식 (users 문서의 matching_preference 필드에 저장)
class MatchingPreference {
  static const choose = 'choose'; // 추천을 보고 직접 고를게요 (기본값)
  static const auto = 'auto'; // 기숙사에서 AI로 자동 매칭해 주세요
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
    return '${d.month}월 ${d.day}일 (${weekdayShort[d.weekday - 1]}) '
        '${formatHhmm(d.hour, d.minute)}';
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
