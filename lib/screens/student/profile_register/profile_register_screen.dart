// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 프로필 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 입력 중인 값(ProfileForm)을 가져온다
import 'package:dorm_mate/screens/student/profile_register/profile_form.dart';
// 단계별 입력 화면 4개를 가져온다
import 'package:dorm_mate/screens/student/profile_register/register_steps.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 2. 내 정보 전체 항목 등록(및 수정) 페이지
class ProfileRegisterScreen extends StatefulWidget {
  // 수정할 때의 기존 프로필 (처음 등록이면 null)
  final RegisteredUserProfile? initialProfile;

  /// 첫 등록처럼 EntryGate 안에 바로 놓일 때: 저장 후 화면을 닫지 않고 이 함수를 부른다
  final ValueChanged<RegisteredUserProfile>? onSaved;

  /// 있으면 오른쪽 위에 로그아웃 버튼을 둔다 (첫 등록 화면)
  final Future<void> Function()? onSignedOut;

  // 생성자
  const ProfileRegisterScreen({
    // 위젯 키
    super.key,
    // 기존 프로필
    this.initialProfile,
    // 저장 후 처리
    this.onSaved,
    // 로그아웃 처리
    this.onSignedOut,
  });

  // 상태 객체를 만든다
  @override
  State<ProfileRegisterScreen> createState() => _ProfileRegisterScreenState();
}

// 등록 화면의 상태
class _ProfileRegisterScreenState extends State<ProfileRegisterScreen> {
  // 단계를 바꿀 때 맨 위로 올리기 위한 스크롤 컨트롤러
  final _scroll = ScrollController();
  // 입력 중인 값 (기존 프로필이 있으면 그 값으로 채운다)
  late final ProfileForm _form = widget.initialProfile == null
      ? ProfileForm()
      : ProfileForm.from(widget.initialProfile!);

  // 지금 단계 (0~3)
  int _step = 0;
  // 저장 중인지
  bool _saving = false;
  // 오류 문구
  String? _error;

  // 위쪽 단계 표시 이름들
  static const _steps = ['1. 기본 조건', '2. 생활패턴', '3. 생활습관', '4. 중요도'];

  // 화면이 사라질 때
  @override
  void dispose() {
    // 스크롤 컨트롤러 정리
    _scroll.dispose();
    // 부모 정리
    super.dispose();
  }

  // 다른 단계로 이동
  void _goStep(int next) {
    // 오류를 지우고 단계를 바꾼다
    setState(() {
      // 오류 지우기
      _error = null;
      // 새 단계
      _step = next;
    });
    // 스크롤이 연결돼 있으면
    if (_scroll.hasClients) {
      // 맨 위로 부드럽게 올린다
      _scroll.animateTo(
        // 맨 위
        0,
        // 0.22초 동안
        duration: const Duration(milliseconds: 220),
        // 끝에서 느려지는 움직임
        curve: Curves.easeOut,
      );
    }
  }

  // 마지막 단계에서 저장
  Future<void> _saveAndFinish() async {
    // 저장 중 표시를 켜고 오류를 지운다
    setState(() {
      // 저장 중
      _saving = true;
      // 오류 지우기
      _error = null;
    });

    // 저장 시도
    try {
      // 학번은 로그인 계정에서 가져오며 화면에서 수정할 수 없다
      final profile = _form.toProfile(
        // 로그인한 학번
        studentId: UserStorageService.currentStudentId ?? '',
      );

      // Firestore에 저장하고 저장된 프로필을 받는다
      final saved = await UserStorageService.saveMyProfile(profile);

      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // EntryGate 안에 있으면
      if (widget.onSaved != null) {
        // 저장 결과를 알린다
        widget.onSaved!(saved);
        // 수정 화면으로 열렸으면
      } else {
        // 저장 결과를 들고 화면을 닫는다
        Navigator.of(context).pop(saved);
      }
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 저장 중을 끄고 오류를 보여준다
      setState(() {
        // 저장 끝
        _saving = false;
        // 오류 문구
        _error = '저장하지 못했어요. ${friendlyError(e)}';
      });
    }
  }

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 수정 모드인지
    final isEdit = widget.initialProfile != null;
    // 기본 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(
        // 제목 왼쪽 간격
        titleSpacing: 16,
        // 앱 로고 + 이름
        title: const AppBrandTitle(),
        // 오른쪽 버튼들
        actions: [
          // 로그아웃 처리가 있을 때만 (첫 등록)
          if (widget.onSignedOut != null)
            // 로그아웃 글자 버튼
            TextButton(
              // 저장 중이면 비활성
              onPressed: _saving ? null : widget.onSignedOut,
              // 글자
              child: const Text(
                // 글자
                '로그아웃',
                // 회색, 조금 굵게
                style: TextStyle(
                  // 회색
                  color: AppColors.muted,
                  // 조금 굵게
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          // 로그아웃 버튼 오른쪽 여백
          if (widget.onSignedOut != null) const SizedBox(width: 8),
        ],
      ),
      // 본문
      body: Column(
        // 내용
        children: [
          // 위쪽 단계 표시 막대
          _buildStepHeader(),
          // 남은 공간 전부
          Expanded(
            // 스크롤 영역
            child: SingleChildScrollView(
              // 스크롤 컨트롤러
              controller: _scroll,
              // 여백
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              // 세로 배치
              child: Column(
                // 가로 꽉
                crossAxisAlignment: CrossAxisAlignment.stretch,
                // 내용
                children: [
                  // 오류가 있을 때만
                  if (_error != null) ...[
                    // 노란 안내 상자
                    WarningBanner(_error!),
                    // 간격
                    const SizedBox(height: 14),
                  ],
                  // 지금 단계의 입력 화면
                  switch (_step) {
                    // 1단계: 동·흡연
                    0 => BasicStep(form: _form, update: setState),
                    // 2단계: 취침·기상·첫 수업
                    1 => PatternStep(form: _form, update: setState),
                    // 3단계: 생활습관
                    2 => HabitStep(form: _form, update: setState),
                    // 4단계: 중요도 순서
                    _ => PriorityStep(form: _form, update: setState),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
      // 아래쪽 이전/다음 버튼 바
      bottomNavigationBar: _buildBottomBar(isEdit),
    );
  }

  // 위쪽 단계 표시 (막대 4개 + 이름)
  Widget _buildStepHeader() {
    // 여백
    return Padding(
      // 바깥 여백
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      // 가로 배치
      child: Row(
        // 단계 수만큼 칸을 만든다
        children: List.generate(_steps.length, (i) {
          // 지났거나 지금 단계인지 (막대를 파랗게)
          final done = i <= _step;
          // 지금 단계인지 (글자를 파랗게)
          final current = i == _step;
          // 칸 하나 (같은 너비)
          return Expanded(
            // 칸 사이 간격 (마지막 칸 제외)
            child: Padding(
              // 오른쪽 8
              padding: EdgeInsets.only(right: i < _steps.length - 1 ? 8 : 0),
              // 누르면 그 단계로 이동
              child: GestureDetector(
                // 누름 처리
                onTap: () => _goStep(i),
                // 막대 + 이름 세로 배치
                child: Column(
                  // 왼쪽 정렬
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 내용
                  children: [
                    // 진행 막대
                    Container(
                      // 높이 4
                      height: 4,
                      // 꾸미기
                      decoration: BoxDecoration(
                        // 지났으면 파랑, 아니면 회색
                        color: done ? AppColors.blue : AppColors.border,
                        // 둥글게
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    // 간격
                    const SizedBox(height: 8),
                    // 단계 이름
                    Text(
                      // 이름
                      _steps[i],
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 글자 모양
                      style: TextStyle(
                        // 크기 13
                        fontSize: 13,
                        // 지금 단계는 굵게
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                        // 지금 단계는 파랑, 아니면 회색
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

  // 아래쪽 이전/다음(완료) 버튼 바
  Widget _buildBottomBar(bool isEdit) {
    // 바 상자
    return Container(
      // 안쪽 여백
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      // 꾸미기
      decoration: const BoxDecoration(
        // 흰 배경
        color: Colors.white,
        // 위쪽 연한 선
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      // 아래 홈 표시줄 피하기
      child: SafeArea(
        // 위쪽은 안 피함
        top: false,
        // 가로 배치
        child: Row(
          // 버튼들
          children: [
            // 첫 단계가 아니면 이전 버튼
            if (_step > 0) ...[
              // 1칸 너비
              Expanded(
                // 이전 버튼 (테두리)
                child: OutlinedButton(
                  // 버튼 모양
                  style: OutlinedButton.styleFrom(
                    // 높이 52
                    minimumSize: const Size.fromHeight(52),
                    // 연한 테두리
                    side: const BorderSide(color: AppColors.border),
                    // 둥근 모서리
                    shape: RoundedRectangleBorder(
                      // 반지름 14
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  // 저장 중이면 비활성, 아니면 이전 단계
                  onPressed: _saving ? null : () => _goStep(_step - 1),
                  // 글자
                  child: const Text('이전'),
                ),
              ),
              // 간격
              const SizedBox(width: 10),
            ],
            // 2칸 너비
            Expanded(
              // 비율 2
              flex: 2,
              // 다음/완료 버튼
              child: FilledButton(
                // 버튼 모양
                style: FilledButton.styleFrom(
                  // 높이 52
                  minimumSize: const Size.fromHeight(52),
                  // 둥근 모서리
                  shape: RoundedRectangleBorder(
                    // 반지름 14
                    borderRadius: BorderRadius.circular(14),
                  ),
                  // 글자 모양
                  textStyle: const TextStyle(
                    // 크기 16
                    fontSize: 16,
                    // 굵게
                    fontWeight: FontWeight.w700,
                  ),
                ),
                // 저장 중이면 비활성
                onPressed: _saving
                    ? null
                    : () {
                        // 마지막 단계가 아니면
                        if (_step < _steps.length - 1) {
                          // 다음 단계로
                          _goStep(_step + 1);
                          // 마지막 단계면
                        } else {
                          // 저장
                          _saveAndFinish();
                        }
                      },
                // 버튼 글자
                child: Text(
                  // 마지막 단계 전이면 '다음'
                  _step < _steps.length - 1
                      ? '다음'
                      // 저장 중이면 '저장 중...', 아니면 수정/등록 완료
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
