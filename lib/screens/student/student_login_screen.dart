import 'package:flutter/material.dart';

import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학번 + 생년월일(YYMMDD)로 로그인하는 화면.
/// 계정은 학교 명단으로 미리 만들어 두므로 앱에는 가입 화면이 없다.
class StudentLoginScreen extends StatefulWidget {
  /// 로그인에 성공하면 호출된다
  final VoidCallback onSignedIn;

  const StudentLoginScreen({super.key, required this.onSignedIn});

  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

class _StudentLoginScreenState extends State<StudentLoginScreen> {
  final _studentId = TextEditingController();
  final _birth = TextEditingController();

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _studentId.dispose();
    _birth.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _studentId.text.trim();
    final birth = _birth.text.trim();

    final error =
        UserStorageService.validateStudentId(id) ??
        UserStorageService.validateBirthDate(birth);
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await UserStorageService.signIn(id, birth);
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '학번으로 로그인',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '학번과 생년월일로\n로그인해 주세요',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '계정은 기숙사 신청 명단으로 미리 만들어져 있어요.',
                style: TextStyle(fontSize: 13.5, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                WarningBanner(_error!),
                const SizedBox(height: 14),
              ],
              WhitePanel(
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('학번'),
                      TextField(
                        controller: _studentId,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: '예: 2026100001',
                        ),
                      ),
                      const SizedBox(height: 18),
                      _label('생년월일 6자리'),
                      TextField(
                        controller: _birth,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(
                          hintText: 'YYMMDD  예: 070315',
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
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
                child: Text(_busy ? '확인 중...' : '로그인'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
