// 이 파일은 user_storage_service.dart의 일부(part)다 (같은 private 이름을 같이 쓴다)
part of '../user_storage_service.dart';

/// 로그인 (학번 + 생년월일 6자리). 계정은 학교 명단으로 미리 만들어 두며 앱에서는 가입하지 않는다
abstract final class _Auth {
  // 학번을 Firebase 로그인용 내부 이메일(학번@student.roomfit.app)로 바꾼다
  static String _emailFor(String studentId) => '$studentId@$_emailDomain';

  /// 학번 형식 검사 (숫자 6~12자리). 문제가 없으면 null, 있으면 안내 문구.
  static String? validateStudentId(String studentId) {
    // 숫자 6~12자리가 아니면
    if (!RegExp(r'^\d{6,12}$').hasMatch(studentId)) {
      // 안내 문구를 돌려준다
      return '학번은 숫자 6~12자리로 입력해 주세요.';
    }
    // 문제없음
    return null;
  }

  /// 학번으로 로그인한 상태인지 (예전 익명 로그인 세션은 로그인으로 보지 않음)
  static bool get isSignedIn {
    // 지금 로그인한 Firebase 사용자
    final user = _auth.currentUser;
    // 사용자가 있고, 익명이 아니고, 이메일에서 학번을 읽을 수 있어야 로그인 상태
    return user != null && !user.isAnonymous && currentStudentId != null;
  }

  /// 로그인한 학생의 학번 (로그인 전이면 null)
  static String? get currentStudentId {
    // 로그인한 사용자의 이메일
    final email = _auth.currentUser?.email;
    // 이메일이 없거나 학생용 도메인이 아니면 학번이 없다
    if (email == null || !email.endsWith('@$_emailDomain')) return null;
    // '@' 앞부분이 학번이다
    return email.substring(0, email.indexOf('@'));
  }

  /// 생년월일 형식 검사 (YYMMDD 6자리). 문제가 없으면 null, 있으면 안내 문구.
  static String? validateBirthDate(String birth) {
    // 숫자 6자리에서 월(MM)과 일(DD)을 뽑아낸다
    final m = RegExp(r'^\d{2}(\d{2})(\d{2})$').firstMatch(birth);
    // 월 숫자 (못 읽으면 0)
    final month = int.tryParse(m?.group(1) ?? '') ?? 0;
    // 일 숫자 (못 읽으면 0)
    final day = int.tryParse(m?.group(2) ?? '') ?? 0;
    // 형식이 틀렸거나 월·일 범위를 벗어나면
    if (m == null || month < 1 || month > 12 || day < 1 || day > 31) {
      // 안내 문구를 돌려준다
      return '생년월일 6자리로 입력해 주세요.';
    }
    // 문제없음
    return null;
  }

  // 학번 + 생년월일(비밀번호)로 로그인한다
  static Future<void> signIn(String studentId, String birthDate) async {
    // 남아 있는 익명(선생님) 세션이 있으면 먼저 로그아웃
    await _signOutAnonymous();
    // Firebase 이메일/비밀번호 로그인
    await _auth.signInWithEmailAndPassword(
      // 학번으로 만든 내부 이메일
      email: _emailFor(studentId),
      // 생년월일 6자리가 비밀번호
      password: birthDate,
    );
  }

  // 로그아웃
  static Future<void> signOut() => _auth.signOut();

  // 익명 로그인 상태일 때만 로그아웃한다
  static Future<void> _signOutAnonymous() async {
    // 지금 사용자가 익명이면
    if (_auth.currentUser?.isAnonymous ?? false) {
      // 로그아웃
      await _auth.signOut();
    }
  }
}
