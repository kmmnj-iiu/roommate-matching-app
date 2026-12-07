part of '../user_storage_service.dart';

/// 로그인 (학번 + 생년월일 6자리). 계정은 학교 명단으로 미리 만들어 두며 앱에서는 가입하지 않는다
abstract final class _Auth {
  static String _emailFor(String studentId) => '$studentId@$_emailDomain';

  /// 학번 형식 검사 (숫자 6~12자리). 문제가 없으면 null, 있으면 안내 문구.
  static String? validateStudentId(String studentId) {
    if (!RegExp(r'^\d{6,12}$').hasMatch(studentId)) {
      return '학번은 숫자 6~12자리로 입력해 주세요.';
    }
    return null;
  }

  /// 학번으로 로그인한 상태인지 (예전 익명 로그인 세션은 로그인으로 보지 않음)
  static bool get isSignedIn {
    final user = _auth.currentUser;
    return user != null && !user.isAnonymous && currentStudentId != null;
  }

  /// 로그인한 학생의 학번 (로그인 전이면 null)
  static String? get currentStudentId {
    final email = _auth.currentUser?.email;
    if (email == null || !email.endsWith('@$_emailDomain')) return null;
    return email.substring(0, email.indexOf('@'));
  }

  /// 생년월일 형식 검사 (YYMMDD 6자리). 문제가 없으면 null, 있으면 안내 문구.
  static String? validateBirthDate(String birth) {
    final m = RegExp(r'^\d{2}(\d{2})(\d{2})$').firstMatch(birth);
    final month = int.tryParse(m?.group(1) ?? '') ?? 0;
    final day = int.tryParse(m?.group(2) ?? '') ?? 0;
    if (m == null || month < 1 || month > 12 || day < 1 || day > 31) {
      return '생년월일 6자리로 입력해 주세요.';
    }
    return null;
  }

  static Future<void> signIn(String studentId, String birthDate) async {
    await _signOutAnonymous();
    await _auth.signInWithEmailAndPassword(
      email: _emailFor(studentId),
      password: birthDate,
    );
  }

  static Future<void> signOut() => _auth.signOut();

  static Future<void> _signOutAnonymous() async {
    if (_auth.currentUser?.isAnonymous ?? false) {
      await _auth.signOut();
    }
  }
}
