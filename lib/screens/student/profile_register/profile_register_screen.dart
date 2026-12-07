import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/profile_register/profile_form.dart';
import 'package:dorm_mate/screens/student/profile_register/register_steps.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 2. 내 정보 전체 항목 등록(및 수정) 페이지
class ProfileRegisterScreen extends StatefulWidget {
  final RegisteredUserProfile? initialProfile;

  /// 첫 등록처럼 EntryGate 안에 바로 놓일 때: 저장 후 화면을 닫지 않고 이 함수를 부른다
  final ValueChanged<RegisteredUserProfile>? onSaved;

  /// 있으면 오른쪽 위에 로그아웃 버튼을 둔다 (첫 등록 화면)
  final Future<void> Function()? onSignedOut;

  const ProfileRegisterScreen({
    super.key,
    this.initialProfile,
    this.onSaved,
    this.onSignedOut,
  });

  @override
  State<ProfileRegisterScreen> createState() => _ProfileRegisterScreenState();
}

class _ProfileRegisterScreenState extends State<ProfileRegisterScreen> {
  final _scroll = ScrollController();
  late final ProfileForm _form = widget.initialProfile == null
      ? ProfileForm()
      : ProfileForm.from(widget.initialProfile!);

  int _step = 0;
  bool _saving = false;
  String? _error;

  static const _steps = ['1. 기본 조건', '2. 생활패턴', '3. 생활습관', '4. 중요도'];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _goStep(int next) {
    setState(() {
      _error = null;
      _step = next;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _saveAndFinish() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // 학번은 로그인 계정에서 가져오며 화면에서 수정할 수 없다
      final profile = _form.toProfile(
        studentId: UserStorageService.currentStudentId ?? '',
      );

      final saved = await UserStorageService.saveMyProfile(profile);

      if (!mounted) return;
      if (widget.onSaved != null) {
        widget.onSaved!(saved);
      } else {
        Navigator.of(context).pop(saved);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '저장하지 못했어요. ${friendlyError(e)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialProfile != null;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const AppBrandTitle(),
        actions: [
          if (widget.onSignedOut != null)
            TextButton(
              onPressed: _saving ? null : widget.onSignedOut,
              child: const Text(
                '로그아웃',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (widget.onSignedOut != null) const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildStepHeader(),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    WarningBanner(_error!),
                    const SizedBox(height: 14),
                  ],
                  switch (_step) {
                    0 => BasicStep(form: _form, update: setState),
                    1 => PatternStep(form: _form, update: setState),
                    2 => HabitStep(form: _form, update: setState),
                    _ => PriorityStep(form: _form, update: setState),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(isEdit),
    );
  }

  Widget _buildStepHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Row(
        children: List.generate(_steps.length, (i) {
          final done = i <= _step;
          final current = i == _step;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < _steps.length - 1 ? 8 : 0),
              child: GestureDetector(
                onTap: () => _goStep(i),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: done ? AppColors.blue : AppColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _steps[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                        color: current ? AppColors.blue : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottomBar(bool isEdit) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : () => _goStep(_step - 1),
                  child: const Text('이전'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _saving
                    ? null
                    : () {
                        if (_step < _steps.length - 1) {
                          _goStep(_step + 1);
                        } else {
                          _saveAndFinish();
                        }
                      },
                child: Text(
                  _step < _steps.length - 1
                      ? '다음'
                      : (_saving
                            ? '저장 중...'
                            : (isEdit ? '수정 완료' : '내 정보 등록 완료')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
