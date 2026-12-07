// TimeoutException을 쓰기 위해 가져온다
import 'dart:async';
// SocketException, HandshakeException(네트워크 오류)을 쓰기 위해 가져온다
import 'dart:io';

// FirebaseAuthException(로그인 오류)을 쓰기 위해 가져온다
import 'package:firebase_auth/firebase_auth.dart';
// debugPrint(로그 출력)를 쓰기 위해 가져온다
import 'package:flutter/foundation.dart';
// http 패키지의 네트워크 오류 타입만 가져온다
import 'package:http/http.dart' show ClientException;

/// 화면에 그대로 보여줘도 되는 오류 (toString이 이미 한국어 안내 문구)
abstract interface class UserFacingException implements Exception {}

// 인터넷 연결 문제일 때 보여줄 공통 문구
const _networkMessage = '인터넷 연결을 확인해 주세요.';

/// 오류를 사용자에게 보여줄 한국어 문구로 바꾼다 (학생·선생님 화면 공용).
/// - 앱이 직접 만든 안내(Exception('...'), UserFacingException)는 그 문구를 그대로 쓴다.
/// - Firebase·네트워크 오류는 상황별 안내로 바꾼다.
/// - 그 밖의 예상하지 못한 오류는 원문 대신 일반 안내를 보여주고, 원문은 로그에만 남긴다.
String friendlyError(Object error) {
  // 이미 한국어 안내인 오류는 그대로 보여준다
  if (error is UserFacingException) return error.toString();

  // Firebase 로그인 관련 오류
  if (error is FirebaseAuthException) {
    // 오류 코드별로
    switch (error.code) {
      // 네트워크 실패
      case 'network-request-failed':
        // 인터넷 확인 안내
        return _networkMessage;
      // 요청이 너무 많음
      case 'too-many-requests':
        // 잠시 후 다시
        return '잠시 후 다시 시도해 주세요.';
      // 로그인 정보가 오래됨
      case 'user-token-expired':
      // 최근 로그인이 필요함
      case 'requires-recent-login':
      // 계정이 꺼짐
      case 'user-disabled':
        // 다시 로그인 안내
        return '다시 로그인해 주세요.';
    }
    // 그 밖의 코드는 로그에 남기고
    debugPrint('Auth 오류: ${error.code} ${error.message}');
    // 코드만 붙여서 보여준다
    return '로그인을 확인하지 못했어요. (${error.code})';
  }

  // Firestore 등 Firebase 오류
  if (error is FirebaseException) {
    // 오류 코드별로
    switch (error.code) {
      // 서버를 쓸 수 없음
      case 'unavailable':
      // 시간 초과
      case 'deadline-exceeded':
        // 연결 안내
        return '서버에 연결할 수 없어요.';
      // 보안 규칙에 막힘
      case 'permission-denied':
        // 권한 안내
        return '접근 권한이 없어요.';
      // 문서가 없음
      case 'not-found':
        // 못 찾음 안내
        return '정보를 찾지 못했어요.';
    }
    // 그 밖의 코드는 로그에 남기고
    debugPrint('Firebase 오류: ${error.code} ${error.message}');
    // 코드만 붙여서 보여준다
    return '처리하지 못했어요. (${error.code})';
  }

  // 시간 초과 오류
  if (error is TimeoutException) {
    // 다시 시도 안내
    return '응답이 늦어요. 다시 시도해 주세요.';
  }
  // 소켓·http·보안 연결 오류는 모두 네트워크 문제로 본다
  if (error is SocketException ||
      error is ClientException ||
      error is HandshakeException) {
    // 인터넷 확인 안내
    return _networkMessage;
  }

  // 서비스 코드가 직접 던진 Exception('한국어 안내')
  final text = error.toString();
  // 'Exception: ' 접두어를 떼고 안내 문구만 보여준다
  if (text.startsWith('Exception: ')) return text.substring(11);

  // 예상하지 못한 오류는 원문을 로그에만 남기고
  debugPrint('예상하지 못한 오류: $error');
  // 일반 안내를 보여준다
  return '오류가 났어요. 다시 시도해 주세요.';
}

/// 로그인 오류 문구 (학생 학번 로그인, 관리자 익명 로그인 공용).
/// 로그인에만 있는 경우를 먼저 보고, 나머지는 [friendlyError]에 맡긴다.
String loginErrorMessage(Object error, {bool anonymous = false}) {
  // 로그인 오류일 때만 따로 본다
  if (error is FirebaseAuthException) {
    // 오류 코드별로
    switch (error.code) {
      // 계정 없음
      case 'user-not-found':
      // 비밀번호 틀림
      case 'wrong-password':
      // 로그인 정보가 틀림 (새 버전 코드)
      case 'invalid-credential':
      // 로그인 정보가 틀림 (다른 이름)
      case 'invalid-login-credentials':
        // 학번·생년월일 확인 안내
        return '학번 또는 생년월일이 틀렸어요.';
      // 로그인 방식이 꺼져 있음
      case 'operation-not-allowed':
      // 관리자가 막아 둠
      case 'admin-restricted-operation':
        // 관리자 로그인이면 익명 로그인, 학생이면 로그인 기능이 꺼졌다고 안내
        return anonymous ? '익명 로그인이 꺼져 있어요.' : '로그인 기능이 꺼져 있어요.';
      // 네트워크 실패
      case 'network-request-failed':
      // 요청이 너무 많음
      case 'too-many-requests':
        // 이 둘은 아래 friendlyError로 넘긴다
        break;
      // 그 밖의 로그인 코드
      default:
        // 로그에 남기고
        debugPrint('로그인 오류: ${error.code} ${error.message}');
        // 코드와 함께 실패 안내
        return '로그인에 실패했어요. (${error.code})';
    }
  }
  // 나머지는 공통 오류 문구로
  return friendlyError(error);
}
