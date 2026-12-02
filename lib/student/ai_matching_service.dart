import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:http/io_client.dart';

import 'roommate.dart';
import 'config.dart';
import 'dorm_stay_service.dart';
import 'error_messages.dart';
import 'user_storage_service.dart';

class AiRecommendation {
  final Roommate profile;
  final double totalScore;
  final double patternScore;
  final double habitScore;
  final String reason;
  final List<String> warnings;

  AiRecommendation({
    required this.profile,
    required this.totalScore,
    required this.patternScore,
    required this.habitScore,
    required this.reason,
    required this.warnings,
  });
}

class AiMatchResponse {
  final int eligibleCount;
  final List<AiRecommendation> recommendations;

  /// GPS 기록으로 AI가 분석한 내 기숙사 체류 (예: '중간 (42%)', 'GPS 데이터 없음')
  final String myStayLabel;

  AiMatchResponse({
    required this.eligibleCount,
    required this.recommendations,
    this.myStayLabel = Roommate.unanalyzedStay,
  });
}

class AiMatchingService {
  static const _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// API 키는 URL이 아니라 헤더로 보낸다.
  /// (URL에 넣으면 네트워크 오류 메시지에 주소와 함께 키가 그대로 찍혀 화면에 보일 수 있음)
  static Map<String, String> get _authHeaders => {
    'Content-Type': 'application/json',
    'x-goog-api-key': apiKey,
  };

  /// 오류 내용에 혹시 키가 섞여 있으면 가린다 (로그·화면 표시용)
  static String _redact(Object text) =>
      apiKey.isEmpty ? '$text' : '$text'.replaceAll(apiKey, '***');

  static List<String>? _availableModels;

  /// 하루 사용량을 다 쓴 모델과 다시 쓸 수 있는 시각 (앱이 켜져 있는 동안 기억해서 다시 요청하지 않음)
  static final Map<String, DateTime> _exhaustedUntil = {};

  /// 생활습관 6항목 (AI에게 가중치를 줄 때 이 순서로 보낸다)
  static const habitItems = [
    '잠귀 예민도',
    '코골이 여부',
    '청소 빈도',
    '방 안 식사',
    '방 안 통화',
    '음주 빈도',
  ];

  /// 중요도 순위별 가중치(%): 1순위 30, 2순위 25, 3순위 20, 4순위 12, 5순위 8, 6순위 5 (합 100)
  static const rankWeights = [30, 25, 20, 12, 8, 5];

  /// 한 학생의 중요도 순서 → 항목별 가중치(%). 순서에 없는 항목은 뒤 순위로 채운다
  static Map<String, double> priorityWeights(List<String> order) {
    final full = [
      for (final item in order)
        if (habitItems.contains(item)) item,
      for (final item in habitItems)
        if (!order.contains(item)) item,
    ];
    return {
      for (var i = 0; i < full.length; i++) full[i]: rankWeights[i].toDouble(),
    };
  }

  /// 두 학생의 가중치 평균 (habitItems 순서, 합 100)
  static List<double> pairWeights(List<String> a, List<String> b) {
    final wa = priorityWeights(a), wb = priorityWeights(b);
    return [for (final item in habitItems) (wa[item]! + wb[item]!) / 2];
  }

  /// 프롬프트용 문자열: "잠귀 예민도 30%, 코골이 여부 25%, ..."
  static String weightsText(Map<String, double> w) =>
      habitItems.map((i) => '$i ${_fmt(w[i]!)}%').join(', ');

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  static Future<List<String>> _fetchModels(IOClient client) async {
    if (_availableModels != null && _availableModels!.isNotEmpty) {
      return _availableModels!;
    }

    final res = await client
        .get(Uri.parse('$_baseUrl/models'), headers: _authHeaders)
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw AiRequestException(
        _ApiError.from(res.body).message,
        statusCode: res.statusCode,
      );
    }

    final models = (jsonDecode(res.body)['models'] as List);
    final valid = models
        .where((m) {
          final name = m['name'].toString().toLowerCase();
          final methods = (m['supportedGenerationMethods'] as List);
          return methods.contains('generateContent') &&
              (name.contains('gemini') || name.contains('gemma')) &&
              !name.contains('image') &&
              !name.contains('audio') &&
              !name.contains('tts') &&
              !name.contains('embedding') &&
              !name.contains('vision');
        })
        .map((m) => m['name'].toString().replaceFirst('models/', ''))
        .toList()
        .reversed
        .toList();

    valid.sort((a, b) {
      int rank(String s) {
        if (s.contains('flash')) return 0;
        if (s.contains('pro')) return 1;
        return 2;
      }

      return rank(a).compareTo(rank(b));
    });

    _availableModels = valid;
    return valid;
  }

  static Future<AiMatchResponse> findTop5Matches({
    required String myStudentId,
    required String myDorm,
    required String mySmoking,
    required String mySleep,
    required String myWake,
    required String myFirstClass,
    required int myDrinking,
    required int myCleaning,
    required String myEatInRoom,
    required String myCallInRoom,
    required String myLightSleeper,
    required String mySnoring,
    required List<String> rank3Priorities,
  }) async {
    // ★ 룸메이트가 이미 확정된 학생은 추천을 받을 수 없음
    await UserStorageService.ensureNotMatched();
    // ★ 신청 기간이 끝나면 추천도 받을 수 없음 (남은 학생은 기숙사에서 일괄 매칭)
    await UserStorageService.ensureApplicationOpen();

    // ★ 가입한 학생 (+ 테스트 모드에서는 샘플 60명) 통합 로드
    final allCandidates = await UserStorageService.loadAllCandidates();

    // ★ 1순위 조건 필터링 + 본인(학번) 제외
    final filtered = allCandidates
        .where(
          (r) =>
              r.dorm == myDorm &&
              r.smoking == mySmoking &&
              r.studentId != myStudentId,
        )
        .toList();

    if (filtered.isEmpty) {
      return AiMatchResponse(eligibleCount: 0, recommendations: []);
    }

    // ★ 기숙사 체류는 학생이 입력하지 않는다: 지난 학기 GPS 기록을 AI가 먼저 분석해서 채운다
    final me = Roommate(
      studentId: myStudentId,
      name: '',
      dorm: myDorm,
      smoking: mySmoking,
      sleep: mySleep,
      wake: myWake,
      firstClass: myFirstClass,
      drinkingPerWeek: myDrinking,
      cleaningPerWeek: myCleaning,
      eatInRoom: myEatInRoom,
      callInRoom: myCallInRoom,
      lightSleeper: myLightSleeper,
      snoring: mySnoring,
    );
    await DormStayService.analyzeAndApply([me, ...filtered]);
    final myStay = me.stayLabel;
    final myStayPattern = me.staySummary.isEmpty
        ? ''
        : ' / 패턴: ${me.staySummary}';

    final candidatesJson = filtered
        .map(
          (r) => {
            'id': r.studentId,
            'name': r.name,
            'sleep': r.sleep,
            'wake': r.wake,
            'first_class': r.firstClass,
            'stay': r.stayLabel,
            if (r.staySummary.isNotEmpty) 'stay_pattern': r.staySummary,
            'drink': r.drinkingPerWeek,
            'clean': r.cleaningPerWeek,
            'eat': r.eatInRoom,
            'call': r.callInRoom,
            'light_sleeper': r.lightSleeper,
            'snoring': r.snoring,
          },
        )
        .toList();

    final weightText = weightsText(priorityWeights(rank3Priorities));

    final prompt =
        '''
기숙사 룸메이트 매칭 평가관으로서 기준 사용자와 후보자들을 비교해 점수와 추천 사유를 산출하라.
- pattern_score(40~100): 취침($mySleep), 기상($myWake), 첫수업($myFirstClass), 기숙사 체류($myStay) 조화도. 체류는 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 08~24시 기숙사 체류 수준(비율)이며, 한쪽이라도 'GPS 데이터 없음'이면 체류는 비교하지 않는다
- habit_score(40~100): 음주($myDrinking회), 청소($myCleaning회), 식사($myEatInRoom), 통화($myCallInRoom), 잠귀예민($myLightSleeper), 코골이($mySnoring)을 항목마다 40~100점으로 매긴 뒤, 기준 사용자의 중요도 순위로 정한 가중치로 가중평균한다. 가중치: $weightText (합 100%). '상관없음'은 감점 없음
- total_score: pattern_score 70% + habit_score 30% (소수점 1자리)
- warnings: 잠귀예민 O인데 상대 코골이 O이거나 생활 차이가 큰 경우 주의사항 1줄(없으면 [])

기준 사용자: 취침 $mySleep, 기상 $myWake, 첫수업 $myFirstClass, 체류 $myStay$myStayPattern, 음주 $myDrinking, 청소 $myCleaning, 식사 $myEatInRoom, 통화 $myCallInRoom, 잠귀예민 $myLightSleeper, 코골이 $mySnoring
후보자: ${jsonEncode(candidatesJson)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"id":"후보자 id 그대로","total_score":91.5,"pattern_score":93.0,"habit_score":88.0,"reason":"핵심 평가 2문장","warnings":[]}]
''';

    return generateJson(prompt, (json) {
      final resultList = json as List<dynamic>;
      final resultMap = {
        for (var item in resultList) item['id'].toString(): item,
      };

      final List<AiRecommendation> recs = [];
      for (var r in filtered) {
        final info = resultMap[r.studentId];
        if (info != null) {
          final total = (info['total_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final pattern = (info['pattern_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final habit = (info['habit_score'] as num).toDouble().clamp(
            40.0,
            100.0,
          );
          final reason = info['reason']?.toString() ?? '';
          final warns =
              (info['warnings'] as List?)
                  ?.map((w) => w.toString())
                  .where((w) => w.isNotEmpty)
                  .toList() ??
              [];

          r.score = total.round();
          r.aiReason = reason;

          recs.add(
            AiRecommendation(
              profile: r,
              totalScore: total,
              patternScore: pattern,
              habitScore: habit,
              reason: reason,
              warnings: warns,
            ),
          );
        }
      }

      recs.sort((a, b) => b.totalScore.compareTo(a.totalScore));
      return AiMatchResponse(
        eligibleCount: filtered.length,
        recommendations: recs.take(5).toList(),
        myStayLabel: myStay,
      );
    });
  }

  /// 프롬프트를 Gemini에 보내 JSON 응답을 받고 [parse]로 변환한다.
  /// 사용 가능한 모델을 순서대로 시도하며, 응답 오류나 [parse] 실패 시 다음 모델로 넘어간다.
  /// 모든 모델이 실패하면 마지막 오류를 예외로 던진다. (학생 추천·선생님 일괄 매칭 공용)
  static Future<T> generateJson<T>(
    String prompt,
    T Function(dynamic json) parse, {
    Duration timeout = const Duration(seconds: 25),
    int? maxModels, // 시도할 모델 수 상한 (null이면 전부)
    // 429(사용량 초과)일 때 Gemini가 알려준 대기 시간이 이보다 짧으면 기다렸다 같은 모델로 한 번 더 시도
    Duration maxRateLimitWait = const Duration(seconds: 30),
  }) async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    final client = IOClient(httpClient);

    String lastError = '';
    int? lastStatus;
    var lastWasNetwork = false;
    var lastWasRateLimit = false;
    var dailyLimitedModels = 0;
    var overloadedModels = 0;
    var triedModels = 0;

    try {
      final List<String> models;
      try {
        models = await _fetchModels(client);
      } on AiRequestException {
        rethrow;
      } catch (e) {
        debugPrint('AI 모델 목록 조회 실패 ${_redact(e)}');
        throw AiRequestException(_redact(e), isNetwork: true);
      }

      // maxModels는 '실제로 응답을 받아 본 모델' 수만 센다.
      // 하루 한도를 다 쓴 모델(429)과 과부하 모델(503)은 세지 않고 다음 모델로 넘어간다.
      var realAttempts = 0;
      for (final model in models) {
        if (maxModels != null && realAttempts >= maxModels) break;
        final until = _exhaustedUntil[model];
        if (until != null && DateTime.now().isBefore(until)) {
          triedModels++;
          dailyLimitedModels++;
          continue; // 오늘 이미 한도를 다 쓴 모델은 요청하지 않음
        }
        triedModels++;
        var countsAsAttempt = true;
        final url = Uri.parse('$_baseUrl/models/$model:generateContent');

        final genConfig = <String, dynamic>{'temperature': 0.2};
        if (model.contains('gemini')) {
          genConfig['responseMimeType'] = 'application/json';
          genConfig['thinkingConfig'] = {'thinkingBudget': 0};
        }

        for (var attempt = 0; attempt < 2; attempt++) {
          try {
            final res = await client
                .post(
                  url,
                  headers: _authHeaders,
                  body: jsonEncode({
                    'contents': [
                      {
                        'parts': [
                          {'text': prompt},
                        ],
                      },
                    ],
                    'generationConfig': genConfig,
                  }),
                )
                .timeout(timeout);

            if (res.statusCode == 200) {
              final data = jsonDecode(res.body);
              final parts = data['candidates'][0]['content']['parts'] as List;
              final textPart = parts.firstWhere((p) => p['text'] != null);
              String rawText = textPart['text'].toString().trim();

              if (rawText.startsWith('```')) {
                rawText = rawText
                    .replaceAll(RegExp(r'^```(json)?\s*'), '')
                    .replaceAll(RegExp(r'\s*```$'), '');
              }

              return parse(jsonDecode(rawText));
            }

            final err = _ApiError.from(res.body);
            lastError = '[$model / ${res.statusCode}] ${_redact(err.message)}';
            lastStatus = res.statusCode;
            lastWasNetwork = false;
            lastWasRateLimit = res.statusCode == 429;
            debugPrint('AI 호출 실패 $lastError');

            if (res.statusCode == 503) {
              overloadedModels++;
              countsAsAttempt = false;
              break; // 일시적 과부하 → 다음 모델로
            }
            if (res.statusCode == 429) {
              if (err.isDailyLimit) {
                dailyLimitedModels++;
                countsAsAttempt = false;
                _exhaustedUntil[model] = DateTime.now().add(
                  err.retryDelay ?? const Duration(hours: 12),
                );
                break; // 오늘 한도를 다 쓴 모델 → 기다려도 소용없으니 다음 모델로
              }
              final wait = err.retryDelay ?? const Duration(seconds: 15);
              if (attempt == 0 && wait <= maxRateLimitWait) {
                debugPrint('AI 사용량 초과: ${wait.inSeconds}초 기다렸다 다시 시도');
                await Future.delayed(wait + const Duration(seconds: 1));
                continue; // 같은 모델로 한 번 더
              }
            }
            break; // 다음 모델로
          } catch (e) {
            lastError = '[$model] ${_redact(e)}';
            lastStatus = null;
            lastWasNetwork =
                e is SocketException ||
                e is ClientException ||
                e is TimeoutException ||
                e is HandshakeException;
            lastWasRateLimit = false;
            debugPrint('AI 호출 실패 $lastError');
            break; // 다음 모델로
          }
        }
        if (countsAsAttempt) realAttempts++;
      }
    } finally {
      client.close();
    }

    if (lastWasRateLimit || dailyLimitedModels > 0) {
      throw AiRateLimitException(
        lastError,
        // 응답을 준 모델이 모두 하루 한도/과부하였다면 오늘은 더 쓸 수 없는 상태로 본다
        isDailyLimit:
            dailyLimitedModels > 0 &&
            dailyLimitedModels + overloadedModels == triedModels,
      );
    }
    throw AiRequestException(
      lastError,
      statusCode: lastStatus,
      isNetwork: lastWasNetwork,
    );
  }
}

/// AI 요청이 실패했을 때 던지는 예외. 화면에는 [toString]의 안내 문구만 보여준다.
/// (자세한 원인 [detail]은 디버그 로그용이며 API 키는 가려져 있다)
class AiRequestException implements UserFacingException {
  final String detail;
  final int? statusCode;
  final bool isNetwork;

  AiRequestException(this.detail, {this.statusCode, this.isNetwork = false});

  @override
  String toString() {
    if (isNetwork) {
      return 'AI 서버에 연결하지 못했어요. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';
    }
    if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
      return 'AI 사용 설정(API 키)에 문제가 있어요. 관리자에게 문의해 주세요. (오류 $statusCode)';
    }
    if (statusCode != null && statusCode! >= 500) {
      return 'AI 서버가 잠시 응답하지 않아요. 잠시 후 다시 시도해 주세요. (오류 $statusCode)';
    }
    return 'AI 분석에 실패했어요. 잠시 후 다시 시도해 주세요.';
  }
}

/// Gemini가 429(사용량 초과)로 거절했을 때 던지는 예외
class AiRateLimitException implements UserFacingException {
  final String detail;

  /// 시도한 모든 모델이 하루 한도를 다 썼는지 (true면 기다려도 오늘은 안 됨)
  final bool isDailyLimit;

  AiRateLimitException(this.detail, {required this.isDailyLimit});

  @override
  String toString() => isDailyLimit
      ? '오늘 사용할 수 있는 무료 AI 사용량을 모두 썼어요. 내일 다시 시도하거나 다른 Gemini API 키를 사용해 주세요.'
      : '무료 AI 사용량 한도(분당 요청 수)를 넘었어요. 1분 정도 기다린 뒤 다시 시도해 주세요.';
}

/// Gemini 오류 응답에서 메시지, 재시도 대기 시간, 하루 한도 여부를 읽는다
class _ApiError {
  final String message;
  final Duration? retryDelay;
  final bool isDailyLimit;

  _ApiError(this.message, this.retryDelay, this.isDailyLimit);

  factory _ApiError.from(String body) {
    try {
      final error = jsonDecode(body)['error'] as Map<String, dynamic>;
      final message = error['message']?.toString() ?? body;
      Duration? delay;
      var daily = message.contains('PerDay') || message.contains('per day');
      for (final d in (error['details'] as List?) ?? const []) {
        final type = d['@type']?.toString() ?? '';
        if (type.endsWith('RetryInfo')) {
          final secs = double.tryParse(
            d['retryDelay']?.toString().replaceAll('s', '') ?? '',
          );
          if (secs != null) {
            delay = Duration(milliseconds: (secs * 1000).round());
          }
        }
        if (type.endsWith('QuotaFailure')) {
          for (final v in (d['violations'] as List?) ?? const []) {
            if (v['quotaId']?.toString().contains('PerDay') ?? false) {
              daily = true;
            }
          }
        }
      }
      // details가 없으면 메시지의 "Please retry in 17.2s"에서 읽는다
      if (delay == null) {
        // "retry in 17.2s" 또는 "retry in 18h58m3.9s"
        final m = RegExp(r'retry in (?:(\d+)h)?(?:(\d+)m)?([\d.]+)s')
            .firstMatch(message);
        if (m != null) {
          final h = int.tryParse(m.group(1) ?? '') ?? 0;
          final min = int.tryParse(m.group(2) ?? '') ?? 0;
          final secs = double.tryParse(m.group(3)!) ?? 0;
          delay = Duration(
            milliseconds: ((h * 3600 + min * 60 + secs) * 1000).round(),
          );
        }
      }
      return _ApiError(message, delay, daily);
    } catch (_) {
      return _ApiError(body, null, false);
    }
  }
}
