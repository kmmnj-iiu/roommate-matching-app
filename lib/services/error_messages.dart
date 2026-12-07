import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;

/// 화면에 그대로 보여줘도 되는 오류 (toString이 이미 한국어 안내 문구)
abstract interface class UserFacingException implements Exception {}

const _networkMessage = '인터넷 연결을 확인해 주세요.';

/// 오류를 사용자에게 보여줄 한국어 문구로 바꾼다 (학생·선생님 화면 공용).
/// - 앱이 직접 만든 안내(Exception('...'), UserFacingException)는 그 문구를 그대로 쓴다.
/// - Firebase·네트워크 오류는 상황별 안내로 바꾼다.
/// - 그 밖의 예상하지 못한 오류는 원문 대신 일반 안내를 보여주고, 원문은 로그에만 남긴다.
String friendlyError(Object error) {
  if (error is UserFacingException) return error.toString();

  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return _networkMessage;
      case 'too-many-requests':
        return '잠시 후 다시 시도해 주세요.';
      case 'user-token-expired':
      case 'requires-recent-login':
      case 'user-disabled':
        return '다시 로그인해 주세요.';
    }
    debugPrint('Auth 오류: ${error.code} ${error.message}');
    return '로그인을 확인하지 못했어요. (${error.code})';
  }

  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return '서버에 연결할 수 없어요.';
      case 'permission-denied':
        return '접근 권한이 없어요.';
      case 'not-found':
        return '정보를 찾지 못했어요.';
    }
    debugPrint('Firebase 오류: ${error.code} ${error.message}');
    return '처리하지 못했어요. (${error.code})';
  }

  if (error is TimeoutException) {
    return '응답이 늦어요. 다시 시도해 주세요.';
  }
  if (error is SocketException ||
      error is ClientException ||
      error is HandshakeException) {
    return _networkMessage;
  }

  // 서비스 코드가 직접 던진 Exception('한국어 안내')
  final text = error.toString();
  if (text.startsWith('Exception: ')) return text.substring(11);

  debugPrint('예상하지 못한 오류: $error');
  return '오류가 났어요. 다시 시도해 주세요.';
}

/// 로그인 오류 문구 (학생 학번 로그인, 관리자 익명 로그인 공용).
/// 로그인에만 있는 경우를 먼저 보고, 나머지는 [friendlyError]에 맡긴다.
String loginErrorMessage(Object error, {bool anonymous = false}) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return '학번 또는 생년월일이 틀렸어요.';
      case 'operation-not-allowed':
      case 'admin-restricted-operation':
        return anonymous ? '익명 로그인이 꺼져 있어요.' : '로그인 기능이 꺼져 있어요.';
      case 'network-request-failed':
      case 'too-many-requests':
        break;
      default:
        debugPrint('로그인 오류: ${error.code} ${error.message}');
        return '로그인에 실패했어요. (${error.code})';
    }
  }
  return friendlyError(error);
}
