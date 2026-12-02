import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/services/gemini_client.dart';

/// AI가 GPS 기록을 보고 판단한 한 학생의 기숙사 체류 결과
class StayAnalysis {
  final double ratio; // 08~24시 중 기숙사에 있던 비율(%)
  final String level; // 거의 없음 / 중간 / 많음
  final String summary; // 체류 패턴 한 문장

  StayAnalysis({
    required this.ratio,
    required this.level,
    required this.summary,
  });

  Map<String, dynamic> toJson() => {
    'ratio': ratio,
    'level': level,
    'summary': summary,
  };

  factory StayAnalysis.fromJson(Map<String, dynamic> j) => StayAnalysis(
    ratio: (j['ratio'] as num).toDouble(),
    level: j['level'].toString(),
    summary: j['summary']?.toString() ?? '',
  );
}

/// 지난 학기 GPS 지오펜싱 기록(가상 데이터)으로 학생별 기숙사 체류 비율을 AI가 분석한다.
///
/// - 앱이 하는 일: 진입(ENTER)/이탈(EXIT) 로그를 이어 붙여 '날짜별로 101동 안에 있던 시간'을 복원하고,
///   요일별·주차별 평균 시간으로 요약해서 AI에게 보낸다 (원본 로그 약 2.8만 건을 그대로 보낼 수는 없음).
/// - AI가 하는 일: 그 기록을 보고 체류 비율(%), 체류 수준(거의 없음/중간/많음), 패턴 요약을 판단한다.
///   앱이 직접 비율이나 수준을 정하지 않으며, AI가 실패하면 예외를 던진다.
/// - 결과는 Firestore `stay_analysis/{학번}`에 한 번만 저장하고 모든 기기(학생·선생님)가 같이 쓴다.
///   그래서 기기마다 AI 결과가 달라지지 않고, AI 사용량도 한 번만 든다.
class DormStayService {
  /// 지난 학기 101동 60명의 지오펜싱 진입(ENTER)/이탈(EXIT) 로그 (가상 데이터)
  /// 열: timestamp,date,day_of_week,student_id,student_name,dorm,zone_name,event_type,
  ///     latitude,longitude,is_in_dorm,stay_duration_min
  static const eventsAsset =
      'assets/virtual/dorm_geofence_101_60students_2026_1sem.csv';

  /// 로그가 다루는 학기: 2026년 1학기, 3월 2일(월)부터 16주
  static final semesterStart = DateTime(2026, 3, 2);
  static const semesterWeeks = 16;

  /// 하루 중 체류 시간을 재는 구간: 08:00~24:00 (수면 시간 제외)
  static const windowStartMin = 8 * 60;
  static const windowEndMin = 24 * 60;
  static double get windowHours => (windowEndMin - windowStartMin) / 60;

  /// 분석 결과를 저장하는 Firestore 컬렉션
  static const _collection = 'stay_analysis';

  /// GPS 데이터가 바뀌면 이 값을 바꾼다. 버전이 다른 저장본은 쓰지 않고 다시 분석한다
  static const _dataVersion = 'stay_analysis_2026_1_v3';

  static Map<String, List<double>>? _dailyHours; // 학번 → 날짜별 체류 시간(시간)
  static Map<String, StayAnalysis>? _cache;

  // ---------------------------------------------------------------- GPS 로그 → 날짜별 체류 시간
  static Future<Map<String, List<double>>> _loadDailyHours() async {
    if (_dailyHours != null) return _dailyHours!;
    final csv = await rootBundle.loadString(eventsAsset);
    // 수만 줄을 읽는 동안 화면이 멈추지 않도록 별도 isolate에서 처리
    _dailyHours = await compute(parseDailyHours, {
      'csv': csv,
      'start': semesterStart.toIso8601String().substring(0, 10),
      'days': semesterWeeks * 7,
    });
    return _dailyHours!;
  }

  /// GPS 기록이 있는 학생인지
  static Future<bool> hasGpsData(String studentId) async =>
      (await _loadDailyHours()).containsKey(studentId);

  /// AI에게 보낼 요약: 요일별·주차별 하루 평균 체류 시간
  static Map<String, dynamic> _summaryFor(String id, List<double> daily) {
    final weekday = List<double>.filled(7, 0);
    final weekdayCount = List<int>.filled(7, 0);
    final weeks = daily.length ~/ 7;
    final weekly = <double>[];
    for (var w = 0; w < weeks; w++) {
      var sum = 0.0;
      for (var d = 0; d < 7; d++) {
        final h = daily[w * 7 + d];
        sum += h;
        weekday[d] += h; // 학기 시작일이 월요일
        weekdayCount[d]++;
      }
      weekly.add(sum / 7);
    }
    double r1(double v) => (v * 10).round() / 10;
    return {
      'id': id,
      'weekday_avg_hours': [
        for (var d = 0; d < 7; d++) r1(weekday[d] / weekdayCount[d]),
      ],
      'weekly_avg_hours': weekly.map(r1).toList(),
    };
  }

  // ---------------------------------------------------------------- 저장된 결과 (Firestore)
  static CollectionReference<Map<String, dynamic>> get _store =>
      FirebaseFirestore.instance.collection(_collection);

  /// Firestore에 저장된 분석 결과를 읽는다 (앱이 켜져 있는 동안은 메모리에 보관).
  /// [refresh]가 true면 다른 기기가 그 사이 저장한 결과도 다시 읽는다.
  static Future<Map<String, StayAnalysis>> _loadCache({
    bool refresh = false,
  }) async {
    if (_cache != null && !refresh) return _cache!;
    final snap = await _store
        .where('dataVersion', isEqualTo: _dataVersion)
        .get();
    _cache = {
      for (final doc in snap.docs) doc.id: StayAnalysis.fromJson(doc.data()),
    };
    return _cache!;
  }

  /// 새로 분석한 결과를 Firestore에 저장한다 (학생 한 명당 문서 하나)
  static Future<void> _saveResults(Map<String, StayAnalysis> results) async {
    final batch = FirebaseFirestore.instance.batch();
    results.forEach((id, a) {
      batch.set(_store.doc(id), {
        ...a.toJson(),
        'dataVersion': _dataVersion,
        'analyzedAt': FieldValue.serverTimestamp(),
      });
    });
    await batch.commit();
  }

  /// Firestore 오류를 안내 문구로 바꾼다 (보안 규칙이 아직 반영되지 않은 경우 등)
  static Exception _storeError(Object e) {
    if (e is FirebaseException && e.code == 'permission-denied') {
      return Exception(
        '기숙사 체류 분석 결과를 저장할 권한이 없어요. '
        'Firebase 콘솔의 Firestore 보안 규칙에 stay_analysis 규칙을 추가해 주세요.',
      );
    }
    return e is Exception ? e : Exception(e.toString());
  }

  /// 이미 분석해 둔 결과만 붙인 복사본을 같은 순서로 돌려준다 (AI 호출 없음).
  /// 화면 표시용이라 읽기에 실패하면 받은 목록을 그대로 돌려준다.
  static Future<List<Roommate>> withCachedStay(List<Roommate> people) async {
    final Map<String, StayAnalysis> cache;
    try {
      cache = await _loadCache();
    } catch (e) {
      debugPrint('체류 분석 결과 읽기 실패: $e');
      return people;
    }
    return [
      for (final r in people)
        cache[r.studentId] == null ? r : _withAnalysis(r, cache[r.studentId]!),
    ];
  }

  static Roommate _withAnalysis(Roommate r, StayAnalysis a) =>
      r.withStay(level: a.level, ratio: a.ratio, summary: a.summary);

  /// 주어진 학생들의 체류를 분석한 복사본을 같은 순서로 돌려준다.
  /// 아직 분석하지 않은 학생만 AI에게 보내고, GPS 기록이 없는 학생은 'GPS 데이터 없음'으로 둔다.
  static Future<List<Roommate>> analyze(
    List<Roommate> people, {
    void Function(String message)? onProgress,
  }) async {
    final list = people;
    final daily = await _loadDailyHours();
    final Map<String, StayAnalysis> cache;
    try {
      // 다른 기기(학생·선생님)가 그 사이 분석해 둔 결과가 있으면 그것을 쓴다
      cache = await _loadCache(refresh: true);
    } catch (e) {
      throw _storeError(e);
    }

    final todo = <String>{
      for (final r in list)
        if (daily.containsKey(r.studentId) && !cache.containsKey(r.studentId))
          r.studentId,
    }.toList()..sort();

    const batchSize = 60; // 학생 한 명당 숫자 23개라 60명도 한 번에 보낼 수 있음
    for (var i = 0; i < todo.length; i += batchSize) {
      final batch = todo.sublist(
        i,
        i + batchSize > todo.length ? todo.length : i + batchSize,
      );
      onProgress?.call('AI가 GPS 기록으로 기숙사 체류 시간을 분석 중이에요 (${batch.length}명)');
      final result = await _requestAnalysis([
        for (final id in batch) _summaryFor(id, daily[id]!),
      ]);
      final missing = batch.where((id) => !result.containsKey(id)).toList();
      if (missing.isNotEmpty) {
        // 빠진 학생만 한 번 더 요청
        result.addAll(
          await _requestAnalysis([
            for (final id in missing) _summaryFor(id, daily[id]!),
          ]),
        );
      }
      final stillMissing = batch.where((id) => !result.containsKey(id));
      if (stillMissing.isNotEmpty) {
        throw Exception(
          'AI가 일부 학생(${stillMissing.length}명)의 기숙사 체류 분석을 하지 못했어요. 잠시 후 다시 시도해 주세요.',
        );
      }
      final fresh = {
        for (final id in batch)
          if (result[id] != null) id: result[id]!,
      };
      try {
        await _saveResults(fresh);
      } catch (e) {
        throw _storeError(e);
      }
      cache.addAll(fresh);
    }

    return [
      for (final r in list)
        if (cache[r.studentId] != null)
          _withAnalysis(r, cache[r.studentId]!)
        else if (!daily.containsKey(r.studentId))
          r.withStay(level: Roommate.noGpsStay)
        else
          r,
    ];
  }

  static Future<Map<String, StayAnalysis>> _requestAnalysis(
    List<Map<String, dynamic>> summaries,
  ) {
    final prompt =
        '''
기숙사 생활 분석가로서, 101동 기숙사생들의 지난 학기(${semesterStart.year}년 ${semesterStart.month}월 ${semesterStart.day}일부터 $semesterWeeks주) GPS 지오펜싱 기록을 보고 학생마다 기숙사 체류 비율과 체류 수준을 판단하라.

[데이터 설명]
- 기숙사 101동 지오펜스의 진입·이탈 기록으로 복원한 '101동 안에 있던 시간'이다. 본가·교외에 있던 시간은 기숙사 밖으로 본다.
- 기준 시간대는 매일 08:00~24:00 (하루 ${windowHours.toInt()}시간)이며 수면 시간은 제외했다.
- weekday_avg_hours: 월~일 요일별 하루 평균 체류 시간 (7개)
- weekly_avg_hours: 1~$semesterWeeks주차 하루 평균 체류 시간 ($semesterWeeks개)

[판단 기준]
- stay_ratio: 학기 전체 기준 시간 중 101동에 있던 비율(%). 정수
- stay_level: '거의 없음'(대략 30% 미만), '중간'(대략 30~50%), '많음'(대략 50% 이상). 경계에 가까우면 주말 패턴과 주차별 흐름도 보고 판단한다
- summary: 체류 패턴을 룸메이트가 알면 좋을 관점으로 한국어 한 문장 (예: "주말에는 대부분 기숙사를 비우고 평일 저녁에는 방에 있는 편이에요")

학생 기록: ${jsonEncode(summaries)}

다른 설명 없이 순수 JSON 배열만 출력 (학생 ${summaries.length}명 모두):
[{"id":"학번 그대로","stay_ratio":45,"stay_level":"중간","summary":"한 문장"}]
''';

    const levels = {'거의 없음', '중간', '많음'};
    return GeminiClient.generateJson(
      prompt,
      (json) {
        final out = <String, StayAnalysis>{};
        for (final item in json as List) {
          final id = item['id']?.toString();
          final ratio = item['stay_ratio'];
          final level = item['stay_level']?.toString();
          if (id == null || ratio is! num || !levels.contains(level)) continue;
          out[id] = StayAnalysis(
            ratio: ratio.toDouble().clamp(0, 100).toDouble(),
            level: level!,
            summary: item['summary']?.toString() ?? '',
          );
        }
        return out;
      },
      timeout: const Duration(seconds: 120),
      maxModels: 3,
    );
  }
}

/// isolate에서 실행: CSV 진입·이탈 로그 → 학번별 날짜별 101동 체류 시간(08~24시, 시간 단위)
///
/// 열 이름으로 찾으므로 열 순서가 바뀌어도 된다. 기숙사 행은 is_in_dorm = 1 (없으면 zone_name이 '기숙사'로 시작).
/// 기록이 가끔 빠지거나 꼬일 수 있어서 다음처럼 보정한다.
/// - 기숙사 안에 있는데 다른 구역 ENTER가 오면 → 그 시각에 기숙사를 나간 것으로 본다 (EXIT 누락)
/// - 기숙사 밖인데 기숙사 EXIT가 오면 → 직전 기록 시각부터 기숙사에 있던 것으로 본다 (ENTER 누락)
@visibleForTesting
Map<String, List<double>> parseDailyHours(Map<String, dynamic> args) {
  var csv = args['csv'] as String;
  // 엑셀로 저장한 CSV 맨 앞의 BOM 제거
  if (csv.isNotEmpty && csv.codeUnitAt(0) == 0xFEFF) csv = csv.substring(1);
  final days = args['days'] as int;
  final p = (args['start'] as String).split('-').map(int.parse).toList();
  // 시각은 모두 한국 시간이므로, 기기 시간대와 상관없게 UTC로 놓고 계산한다
  final start = DateTime.utc(p[0], p[1], p[2]);
  final endSec = days * 86400;

  final lines = const LineSplitter().convert(csv);
  if (lines.isEmpty) return {};
  final header = lines.first.split(',').map((h) => h.trim()).toList();
  int col(String name) {
    final i = header.indexOf(name);
    if (i < 0) throw FormatException('GPS 데이터에 $name 열이 없어요');
    return i;
  }

  final cTime = col('timestamp');
  final cId = col('student_id');
  final cZone = col('zone_name');
  final cType = col('event_type');
  final cInDorm = header.indexOf('is_in_dorm');

  final hours = <String, List<double>>{};
  final inside = <String, bool>{};
  final since = <String, int>{};
  final lastEvent = <String, int>{};

  void addStay(String id, int fromSec, int toSec) {
    final arr = hours.putIfAbsent(id, () => List<double>.filled(days, 0));
    var cur = fromSec < 0 ? 0 : fromSec;
    final end = toSec > endSec ? endSec : toSec;
    while (cur < end) {
      final day = cur ~/ 86400;
      final dayStart = day * 86400;
      final windowStart = dayStart + DormStayService.windowStartMin * 60;
      final windowEnd = dayStart + DormStayService.windowEndMin * 60;
      final lo = cur > windowStart ? cur : windowStart;
      final hi = end < windowEnd ? end : windowEnd;
      if (hi > lo) arr[day] += (hi - lo) / 3600;
      cur = dayStart + 86400;
    }
  }

  for (var i = 1; i < lines.length; i++) {
    final c = lines[i].split(',');
    if (c.length <= cType || c.length <= cId) continue;
    final id = c[cId].trim();
    // "2026-03-02 08:49:00" → UTC로 읽기
    final when = DateTime.tryParse(
      '${c[cTime].trim().replaceFirst(' ', 'T')}Z',
    );
    if (id.isEmpty || when == null) continue;
    final t = when.difference(start).inSeconds;
    final isDorm = cInDorm >= 0 && cInDorm < c.length
        ? c[cInDorm].trim() == '1'
        : c[cZone].trim().startsWith('기숙사');
    final isEnter = c[cType].trim().toUpperCase() == 'ENTER';
    hours.putIfAbsent(id, () => List<double>.filled(days, 0));

    // 학기 첫 기록 전에는 기숙사에 있었다고 본다 (첫 기록이 기숙사 EXIT인 경우)
    final wasInside = inside[id] ?? (isDorm && !isEnter);
    if (inside[id] == null && wasInside) since[id] = 0;

    if (isDorm && isEnter) {
      if (!wasInside) since[id] = t;
      inside[id] = true;
    } else if (isDorm && !isEnter) {
      final from = wasInside ? since[id]! : (lastEvent[id] ?? t);
      addStay(id, from, t);
      inside[id] = false;
    } else if (isEnter && wasInside) {
      addStay(id, since[id]!, t); // 기숙사 EXIT가 빠진 경우
      inside[id] = false;
    } else {
      inside[id] = wasInside;
    }
    lastEvent[id] = t;
  }
  inside.forEach((id, isIn) {
    if (isIn) addStay(id, since[id]!, endSec);
  });
  return hours;
}
