import 'package:flutter/material.dart';

import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';

/// 내 정보 등록 화면에서 입력 중인 값 (네 단계가 함께 고친다).
/// 화면은 값을 바꾼 뒤 setState로 다시 그린다.
class ProfileForm {
  String dorm = Roommate.dorms.first;
  String smoking = 'X';
  TimeOfDay sleepTime = const TimeOfDay(hour: 0, minute: 30);
  TimeOfDay wakeTime = const TimeOfDay(hour: 8, minute: 30);

  /// 월~금 첫 수업 시각과 '수업 없음' 체크
  List<TimeOfDay> dailyClassTimes = List<TimeOfDay>.filled(
    5,
    const TimeOfDay(hour: 9, minute: 0),
  );
  List<bool> dailyNoClass = List<bool>.filled(5, false);

  int drink = 1;
  int clean = 2;
  String eat = '상관없음';
  String call = '상관없음';
  bool lightSleep = false;
  bool snore = false;

  /// 생활습관 중요도 순서 (앞일수록 중요)
  List<String> priorities = List<String>.from(habitItems);

  ProfileForm();

  /// 저장된 프로필로 채운다 (수정할 때)
  ProfileForm.from(RegisteredUserProfile init) {
    dorm = Roommate.normalizeDorm(init.dorm);
    smoking = init.smoking;
    sleepTime = _parse(init.sleep, const TimeOfDay(hour: 0, minute: 30));
    wakeTime = _parse(init.wake, const TimeOfDay(hour: 8, minute: 30));
    dailyClassTimes = List<TimeOfDay>.generate(5, (i) {
      final str = init.dailyFirstClasses[i];
      const nine = TimeOfDay(hour: 9, minute: 0);
      return isNoClass(str) ? nine : _parse(str, nine);
    });
    dailyNoClass = List<bool>.generate(
      5,
      (i) => isNoClass(init.dailyFirstClasses[i]),
    );
    drink = init.drinkingPerWeek;
    clean = init.cleaningPerWeek;
    eat = init.eatInRoom;
    call = init.callInRoom;
    lightSleep = init.lightSleeper == 'O';
    snore = init.snoring == 'O';
    priorities = List<String>.from(init.rank3Priorities);
  }

  static TimeOfDay _parse(String hhmm, TimeOfDay fallback) {
    final p = parseHhmm(hhmm);
    return p == null ? fallback : TimeOfDay(hour: p[0], minute: p[1]);
  }

  /// 'HH:MM' 문자열
  static String format(TimeOfDay t) => formatHhmm(t.hour, t.minute);

  /// 중요도 순서 바꾸기 (ReorderableListView의 onReorderItem: [newIndex]는 이미 뺀 뒤의 자리)
  void reorderPriority(int oldIndex, int newIndex) {
    priorities.insert(newIndex, priorities.removeAt(oldIndex));
  }

  /// 저장할 프로필. 학번은 로그인 계정 것을 쓰고, 실명·닉네임은 계정(학교 명단)에 따로 있다
  RegisteredUserProfile toProfile({required String studentId}) {
    final daily = List<String>.generate(
      5,
      (i) => dailyNoClass[i] ? noClassText : format(dailyClassTimes[i]),
    );
    return RegisteredUserProfile(
      studentId: studentId,
      name: '',
      dorm: dorm,
      smoking: smoking,
      sleep: format(sleepTime),
      wake: format(wakeTime),
      firstClass: List<String>.generate(
        5,
        (i) => '${weekdayShort[i]} ${daily[i]}',
      ).join(', '),
      dailyFirstClasses: daily,
      drinkingPerWeek: drink,
      cleaningPerWeek: clean,
      eatInRoom: eat,
      callInRoom: call,
      lightSleeper: lightSleep ? 'O' : 'X',
      snoring: snore ? 'O' : 'X',
      rank3Priorities: priorities,
    );
  }
}
