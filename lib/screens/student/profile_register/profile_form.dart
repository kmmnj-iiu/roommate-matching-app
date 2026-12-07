// TimeOfDay(시각)를 쓰기 위해 가져온다
import 'package:flutter/material.dart';

// 습관 항목, 시간 변환, 요일 이름을 가져온다
import 'package:dorm_mate/models/profile_constants.dart';
// 동 목록을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 저장할 프로필 모델(RegisteredUserProfile)을 가져온다
import 'package:dorm_mate/models/student_models.dart';

/// 내 정보 등록 화면에서 입력 중인 값 (네 단계가 함께 고친다).
/// 화면은 값을 바꾼 뒤 setState로 다시 그린다.
class ProfileForm {
  // 기숙사 동 (기본: 첫 번째 동, 101동)
  String dorm = Roommate.dorms.first;
  // 흡연 여부 (기본: 비흡연)
  String smoking = 'X';
  // 취침 시각 (기본 00:30)
  TimeOfDay sleepTime = const TimeOfDay(hour: 0, minute: 30);
  // 기상 시각 (기본 08:30)
  TimeOfDay wakeTime = const TimeOfDay(hour: 8, minute: 30);

  /// 월~금 첫 수업 시각과 '수업 없음' 체크
  // 요일별 첫 수업 시각 5개 (기본 09:00)
  List<TimeOfDay> dailyClassTimes = List<TimeOfDay>.filled(
    // 월~금 5칸
    5,
    // 모두 9시로 시작
    const TimeOfDay(hour: 9, minute: 0),
  );
  // 요일별 '수업 없음' 체크 5개 (기본: 모두 수업 있음)
  List<bool> dailyNoClass = List<bool>.filled(5, false);

  // 주당 음주 횟수
  int drink = 1;
  // 주당 청소 횟수
  int clean = 2;
  // 방 안 식사 (O / X / 상관없음)
  String eat = '상관없음';
  // 방 안 통화 (O / X / 상관없음)
  String call = '상관없음';
  // 잠귀가 예민한지
  bool lightSleep = false;
  // 코를 고는지
  bool snore = false;

  /// 생활습관 중요도 순서 (앞일수록 중요)
  List<String> priorities = List<String>.from(habitItems);

  // 빈 폼 (처음 등록할 때)
  ProfileForm();

  /// 저장된 프로필로 채운다 (수정할 때)
  ProfileForm.from(RegisteredUserProfile init) {
    // 동 (목록에 없는 값이면 첫 동으로)
    dorm = Roommate.normalizeDorm(init.dorm);
    // 흡연 여부
    smoking = init.smoking;
    // 취침 시각 (못 읽으면 00:30)
    sleepTime = _parse(init.sleep, const TimeOfDay(hour: 0, minute: 30));
    // 기상 시각 (못 읽으면 08:30)
    wakeTime = _parse(init.wake, const TimeOfDay(hour: 8, minute: 30));
    // 요일별 첫 수업 시각 5개를 만든다
    dailyClassTimes = List<TimeOfDay>.generate(5, (i) {
      // 저장된 i번째 요일 값
      final str = init.dailyFirstClasses[i];
      // 기본값 9시
      const nine = TimeOfDay(hour: 9, minute: 0);
      // 수업 없음이면 9시로 두고(체크박스로 표시), 아니면 시각을 읽는다
      return isNoClass(str) ? nine : _parse(str, nine);
    });
    // 요일별 '수업 없음' 체크 5개
    dailyNoClass = List<bool>.generate(
      // 5칸
      5,
      // 저장된 값이 수업 없음이면 체크
      (i) => isNoClass(init.dailyFirstClasses[i]),
    );
    // 음주 횟수
    drink = init.drinkingPerWeek;
    // 청소 횟수
    clean = init.cleaningPerWeek;
    // 방 안 식사
    eat = init.eatInRoom;
    // 방 안 통화
    call = init.callInRoom;
    // 잠귀 예민 ('O'면 true)
    lightSleep = init.lightSleeper == 'O';
    // 코골이 ('O'면 true)
    snore = init.snoring == 'O';
    // 중요도 순서 (복사본)
    priorities = List<String>.from(init.rank3Priorities);
  }

  // 'HH:MM'을 TimeOfDay로 바꾼다 (형식이 틀리면 fallback)
  static TimeOfDay _parse(String hhmm, TimeOfDay fallback) {
    // [시, 분] 또는 null
    final p = parseHhmm(hhmm);
    // 못 읽었으면 기본값, 읽었으면 그 시각
    return p == null ? fallback : TimeOfDay(hour: p[0], minute: p[1]);
  }

  /// 'HH:MM' 문자열
  static String format(TimeOfDay t) => formatHhmm(t.hour, t.minute);

  /// 중요도 순서 바꾸기 (ReorderableListView의 onReorderItem: [newIndex]는 이미 뺀 뒤의 자리)
  void reorderPriority(int oldIndex, int newIndex) {
    // 원래 자리에서 빼서 새 자리에 넣는다
    priorities.insert(newIndex, priorities.removeAt(oldIndex));
  }

  /// 저장할 프로필. 학번은 로그인 계정 것을 쓰고, 실명·닉네임은 계정(학교 명단)에 따로 있다
  RegisteredUserProfile toProfile({required String studentId}) {
    // 요일별 첫 수업 글자 5개 ('09:00' 또는 '수업 없음')
    final daily = List<String>.generate(
      // 5칸
      5,
      // 체크했으면 '수업 없음', 아니면 시각 글자
      (i) => dailyNoClass[i] ? noClassText : format(dailyClassTimes[i]),
    );
    // 프로필 객체를 만든다
    return RegisteredUserProfile(
      // 로그인한 학번
      studentId: studentId,
      // 이름은 저장하지 않는다 (명단에 있음)
      name: '',
      // 동
      dorm: dorm,
      // 흡연 여부
      smoking: smoking,
      // 취침 'HH:MM'
      sleep: format(sleepTime),
      // 기상 'HH:MM'
      wake: format(wakeTime),
      // '월 09:00, 화 수업 없음, ...' 요약 글자
      firstClass: List<String>.generate(
        // 5칸
        5,
        // '요일 값'
        (i) => '${weekdayShort[i]} ${daily[i]}',
        // 쉼표로 잇는다
      ).join(', '),
      // 요일별 값 목록
      dailyFirstClasses: daily,
      // 음주 횟수
      drinkingPerWeek: drink,
      // 청소 횟수
      cleaningPerWeek: clean,
      // 방 안 식사
      eatInRoom: eat,
      // 방 안 통화
      callInRoom: call,
      // 잠귀 예민 'O'/'X'
      lightSleeper: lightSleep ? 'O' : 'X',
      // 코골이 'O'/'X'
      snoring: snore ? 'O' : 'X',
      // 중요도 순서
      rank3Priorities: priorities,
    );
  }
}
