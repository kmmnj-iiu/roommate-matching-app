// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 로그인 후 갈 관리자 대시보드를 가져온다
import 'package:dorm_mate/screens/teacher/teacher_dashboard_page.dart';
// 관리자 로그인 기능(signInAsTeacher)을 가져온다
import 'package:dorm_mate/services/teacher_matching_service.dart';
// 로그인 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 생활관 관리자(선생님) 로그인 — 데모용 관리자 코드로 들어간다
class TeacherLoginPage extends StatefulWidget {
  // 생성자
  const TeacherLoginPage({super.key});

  // 상태 객체를 만든다
  @override
  State<TeacherLoginPage> createState() => _TeacherLoginPageState();
}

// 관리자 로그인 화면의 상태
class _TeacherLoginPageState extends State<TeacherLoginPage> {
  // 관리자 코드 입력칸 컨트롤러
  final _code = TextEditingController();
  // 로그인 진행 중인지 (버튼 막기용)
  bool _busy = false;
  // 화면에 보여줄 오류 문구 (없으면 null)
  String? _error;

  // 화면이 사라질 때
  @override
  void dispose() {
    // 입력칸 컨트롤러 정리
    _code.dispose();
    // 부모 정리
    super.dispose();
  }

  // 로그인 버튼(또는 키보드 완료)을 눌렀을 때
  Future<void> _login() async {
    // 진행 중 표시를 켜고 이전 오류를 지운다
    setState(() {
      // 진행 중
      _busy = true;
      // 오류 지우기
      _error = null;
    });
    // 로그인 시도
    try {
      // 관리자 코드를 확인하고 익명 로그인한다
      await TeacherMatchingService.signInAsTeacher(_code.text);
      // 기다리는 동안 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 로그인 화면을 대시보드로 바꾼다 (뒤로 가면 첫 화면)
      Navigator.of(context).pushReplacement(
        // 대시보드 화면
        MaterialPageRoute(builder: (_) => const TeacherDashboardPage()),
      );
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 진행 중을 끄고 오류 문구를 보여준다
      setState(() {
        // 진행 끝
        _busy = false;
        // 익명 로그인용 오류 문구
        _error = loginErrorMessage(e, anonymous: true);
      });
    }
  }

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
              // 오류가 있을 때만
              if (_error != null) ...[
                // 노란 안내 상자
                WarningBanner(_error!),
                // 간격
                const SizedBox(height: 14),
              ],
              // 흰 카드
              WhitePanel(
                // 세로 배치
                child: Column(
                  // 왼쪽 정렬
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 내용
                  children: [
                    // 입력칸 제목
                    const Text(
                      // 글자
                      '관리자 코드',
                      // 글자 모양
                      style: TextStyle(
                        // 크기 15
                        fontSize: 15,
                        // 굵게
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    // 간격
                    const SizedBox(height: 10),
                    // 코드 입력칸
                    TextField(
                      // 입력값 컨트롤러
                      controller: _code,
                      // 입력한 글자를 가린다
                      obscureText: true,
                      // 키보드 완료를 누르면 로그인
                      onSubmitted: (_) => _login(),
                      // 안내 글자
                      decoration: const InputDecoration(hintText: '관리자 코드'),
                    ),
                  ],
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
                // 진행 중이면 누를 수 없게(null), 아니면 로그인
                onPressed: _busy ? null : _login,
                // 진행 중이면 '확인 중...', 아니면 시작 글자
                child: Text(_busy ? '확인 중...' : '관리자로 시작하기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
