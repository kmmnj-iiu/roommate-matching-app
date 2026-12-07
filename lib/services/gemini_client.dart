// TimeoutException을 쓰기 위해 가져온다
import 'dart:async';
// JSON 변환을 위해 가져온다
import 'dart:convert';
// HttpClient, 네트워크 오류 타입을 쓰기 위해 가져온다
import 'dart:io';

// debugPrint(로그)를 쓰기 위해 가져온다
import 'package:flutter/foundation.dart';
// http 패키지의 네트워크 오류 타입만 가져온다
import 'package:http/http.dart' show ClientException;
// 연결 시간 제한을 걸 수 있는 http 클라이언트를 가져온다
import 'package:http/io_client.dart';

// 화면에 보여도 되는 오류 표시를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// Gemini API 키(git에 올라가지 않는 파일)를 가져온다
import 'package:dorm_mate/config/api_key.dart';

/// Gemini REST API 통신 (모델 찾기, 429·하루 한도·503 처리, JSON 응답 파싱).
/// 학생 추천, 선생님 일괄 매칭, GPS 체류 분석이 모두 [GeminiClient.generateJson]을 쓴다.
class GeminiClient {
  // Gemini REST 기본 주소
  static const _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// API 키는 URL이 아니라 헤더로 보낸다.
  /// (URL에 넣으면 네트워크 오류 메시지에 주소와 함께 키가 그대로 찍혀 화면에 보일 수 있음)
  static Map<String, String> get _authHeaders => {
    // JSON으로 보낸다
    'Content-Type': 'application/json',
    // API 키 헤더
    'x-goog-api-key': apiKey,
  };

  /// 오류 내용에 혹시 키가 섞여 있으면 가린다 (로그·화면 표시용)
  static String _redact(Object text) =>
      // 키가 비어 있으면 그대로, 아니면 키를 ***로 바꾼다
      apiKey.isEmpty ? '$text' : '$text'.replaceAll(apiKey, '***');

  /// 사용하는 모델 (시도 순서). 무료 사용량이 있는 모델만 둔다
  /// (AI Studio 사용량 화면에 보이는 모델. 목록에 없는 모델은 무료 한도가 없어 429만 돌려준다)
  static const models = [
    // 1순위
    'gemini-3.8-flash',
    // 2순위
    'gemini-3.6-flash',
    // 3순위
    'gemini-3-flash-preview',
    // 4순위
    'gemini-3.5-flash-lite',
    // 5순위
    'gemini-3.1-flash-lite',
  ];

  /// 하루 사용량을 다 쓴 모델과 다시 쓸 수 있는 시각 (앱이 켜져 있는 동안 기억해서 다시 요청하지 않음)
  static final Map<String, DateTime> _exhaustedUntil = {};

  /// '생각 끄기'(thinkingBudget: 0)를 지원하지 않아 400을 돌려준 모델 (예: gemini-3.5-flash-lite).
  /// 이 모델에는 그 설정을 빼고 보낸다
  static final Set<String> _noThinkingConfig = {};

  /// 프롬프트를 Gemini에 보내 JSON 응답을 받고 [parse]로 변환한다.
  /// 사용 가능한 모델을 순서대로 시도하며, 응답 오류나 [parse] 실패 시 다음 모델로 넘어간다.
  /// 모든 모델이 실패하면 마지막 오류를 예외로 던진다. (학생 추천·선생님 일괄 매칭 공용)
  static Future<T> generateJson<T>(
    // 보낼 프롬프트
    String prompt,
    // 응답 JSON을 원하는 값으로 바꾸는 함수
    T Function(dynamic json) parse, {
    // 모델 하나의 응답 대기 시간 (기본 25초)
    Duration timeout = const Duration(seconds: 25),
    // 모델 수 상한
    int? maxModels, // 시도할 모델 수 상한 (null이면 전부)
    // 429(사용량 초과)일 때 Gemini가 알려준 대기 시간이 이보다 짧으면 기다렸다 같은 모델로 한 번 더 시도
    Duration maxRateLimitWait = const Duration(seconds: 30),
  }) async {
    // 기본 HTTP 클라이언트 (연결 10초 제한)
    final httpClient = HttpClient()
      // 연결 시간 제한
      ..connectionTimeout = const Duration(seconds: 10);
    // http 패키지용으로 감싼다
    final client = IOClient(httpClient);

    // 마지막 오류 설명
    String lastError = '';
    // 마지막 HTTP 상태 코드
    int? lastStatus;
    // 마지막 오류가 네트워크 오류였는지
    var lastWasNetwork = false;
    // 마지막 오류가 429였는지
    var lastWasRateLimit = false;
    // 하루 한도를 다 쓴 모델 수
    var dailyLimitedModels = 0;
    // 과부하(503) 모델 수
    var overloadedModels = 0;
    // 시도한 모델 수
    var triedModels = 0;

    // 끝나면 클라이언트를 꼭 닫는다
    try {
      // maxModels는 '실제로 응답을 받아 본 모델' 수만 센다.
      // 하루 한도를 다 쓴 모델(429)과 과부하 모델(503)은 세지 않고 다음 모델로 넘어간다.
      var realAttempts = 0;
      // 모델을 순서대로
      for (final model in models) {
        // 상한에 닿았으면 그만
        if (maxModels != null && realAttempts >= maxModels) break;
        // 이 모델을 다시 쓸 수 있는 시각
        final until = _exhaustedUntil[model];
        // 아직 그 시각 전이면
        if (until != null && DateTime.now().isBefore(until)) {
          // 시도한 것으로 세고
          triedModels++;
          // 하루 한도 모델로도 세고
          dailyLimitedModels++;
          // 건너뛴다
          continue; // 오늘 이미 한도를 다 쓴 모델은 요청하지 않음
        }
        // 시도 수 증가
        triedModels++;
        // 이번 모델을 실제 시도로 셀지 (503·하루 한도면 false로 바뀜)
        var countsAsAttempt = true;
        // 요청 주소
        final url = Uri.parse('$_baseUrl/models/$model:generateContent');

        // 생성 설정 (온도 0.2: 답이 들쭉날쭉하지 않게)
        final genConfig = <String, dynamic>{'temperature': 0.2};
        // Gemini 모델이면
        if (model.contains('gemini')) {
          // JSON으로만 답하게 한다
          genConfig['responseMimeType'] = 'application/json';
          // 생각 끄기를 지원하는 모델이면
          if (!_noThinkingConfig.contains(model)) {
            // 생각 단계를 끄고 빨리 답하게 한다
            genConfig['thinkingConfig'] = {'thinkingBudget': 0};
          }
        }

        // 같은 모델로 최대 2번 (재시도 1번)
        for (var attempt = 0; attempt < 2; attempt++) {
          // 요청
          try {
            // POST 요청을 보낸다
            final res = await client
                // 요청 내용
                .post(
                  // 주소
                  url,
                  // 키 헤더
                  headers: _authHeaders,
                  // 요청 본문
                  body: jsonEncode({
                    // 대화 내용
                    'contents': [
                      // 메시지 하나
                      {
                        // 조각들
                        'parts': [
                          // 프롬프트 글자
                          {'text': prompt},
                        ],
                      },
                    ],
                    // 생성 설정
                    'generationConfig': genConfig,
                  }),
                )
                // 응답 시간 제한
                .timeout(timeout);

            // 성공(200)이면
            if (res.statusCode == 200) {
              // 응답 JSON
              final data = jsonDecode(res.body);
              // 첫 답의 조각들
              final parts = data['candidates'][0]['content']['parts'] as List;
              // 글자가 있는 조각
              final textPart = parts.firstWhere((p) => p['text'] != null);
              // 답 글자 (앞뒤 공백 제거)
              String rawText = textPart['text'].toString().trim();

              // ```json ... ``` 으로 감싸져 있으면
              if (rawText.startsWith('```')) {
                // 감싼 표시를 지운다
                rawText = rawText
                    // 앞쪽 ``` 또는 ```json
                    .replaceAll(RegExp(r'^```(json)?\s*'), '')
                    // 뒤쪽 ```
                    .replaceAll(RegExp(r'\s*```$'), '');
              }

              // JSON으로 읽고 parse로 변환해서 돌려준다 (실패하면 catch로 → 다음 모델)
              return parse(jsonDecode(rawText));
            }

            // 실패 응답의 오류 정보
            final err = _ApiError.from(res.body);
            // 마지막 오류 설명 (키는 가린다)
            lastError = '[$model / ${res.statusCode}] ${_redact(err.message)}';
            // 상태 코드 기억
            lastStatus = res.statusCode;
            // 네트워크 오류는 아님
            lastWasNetwork = false;
            // 429인지 기억
            lastWasRateLimit = res.statusCode == 429;
            // 로그
            debugPrint('AI 호출 실패 $lastError');

            // 이 모델이 '생각 끄기' 설정을 받지 않으면 설정을 빼고 같은 모델로 한 번 더
            if (res.statusCode == 400 &&
                attempt == 0 &&
                genConfig.remove('thinkingConfig') != null) {
              // 이 모델은 다음부터 설정 없이
              _noThinkingConfig.add(model);
              // 같은 모델로 다시
              continue;
            }
            // 과부하(503)면
            if (res.statusCode == 503) {
              // 과부하 수 증가
              overloadedModels++;
              // 실제 시도로 세지 않는다
              countsAsAttempt = false;
              // 다음 모델로
              break; // 일시적 과부하 → 다음 모델로
            }
            // 사용량 초과(429)면
            if (res.statusCode == 429) {
              // 하루 한도라면
              if (err.isDailyLimit) {
                // 하루 한도 수 증가
                dailyLimitedModels++;
                // 실제 시도로 세지 않는다
                countsAsAttempt = false;
                // 다시 쓸 수 있는 시각을 기억 (모르면 12시간 뒤)
                _exhaustedUntil[model] = DateTime.now().add(
                  // 대기 시간
                  err.retryDelay ?? const Duration(hours: 12),
                );
                // 다음 모델로
                break; // 오늘 한도를 다 쓴 모델 → 기다려도 소용없으니 다음 모델로
              }
              // 분당 한도면 기다릴 시간 (모르면 15초)
              final wait = err.retryDelay ?? const Duration(seconds: 15);
              // 첫 시도이고 기다릴 만한 시간이면
              if (attempt == 0 && wait <= maxRateLimitWait) {
                // 로그
                debugPrint('AI 사용량 초과: ${wait.inSeconds}초 기다렸다 다시 시도');
                // 1초 더 기다린다
                await Future.delayed(wait + const Duration(seconds: 1));
                // 같은 모델로 다시
                continue; // 같은 모델로 한 번 더
              }
            }
            // 그 밖의 실패는 다음 모델로
            break; // 다음 모델로
            // 요청 자체가 실패했거나 parse가 실패하면
          } catch (e) {
            // 오류 설명 (키는 가린다)
            lastError = '[$model] ${_redact(e)}';
            // 상태 코드 없음
            lastStatus = null;
            // 네트워크 계열 오류인지
            lastWasNetwork =
                e is SocketException ||
                e is ClientException ||
                e is TimeoutException ||
                e is HandshakeException;
            // 429는 아님
            lastWasRateLimit = false;
            // 로그
            debugPrint('AI 호출 실패 $lastError');
            // 다음 모델로
            break; // 다음 모델로
          }
        }
        // 실제 시도였으면 수 증가
        if (countsAsAttempt) realAttempts++;
      }
    } finally {
      // 클라이언트 닫기
      client.close();
    }

    // 사용량 문제로 끝났으면
    if (lastWasRateLimit || dailyLimitedModels > 0) {
      // 사용량 예외
      throw AiRateLimitException(
        // 자세한 오류
        lastError,
        // 응답을 준 모델이 모두 하루 한도/과부하였다면 오늘은 더 쓸 수 없는 상태로 본다
        isDailyLimit:
            dailyLimitedModels > 0 &&
            dailyLimitedModels + overloadedModels == triedModels,
      );
    }
    // 그 밖의 실패
    throw AiRequestException(
      // 자세한 오류
      lastError,
      // 상태 코드
      statusCode: lastStatus,
      // 네트워크 오류인지
      isNetwork: lastWasNetwork,
    );
  }
}

/// AI 요청이 실패했을 때 던지는 예외. 화면에는 [toString]의 안내 문구만 보여준다.
/// (자세한 원인 [detail]은 디버그 로그용이며 API 키는 가려져 있다)
class AiRequestException implements UserFacingException {
  // 자세한 오류
  final String detail;
  // HTTP 상태 코드
  final int? statusCode;
  // 네트워크 오류인지
  final bool isNetwork;

  // 생성자
  AiRequestException(this.detail, {this.statusCode, this.isNetwork = false});

  // 화면에 보일 문구
  @override
  String toString() {
    // 네트워크 오류면
    if (isNetwork) {
      // 연결 안내
      return 'AI 서버에 연결하지 못했어요.';
    }
    // 요청·키 문제(400/401/403)면
    if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
      // 키 문제 안내
      return 'AI 키에 문제가 있어요. (오류 $statusCode)';
    }
    // 서버 오류(5xx)면
    if (statusCode != null && statusCode! >= 500) {
      // 서버 바쁨 안내
      return 'AI 서버가 바빠요. (오류 $statusCode)';
    }
    // 그 밖
    return 'AI 분석에 실패했어요.';
  }
}

/// Gemini가 429(사용량 초과)로 거절했을 때 던지는 예외
class AiRateLimitException implements UserFacingException {
  // 자세한 오류
  final String detail;

  /// 시도한 모든 모델이 하루 한도를 다 썼는지 (true면 기다려도 오늘은 안 됨)
  final bool isDailyLimit;

  // 생성자
  AiRateLimitException(this.detail, {required this.isDailyLimit});

  // 화면에 보일 문구
  @override
  String toString() =>
      // 하루 한도면 오늘은 끝, 아니면 1분 뒤 다시
      isDailyLimit ? '오늘 AI 사용량을 다 썼어요.' : 'AI 요청이 많아요. 1분 뒤 다시 시도해 주세요.';
}

/// Gemini 오류 응답에서 메시지, 재시도 대기 시간, 하루 한도 여부를 읽는다
class _ApiError {
  // 오류 메시지
  final String message;
  // 다시 시도까지 기다릴 시간
  final Duration? retryDelay;
  // 하루 한도 오류인지
  final bool isDailyLimit;

  // 생성자
  _ApiError(this.message, this.retryDelay, this.isDailyLimit);

  // 응답 본문을 읽어 만든다
  factory _ApiError.from(String body) {
    // 형식이 다르면 catch로
    try {
      // error 객체
      final error = jsonDecode(body)['error'] as Map<String, dynamic>;
      // 메시지 (없으면 본문 전체)
      final message = error['message']?.toString() ?? body;
      // 대기 시간 (아직 모름)
      Duration? delay;
      // 메시지에 하루 한도 표현이 있으면 하루 한도
      var daily = message.contains('PerDay') || message.contains('per day');
      // details 항목마다
      for (final d in (error['details'] as List?) ?? const []) {
        // 항목 종류
        final type = d['@type']?.toString() ?? '';
        // 재시도 정보면
        if (type.endsWith('RetryInfo')) {
          // '17.2s' → 17.2
          final secs = double.tryParse(
            // 's'를 지운 글자
            d['retryDelay']?.toString().replaceAll('s', '') ?? '',
          );
          // 읽었으면
          if (secs != null) {
            // 밀리초로 바꿔 저장
            delay = Duration(milliseconds: (secs * 1000).round());
          }
        }
        // 한도 위반 정보면
        if (type.endsWith('QuotaFailure')) {
          // 위반 항목마다
          for (final v in (d['violations'] as List?) ?? const []) {
            // 한도 이름에 PerDay가 있으면
            if (v['quotaId']?.toString().contains('PerDay') ?? false) {
              // 하루 한도
              daily = true;
            }
          }
        }
      }
      // details가 없으면 메시지의 "Please retry in 17.2s"에서 읽는다
      if (delay == null) {
        // "retry in 17.2s" 또는 "retry in 18h58m3.9s"
        final m = RegExp(r'retry in (?:(\d+)h)?(?:(\d+)m)?([\d.]+)s')
            // 메시지에서 찾기
            .firstMatch(message);
        // 찾았으면
        if (m != null) {
          // 시간
          final h = int.tryParse(m.group(1) ?? '') ?? 0;
          // 분
          final min = int.tryParse(m.group(2) ?? '') ?? 0;
          // 초
          final secs = double.tryParse(m.group(3)!) ?? 0;
          // 모두 더해 대기 시간으로
          delay = Duration(
            // 밀리초
            milliseconds: ((h * 3600 + min * 60 + secs) * 1000).round(),
          );
        }
      }
      // 결과
      return _ApiError(message, delay, daily);
      // 읽을 수 없으면
    } catch (_) {
      // 본문 그대로, 대기 시간 없음, 하루 한도 아님
      return _ApiError(body, null, false);
    }
  }
}
