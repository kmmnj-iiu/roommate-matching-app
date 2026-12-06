import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:http/io_client.dart';

import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/config.dart';

/// Gemini REST API 통신 (모델 찾기, 429·하루 한도·503 처리, JSON 응답 파싱).
/// 학생 추천, 선생님 일괄 매칭, GPS 체류 분석이 모두 [GeminiClient.generateJson]을 쓴다.
class GeminiClient {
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

  /// '생각 끄기'(thinkingBudget: 0)를 지원하지 않아 400을 돌려준 모델 (예: gemini-3.5-flash-lite).
  /// 이 모델에는 그 설정을 빼고 보낸다
  static final Set<String> _noThinkingConfig = {};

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
          if (!_noThinkingConfig.contains(model)) {
            genConfig['thinkingConfig'] = {'thinkingBudget': 0};
          }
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

            // 이 모델이 '생각 끄기' 설정을 받지 않으면 설정을 빼고 같은 모델로 한 번 더
            if (res.statusCode == 400 &&
                attempt == 0 &&
                genConfig.remove('thinkingConfig') != null) {
              _noThinkingConfig.add(model);
              continue;
            }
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
    final keyProblem =
        statusCode == 401 ||
        statusCode == 403 ||
        (statusCode == 400 &&
            detail.contains(RegExp('API.?key', caseSensitive: false)));
    if (keyProblem) {
      return 'AI 사용 설정(API 키)에 문제가 있어요. 관리자에게 문의해 주세요. (오류 $statusCode)';
    }
    if (statusCode == 400) {
      return 'AI가 요청을 처리하지 못했어요. 다시 시도해 보고, 계속되면 관리자에게 문의해 주세요. (오류 400)';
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
