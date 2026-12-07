// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 로그인·형식 검사 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 로그인 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학번 + 생년월일(YYMMDD)로 로그인하는 화면.
/// 계정은 학교 명단으로 미리 만들어 두므로 앱에는 가입 화면이 없다.
class StudentLoginScreen extends StatefulWidget {
  /// 로그인에 성공하면 호출된다
  final VoidCallback onSignedIn;

  // 생성자
  const StudentLoginScreen({super.key, required this.onSignedIn});

  // 상태 객체를 만든다
  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

// 로그인 화면의 상태
class _StudentLoginScreenState extends State<StudentLoginScreen> {
  // 학번 입력칸 컨트롤러
  final _studentId = TextEditingController();
  // 생년월일 입력칸 컨트롤러
  final _birth = TextEditingController();

  // 로그인 진행 중인지
  bool _busy = false;
  // 보여줄 오류 문구
  String? _error;

  // 화면이 사라질 때
  @override
  void dispose() {
    // 학번 컨트롤러 정리
    _studentId.dispose();
    // 생년월일 컨트롤러 정리
    _birth.dispose();
    // 부모 정리
    super.dispose();
  }

  // 로그인 버튼을 눌렀을 때
  Future<void> _submit() async {
    // 입력한 학번 (앞뒤 공백 제거)
    final id = _studentId.text.trim();
    // 입력한 생년월일 (앞뒤 공백 제거)
    final birth = _birth.text.trim();

    // 학번 형식 오류가 있으면 그것, 없으면 생년월일 형식 오류
    final error =
        UserStorageService.validateStudentId(id) ??
        UserStorageService.validateBirthDate(birth);
    // 형식 오류가 있으면
    if (error != null) {
      // 오류를 보여주고
      setState(() => _error = error);
      // 서버에 보내지 않는다
      return;
    }

    // 진행 중 표시를 켜고 오류를 지운다
    setState(() {
      // 진행 중
      _busy = true;
      // 오류 지우기
      _error = null;
    });

    // 로그인 시도
    try {
      // Firebase 로그인
      await UserStorageService.signIn(id, birth);
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 성공을 알린다 (EntryGate가 다음 화면을 고른다)
      widget.onSignedIn();
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 진행 중을 끄고 오류 문구를 보여준다
      setState(() {
        // 진행 끝
        _busy = false;
        // 로그인 오류 문구
        _error = loginErrorMessage(e);
      });
    }
  }

  // 입력칸 위 제목 한 줄
  Widget _label(String text) => Padding(
    // 아래 간격 10
    padding: const EdgeInsets.only(bottom: 10),
    // 제목 글자
    child: Text(
      // 글자
      text,
      // 크기 15, 굵게
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 기본 화면 틀
    return Scaffold(
      // 위쪽 바 (앱 로고 + 이름)
      appBar: AppBar(title: const AppBrandTitle()),
      // 본문 (안전 영역)
      body: SafeArea(
        // 키보드가 올라와도 스크롤되도록
        child: SingleChildScrollView(
          // 바깥 여백
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          // 세로 배치
          child: Column(
            // 가로로 꽉 채우기
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // 내용
            children: [
              // 화면 제목
              const Text(
                // 글자
                '학번으로 로그인해 주세요',
                // 화면 제목 글자 모양
                style: TextStyle(
                  // 크기 22
                  fontSize: 22,
                  // 아주 굵게
                  fontWeight: FontWeight.w800,
                  // 기본 글자색
                  color: AppColors.text,
                  // 줄 간격
                  height: 1.35,
                ),
              ),
              // 간격
              const SizedBox(height: 8),
              // 부제목
              const Text(
                // 글자
                '비밀번호는 생년월일 6자리예요.',
                // 크기 14, 회색
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
              // 간격
              const SizedBox(height: 20),
              // 오류가 있을 때만
              if (_error != null) ...[
                // 노란 안내 상자
                WarningBanner(_error!),
                // 간격
                const SizedBox(height: 14),
              ],
              // 흰 카드
              WhitePanel(
                // 기기의 비밀번호 자동 채우기를 묶는다
                child: AutofillGroup(
                  // 세로 배치
                  child: Column(
                    // 왼쪽 정렬
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // 내용
                    children: [
                      // 학번 제목
                      _label('학번'),
                      // 학번 입력칸
                      TextField(
                        // 입력값 컨트롤러
                        controller: _studentId,
                        // 숫자 키보드
                        keyboardType: TextInputType.number,
                        // 자동 채우기: 아이디
                        autofillHints: const [AutofillHints.username],
                        // 키보드 '다음' 버튼
                        textInputAction: TextInputAction.next,
                        // 안내 글자
                        decoration: const InputDecoration(
                          // 예시
                          hintText: '예: 2026100001',
                        ),
                      ),
                      // 간격
                      const SizedBox(height: 18),
                      // 생년월일 제목
                      _label('생년월일 6자리'),
                      // 생년월일 입력칸
                      TextField(
                        // 입력값 컨트롤러
                        controller: _birth,
                        // 입력한 글자를 가린다
                        obscureText: true,
                        // 숫자 키보드
                        keyboardType: TextInputType.number,
                        // 최대 6글자
                        maxLength: 6,
                        // 자동 채우기: 비밀번호
                        autofillHints: const [AutofillHints.password],
                        // 키보드 '완료' 버튼
                        textInputAction: TextInputAction.done,
                        // 완료를 누르면 로그인
                        onSubmitted: (_) => _submit(),
                        // 안내 글자
                        decoration: const InputDecoration(
                          // 예시
                          hintText: '예: 070315',
                          // 글자 수 표시(0/6) 숨기기
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 간격
              const SizedBox(height: 20),
              // 로그인 버튼
              FilledButton(
                // 버튼 모양
                style: FilledButton.styleFrom(
                  // 높이 54, 가로 꽉
                  minimumSize: const Size.fromHeight(54),
                  // 둥근 모서리
                  shape: RoundedRectangleBorder(
                    // 반지름 16
                    borderRadius: BorderRadius.circular(16),
                  ),
                  // 버튼 글자 모양
                  textStyle: const TextStyle(
                    // 크기 16
                    fontSize: 16,
                    // 굵게
                    fontWeight: FontWeight.w700,
                  ),
                ),
                // 진행 중이면 비활성, 아니면 로그인
                onPressed: _busy ? null : _submit,
                // 진행 중이면 '확인 중...', 아니면 '로그인'
                child: Text(_busy ? '확인 중...' : '로그인'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
