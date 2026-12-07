// JSON 변환, 줄 나누기(LineSplitter)를 위해 가져온다
import 'dart:convert';

// Firestore를 쓰기 위해 가져온다
import 'package:cloud_firestore/cloud_firestore.dart';
// compute(별도 isolate 실행), debugPrint를 쓰기 위해 가져온다
import 'package:flutter/foundation.dart';
// 앱에 포함된 파일(rootBundle)을 읽기 위해 가져온다
import 'package:flutter/services.dart';

// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// Gemini 요청 도구를 가져온다
import 'package:dorm_mate/services/gemini_client.dart';
// Firestore 경로 모음을 가져온다
import 'package:dorm_mate/services/firestore_refs.dart';
// 체류 분석 결과 모델을 가져온다
import 'package:dorm_mate/models/stay_analysis.dart';

/// 지난 학기 GPS 지오펜싱 기록(가상 데이터)으로 학생별 기숙사 체류 비율을 AI가 분석한다.
///
/// - 앱이 하는 일: 진입(ENTER)/이탈(EXIT) 로그를 이어 붙여 '날짜별로 101동 안에 있던 시간'을 복원하고,
///   요일별·주차별 평균 시간으로 요약해서 AI에게 보낸다 (원본 로그 약 3.3만 건을 그대로 보낼 수는 없음).
/// - AI가 하는 일: 그 기록을 보고 체류 비율(%), 체류 수준(거의 없음/중간/많음), 패턴 요약을 판단한다.
///   앱이 직접 비율이나 수준을 정하지 않으며, AI가 실패하면 예외를 던진다.
/// - 결과는 Firestore `stay_analysis/{학번}`에 한 번만 저장하고 모든 기기(학생·선생님)가 같이 쓴다.
///   그래서 기기마다 AI 결과가 달라지지 않고, AI 사용량도 한 번만 든다.
class DormStayService {
  /// 지난 학기 101동 60명의 지오펜싱 진입(ENTER)/이탈(EXIT) 로그 (가상 데이터)
  /// 열: timestamp,date,day_of_week,student_id,student_name,dorm,zone_name,event_type,
  ///     latitude,longitude,is_in_dorm,stay_duration_min
  static const eventsAsset =
      // 파일 경로
      'assets/virtual/dorm_geofence_101_60students_2026_1sem.csv';

  /// 로그가 다루는 학기: 2026년 1학기, 3월 2일(월)부터 16주
  static final semesterStart = DateTime(2026, 3, 2);
  // 학기 주 수
  static const semesterWeeks = 16;

  /// 하루 중 체류 시간을 재는 구간: 08:00~24:00 (수면 시간 제외)
  static const windowStartMin = 8 * 60;
  // 구간 끝 (분)
  static const windowEndMin = 24 * 60;
  // 구간 길이 (시간) = 16
  static double get windowHours => (windowEndMin - windowStartMin) / 60;

  /// GPS 데이터가 바뀌면 이 값을 바꾼다. 버전이 다른 저장본은 쓰지 않고 다시 분석한다
  static const _dataVersion = 'stay_analysis_2026_1_v4';

  // 한 번 계산한 날짜별 체류 시간 (메모리 보관)
  static Map<String, List<double>>? _dailyHours; // 학번 → 날짜별 체류 시간(시간)
  // 한 번 읽은 분석 결과 (메모리 보관)
  static Map<String, StayAnalysis>? _cache;

  // ---------------------------------------------------------------- GPS 로그 → 날짜별 체류 시간
  static Future<Map<String, List<double>>> _loadDailyHours() async {
    // 이미 계산했으면 그것을 쓴다
    if (_dailyHours != null) return _dailyHours!;
    // CSV 파일 전체를 글자로 읽는다
    final csv = await rootBundle.loadString(eventsAsset);
    // 수만 줄을 읽는 동안 화면이 멈추지 않도록 별도 isolate에서 처리
    _dailyHours = await compute(parseDailyHours, {
      // CSV 내용
      'csv': csv,
      // 학기 시작일 'YYYY-MM-DD'
      'start': semesterStart.toIso8601String().substring(0, 10),
      // 학기 일수 (16주 × 7일)
      'days': semesterWeeks * 7,
    });
    // 결과
    return _dailyHours!;
  }

  /// AI에게 보낼 요약: 요일별·주차별 하루 평균 체류 시간
  static Map<String, dynamic> _summaryFor(String id, List<double> daily) {
    // 요일별 합계 (월~일)
    final weekday = List<double>.filled(7, 0);
    // 요일별 날 수
    final weekdayCount = List<int>.filled(7, 0);
    // 주 수
    final weeks = daily.length ~/ 7;
    // 주차별 하루 평균
    final weekly = <double>[];
    // 주마다
    for (var w = 0; w < weeks; w++) {
      // 그 주 합계
      var sum = 0.0;
      // 요일마다
      for (var d = 0; d < 7; d++) {
        // 그날 체류 시간
        final h = daily[w * 7 + d];
        // 주 합계에 더하기
        sum += h;
        // 요일 합계에 더하기
        weekday[d] += h; // 학기 시작일이 월요일
        // 요일 날 수 증가
        weekdayCount[d]++;
      }
      // 주 하루 평균
      weekly.add(sum / 7);
    }
    // 소수점 1자리 반올림
    double r1(double v) => (v * 10).round() / 10;
    // 요약
    return {
      // 학번
      'id': id,
      // 요일별 평균 7개
      'weekday_avg_hours': [
        // 요일마다 평균
        for (var d = 0; d < 7; d++) r1(weekday[d] / weekdayCount[d]),
      ],
      // 주차별 평균 16개
      'weekly_avg_hours': weekly.map(r1).toList(),
    };
  }

  // ---------------------------------------------------------------- 저장된 결과 (Firestore)
  static CollectionReference<Map<String, dynamic>> get _store =>
      // stay_analysis 컬렉션
      FirestoreRefs.stayAnalysis;

  /// Firestore에 저장된 분석 결과를 읽는다 (앱이 켜져 있는 동안은 메모리에 보관).
  /// [refresh]가 true면 다른 기기가 그 사이 저장한 결과도 다시 읽는다.
  static Future<Map<String, StayAnalysis>> _loadCache({
    // 다시 읽을지
    bool refresh = false,
  }) async {
    // 이미 있고 다시 읽을 필요 없으면 그것
    if (_cache != null && !refresh) return _cache!;
    // 같은 데이터 버전의 결과만 읽는다
    final snap = await _store
        // 버전 조건
        .where('dataVersion', isEqualTo: _dataVersion)
        // 읽기
        .get();
    // 학번 → 결과
    _cache = {
      // 문서마다
      for (final doc in snap.docs) doc.id: StayAnalysis.fromJson(doc.data()),
    };
    // 결과
    return _cache!;
  }

  /// 새로 분석한 결과를 Firestore에 저장한다 (학생 한 명당 문서 하나)
  static Future<void> _saveResults(Map<String, StayAnalysis> results) async {
    // 한 번에 쓰는 배치
    final batch = FirebaseFirestore.instance.batch();
    // 결과마다
    results.forEach((id, a) {
      // stay_analysis/{학번}에 쓴다
      batch.set(_store.doc(id), {
        // 비율·수준·설명
        ...a.toJson(),
        // 데이터 버전
        'dataVersion': _dataVersion,
        // 분석 시각
        'analyzedAt': FieldValue.serverTimestamp(),
      });
    });
    // 저장
    await batch.commit();
  }

  /// Firestore 오류를 안내 문구로 바꾼다 (보안 규칙이 아직 반영되지 않은 경우 등)
  static Exception _storeError(Object e) {
    // 권한 오류면
    if (e is FirebaseException && e.code == 'permission-denied') {
      // 한국어 안내
      return Exception('체류 분석을 저장할 권한이 없어요.');
    }
    // 그 밖은 Exception으로 맞춰 돌려준다
    return e is Exception ? e : Exception(e.toString());
  }

  /// 이미 분석해 둔 결과만 붙인 복사본을 같은 순서로 돌려준다 (AI 호출 없음).
  /// 화면 표시용이라 읽기에 실패하면 받은 목록을 그대로 돌려준다.
  static Future<List<Roommate>> withCachedStay(List<Roommate> people) async {
    // 저장된 결과
    final Map<String, StayAnalysis> cache;
    // 읽기 시도
    try {
      // 저장본 읽기
      cache = await _loadCache();
      // 실패하면
    } catch (e) {
      // 로그
      debugPrint('체류 분석 결과 읽기 실패: $e');
      // 그대로 돌려준다
      return people;
    }
    // 같은 순서로
    return [
      // 학생마다
      for (final r in people)
        // 결과가 없으면 그대로, 있으면 붙인 복사본
        cache[r.studentId] == null ? r : _withAnalysis(r, cache[r.studentId]!),
    ];
  }

  // 분석 결과를 붙인 복사본
  static Roommate _withAnalysis(Roommate r, StayAnalysis a) =>
      // 수준·비율·설명
      r.withStay(level: a.level, ratio: a.ratio, summary: a.summary);

  /// 주어진 학생들의 체류를 분석한 복사본을 같은 순서로 돌려준다.
  /// 아직 분석하지 않은 학생만 AI에게 보내고, GPS 기록이 없는 학생은 'GPS 데이터 없음'으로 둔다.
  static Future<List<Roommate>> analyze(
    // 학생들
    List<Roommate> people, {
    // 진행 상황 알림
    void Function(String message)? onProgress,
  }) async {
    // 짧은 이름
    final list = people;
    // 날짜별 체류 시간
    final daily = await _loadDailyHours();
    // 저장된 결과
    final Map<String, StayAnalysis> cache;
    // 읽기 시도
    try {
      // 다른 기기(학생·선생님)가 그 사이 분석해 둔 결과가 있으면 그것을 쓴다
      cache = await _loadCache(refresh: true);
      // 실패하면
    } catch (e) {
      // 안내 예외
      throw _storeError(e);
    }

    // 분석해야 할 학번 (GPS 기록은 있는데 아직 결과가 없는 학생, 정렬)
    final todo = <String>{
      // 학생마다
      for (final r in list)
        // GPS 기록이 있고 결과가 없으면
        if (daily.containsKey(r.studentId) && !cache.containsKey(r.studentId))
          // 학번
          r.studentId,
    }.toList()..sort();

    // 한 번에 보낼 학생 수
    const batchSize = 60; // 학생 한 명당 숫자 23개라 60명도 한 번에 보낼 수 있음
    // 묶음마다
    for (var i = 0; i < todo.length; i += batchSize) {
      // 이번 묶음 학번들
      final batch = todo.sublist(
        // 시작
        i,
        // 끝 (목록 끝을 넘지 않게)
        i + batchSize > todo.length ? todo.length : i + batchSize,
      );
      // 진행 알림
      onProgress?.call('AI 체류 분석 중 (${batch.length}명)');
      // AI에게 분석 요청
      final result = await _requestAnalysis([
        // 학생마다 요약
        for (final id in batch) _summaryFor(id, daily[id]!),
      ]);
      // 결과에서 빠진 학생
      final missing = batch.where((id) => !result.containsKey(id)).toList();
      // 빠진 학생이 있으면
      if (missing.isNotEmpty) {
        // 빠진 학생만 한 번 더 요청
        result.addAll(
          // 다시 요청
          await _requestAnalysis([
            // 빠진 학생 요약
            for (final id in missing) _summaryFor(id, daily[id]!),
          ]),
        );
      }
      // 그래도 빠진 학생
      final stillMissing = batch.where((id) => !result.containsKey(id));
      // 있으면
      if (stillMissing.isNotEmpty) {
        // 실패 예외 (앱이 대신 계산하지 않음)
        throw Exception('체류 분석에 실패했어요 (${stillMissing.length}명).');
      }
      // 이번 묶음 새 결과
      final fresh = {
        // 학번마다
        for (final id in batch)
          // 결과가 있으면 넣는다
          if (result[id] != null) id: result[id]!,
      };
      // 저장 시도
      try {
        // Firestore에 저장
        await _saveResults(fresh);
        // 실패하면
      } catch (e) {
        // 안내 예외
        throw _storeError(e);
      }
      // 메모리 결과에도 더한다
      cache.addAll(fresh);
    }

    // 같은 순서로 결과를 붙인 목록
    return [
      // 학생마다
      for (final r in list)
        // 결과가 있으면 붙인다
        if (cache[r.studentId] != null)
          _withAnalysis(r, cache[r.studentId]!)
        // GPS 기록이 없으면 'GPS 데이터 없음'
        else if (!daily.containsKey(r.studentId))
          r.withStay(level: Roommate.noGpsStay)
        // 그 밖은 그대로
        else
          r,
    ];
  }

  // AI에게 체류 분석을 요청한다 (학번 → 결과)
  static Future<Map<String, StayAnalysis>> _requestAnalysis(
    // 학생별 요약들
    List<Map<String, dynamic>> summaries,
  ) {
    // AI 프롬프트 (안쪽에는 주석을 달지 않는다)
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

    // 허용하는 체류 수준 값
    const levels = {'거의 없음', '중간', '많음'};
    // AI 요청
    return GeminiClient.generateJson(
      // 프롬프트
      prompt,
      // 응답 해석
      (json) {
        // 학번 → 결과
        final out = <String, StayAnalysis>{};
        // 응답 항목마다
        for (final item in json as List) {
          // 학번
          final id = item['id']?.toString();
          // 비율
          final ratio = item['stay_ratio'];
          // 수준
          final level = item['stay_level']?.toString();
          // 값이 이상하면 건너뛴다
          if (id == null || ratio is! num || !levels.contains(level)) continue;
          // 결과 저장
          out[id] = StayAnalysis(
            // 0~100으로 자른 비율
            ratio: ratio.toDouble().clamp(0, 100).toDouble(),
            // 수준
            level: level!,
            // 설명
            summary: item['summary']?.toString() ?? '',
          );
        }
        // 결과
        return out;
      },
      // 최대 120초
      timeout: const Duration(seconds: 120),
      // 최대 3개 모델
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
  // CSV 내용
  var csv = args['csv'] as String;
  // 엑셀로 저장한 CSV 맨 앞의 BOM 제거
  if (csv.isNotEmpty && csv.codeUnitAt(0) == 0xFEFF) csv = csv.substring(1);
  // 학기 일수
  final days = args['days'] as int;
  // 시작일 'YYYY-MM-DD' → [년, 월, 일]
  final p = (args['start'] as String).split('-').map(int.parse).toList();
  // 시각은 모두 한국 시간이므로, 기기 시간대와 상관없게 UTC로 놓고 계산한다
  final start = DateTime.utc(p[0], p[1], p[2]);
  // 학기 끝 (초)
  final endSec = days * 86400;

  // 줄 단위로 나눈다
  final lines = const LineSplitter().convert(csv);
  // 비었으면 빈 결과
  if (lines.isEmpty) return {};
  // 첫 줄(열 이름들)
  final header = lines.first.split(',').map((h) => h.trim()).toList();
  // 열 이름으로 위치를 찾는다 (없으면 오류)
  int col(String name) {
    // 위치
    final i = header.indexOf(name);
    // 없으면 형식 오류
    if (i < 0) throw FormatException('GPS 데이터에 $name 열이 없어요');
    // 위치
    return i;
  }

  // 시각 열
  final cTime = col('timestamp');
  // 학번 열
  final cId = col('student_id');
  // 구역 열
  final cZone = col('zone_name');
  // 진입/이탈 열
  final cType = col('event_type');
  // 기숙사 여부 열 (없으면 -1)
  final cInDorm = header.indexOf('is_in_dorm');

  // 학번 → 날짜별 체류 시간
  final hours = <String, List<double>>{};
  // 학번 → 지금 기숙사 안인지
  final inside = <String, bool>{};
  // 학번 → 기숙사에 들어온 시각(초)
  final since = <String, int>{};
  // 학번 → 마지막 기록 시각(초)
  final lastEvent = <String, int>{};

  // fromSec~toSec 동안 기숙사에 있었던 시간을 날짜별로(08~24시 부분만) 더한다
  void addStay(String id, int fromSec, int toSec) {
    // 그 학생의 날짜별 배열 (없으면 0으로 만든다)
    final arr = hours.putIfAbsent(id, () => List<double>.filled(days, 0));
    // 시작 (학기 전이면 0)
    var cur = fromSec < 0 ? 0 : fromSec;
    // 끝 (학기 끝을 넘지 않게)
    final end = toSec > endSec ? endSec : toSec;
    // 하루씩 나눠서
    while (cur < end) {
      // 몇째 날인지
      final day = cur ~/ 86400;
      // 그날 0시 (초)
      final dayStart = day * 86400;
      // 그날 08시
      final windowStart = dayStart + DormStayService.windowStartMin * 60;
      // 그날 24시
      final windowEnd = dayStart + DormStayService.windowEndMin * 60;
      // 겹치는 구간 시작
      final lo = cur > windowStart ? cur : windowStart;
      // 겹치는 구간 끝
      final hi = end < windowEnd ? end : windowEnd;
      // 겹치면 시간 단위로 더한다
      if (hi > lo) arr[day] += (hi - lo) / 3600;
      // 다음 날 0시로
      cur = dayStart + 86400;
    }
  }

  // 데이터 줄마다 (첫 줄은 열 이름이라 건너뜀)
  for (var i = 1; i < lines.length; i++) {
    // 쉼표로 나눈 칸들
    final c = lines[i].split(',');
    // 칸이 모자라면 건너뛴다
    if (c.length <= cType || c.length <= cId) continue;
    // 학번
    final id = c[cId].trim();
    // "2026-03-02 08:49:00" → UTC로 읽기
    final when = DateTime.tryParse(
      // 'T'와 'Z'를 붙여 ISO 형식으로
      '${c[cTime].trim().replaceFirst(' ', 'T')}Z',
    );
    // 학번이나 시각이 없으면 건너뛴다
    if (id.isEmpty || when == null) continue;
    // 학기 시작부터 지난 초
    final t = when.difference(start).inSeconds;
    // 기숙사 행인지 (is_in_dorm 열이 있으면 그것, 없으면 구역 이름)
    final isDorm = cInDorm >= 0 && cInDorm < c.length
        ? c[cInDorm].trim() == '1'
        : c[cZone].trim().startsWith('기숙사');
    // 진입 기록인지
    final isEnter = c[cType].trim().toUpperCase() == 'ENTER';
    // 학생 배열 준비
    hours.putIfAbsent(id, () => List<double>.filled(days, 0));

    // 학기 첫 기록 전에는 기숙사에 있었다고 본다 (첫 기록이 기숙사 EXIT인 경우)
    final wasInside = inside[id] ?? (isDorm && !isEnter);
    // 첫 기록인데 기숙사 안이었으면 학기 시작부터 있던 것으로
    if (inside[id] == null && wasInside) since[id] = 0;

    // 기숙사 진입
    if (isDorm && isEnter) {
      // 밖에 있었으면 들어온 시각 기록
      if (!wasInside) since[id] = t;
      // 이제 안
      inside[id] = true;
      // 기숙사 이탈
    } else if (isDorm && !isEnter) {
      // 안에 있었으면 들어온 시각부터, 아니면(ENTER 누락) 직전 기록부터
      final from = wasInside ? since[id]! : (lastEvent[id] ?? t);
      // 그동안 체류 시간 더하기
      addStay(id, from, t);
      // 이제 밖
      inside[id] = false;
      // 기숙사 안인데 다른 구역 진입 (EXIT 누락)
    } else if (isEnter && wasInside) {
      // 지금 시각에 나간 것으로 본다
      addStay(id, since[id]!, t); // 기숙사 EXIT가 빠진 경우
      // 이제 밖
      inside[id] = false;
      // 그 밖의 기록 (다른 구역 이탈 등)
    } else {
      // 상태 유지
      inside[id] = wasInside;
    }
    // 마지막 기록 시각
    lastEvent[id] = t;
  }
  // 학기 끝까지 기숙사 안이던 학생은
  inside.forEach((id, isIn) {
    // 학기 끝까지 체류로 더한다
    if (isIn) addStay(id, since[id]!, endSec);
  });
  // 결과
  return hours;
}
