import 'package:flutter/material.dart';

import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 첫 로그인 때 닉네임을 정하는 화면. [current]를 주면 이미 정한 닉네임을 바꾸는 화면이 된다.
/// 학생끼리는 실명·학번 대신 닉네임으로만 서로를 본다 (확정된 뒤에만 실명 공개).
class NicknameScreen extends StatefulWidget {
  final VoidCallback onSaved;
  final Future<void> Function()? onSignedOut; // 첫 설정 때만 (바꾸기 모드에는 뒤로 가기가 있음)
  final String? current;

  const NicknameScreen({
    super.key,
    required this.onSaved,
    this.onSignedOut,
    this.current,
  });

  bool get isChange => current != null;

  @override
  State<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends State<NicknameScreen> {
  late final _nickname = TextEditingController(text: widget.current);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final nickname = _nickname.text.trim();
    if (nickname == widget.current) {
      widget.onSaved(); // 그대로면 저장할 것 없음
      return;
    }
    final error = UserStorageService.validateNickname(nickname);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await UserStorageService.setNickname(nickname);
      if (!mounted) return;
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (widget.onSignedOut != null)
            TextButton(
              onPressed: widget.onSignedOut,
              child: const Text(
                '로그아웃',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isChange
                    ? '새 닉네임을\n정해 주세요'
                    : 'Dorm Mate에서 쓸\n닉네임을 정해 주세요',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.isChange
                    ? '바꾸면 추천·신청·쪽지에 새 닉네임이 보여요. 이미 보낸 쪽지는 그대로예요.'
                    : '다른 학생에게는 이름·학번 대신 닉네임만 보여요.',
                style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                WarningBanner(_error!),
                const SizedBox(height: 14),
              ],
              WhitePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '닉네임',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nickname,
                      maxLength: 10,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      decoration: const InputDecoration(hintText: '예: 조용한고양이'),
                    ),
                    const Text(
                      '한글·영문·숫자 2~10자 · 실명은 쓸 수 없어요 · 확정되면 룸메이트에게만 실명이 공개돼요',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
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
                onPressed: _busy ? null : _save,
                child: Text(
                  _busy
                      ? '확인 중...'
                      : widget.isChange
                      ? '닉네임 바꾸기'
                      : '이 닉네임으로 시작하기',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
