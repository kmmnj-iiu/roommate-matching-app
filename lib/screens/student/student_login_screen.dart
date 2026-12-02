import 'package:flutter/material.dart';

import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학번 + 비밀번호로 로그인하거나 처음 가입하는 화면
class StudentLoginScreen extends StatefulWidget {
  /// 로그인(또는 가입)에 성공하면 호출된다
  final VoidCallback onSignedIn;

  const StudentLoginScreen({super.key, required this.onSignedIn});

  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

class _StudentLoginScreenState extends State<StudentLoginScreen> {
  final _studentId = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();

  bool _isSignUp = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _studentId.dispose();
    _password.dispose();
    _passwordConfirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _studentId.text.trim();
    final pw = _password.text;

    final idError = UserStorageService.validateStudentId(id);
    if (idError != null) {
      setState(() => _error = idError);
      return;
    }
    if (pw.length < 6) {
      setState(() => _error = '비밀번호는 6자 이상으로 입력해 주세요.');
      return;
    }
    if (_isSignUp && pw != _passwordConfirm.text) {
      setState(() => _error = '비밀번호 확인이 일치하지 않습니다.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_isSignUp) {
        await UserStorageService.signUp(id, pw);
      } else {
        await UserStorageService.signIn(id, pw);
      }
      if (!mounted) return;
      widget.onSignedIn();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = UserStorageService.authErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isSignUp ? '학번으로 가입하기' : '학번으로 로그인',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isSignUp ? '처음 오셨군요!\n학번으로 계정을 만들어 주세요' : '학번과 비밀번호로\n로그인해 주세요',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '룸메이트 신청과 쪽지는 학번으로 구분됩니다. 학번은 가입 후 바꿀 수 없어요.',
                style: TextStyle(fontSize: 13.5, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warning,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              WhitePanel(
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '학번',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _studentId,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(hintText: '예: 2022136001'),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '비밀번호',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _password,
                        obscureText: true,
                        autofillHints: [
                          _isSignUp ? AutofillHints.newPassword : AutofillHints.password,
                        ],
                        textInputAction:
                            _isSignUp ? TextInputAction.next : TextInputAction.done,
                        onSubmitted: _isSignUp ? null : (_) => _submit(),
                        decoration: const InputDecoration(hintText: '6자 이상'),
                      ),
                      if (_isSignUp) ...[
                        const SizedBox(height: 18),
                        const Text(
                          '비밀번호 확인',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _passwordConfirm,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy ? '확인 중...' : (_isSignUp ? '가입하고 시작하기' : '로그인'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _isSignUp = !_isSignUp;
                          _error = null;
                        }),
                child: Text(
                  _isSignUp ? '이미 계정이 있어요 · 로그인' : '처음이에요 · 학번으로 가입하기',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
