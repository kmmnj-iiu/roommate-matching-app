import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;

/// 화면에 그대로 보여줘도 되는 오류 (toString이 이미 한국어 안내 문구)
abstract interface class UserFacingException implements Exception {}

const _networkMessage = '인터넷에 연결되어 있지 않아요. Wi‑Fi나 모바일 데이터를 확인한 뒤 다시 시도해 주세요.';

/// 오류를 사용자에게 보여줄 한국어 문구로 바꾼다 (학생·선생님 화면 공용).
/// - 앱이 직접 만든 안내(Exception('...'), UserFacingException)는 그 문구를 그대로 쓴다.
/// - Firebase·네트워크 오류는 상황별 안내로 바꾼다.
/// - 그 밖의 예상하지 못한 오류는 원문 대신 일반 안내를 보여주고, 원문은 로그에만 남긴다.
String friendlyError(Object error) {
  if (error is UserFacingException) return error.toString();

  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return '학번 또는 생년월일이 올바르지 않아요.';
      case 'invalid-email':
        return '학번을 다시 확인해 주세요.';
      case 'network-request-failed':
        return _networkMessage;
      case 'too-many-requests':
        return '시도가 너무 많아요. 잠시 후 다시 시도해 주세요.';
      case 'user-token-expired':
      case 'requires-recent-login':
      case 'user-disabled':
        return '로그인이 만료됐어요. 로그아웃한 뒤 다시 로그인해 주세요.';
    }
    debugPrint('Auth 오류: ${error.code} ${error.message}');
    return '로그인 정보를 확인하지 못했어요. 다시 시도해 주세요. (${error.code})';
  }

  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return '서버에 연결할 수 없어요. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';
      case 'permission-denied':
        return '데이터에 접근할 권한이 없어요. 다시 로그인하거나 Firestore 보안 규칙을 확인해 주세요.';
      case 'not-found':
        return '찾는 정보가 없어요. 새로고침한 뒤 다시 시도해 주세요.';
    }
    debugPrint('Firebase 오류: ${error.code} ${error.message}');
    return '요청을 처리하지 못했어요. 잠시 후 다시 시도해 주세요. (${error.code})';
  }

  if (error is TimeoutException) {
    return '응답이 너무 오래 걸려요. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';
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
  return '알 수 없는 오류가 발생했어요. 잠시 후 다시 시도해 주세요.';
}
