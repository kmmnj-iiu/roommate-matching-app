// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 프로필·StudentRef 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 확정 후 홈 화면을 가져온다
import 'package:dorm_mate/screens/student/matched_home_screen.dart';
// 내 정보 등록 화면을 가져온다
import 'package:dorm_mate/screens/student/profile_register/profile_register_screen.dart';
// 추천 대시보드 화면을 가져온다
import 'package:dorm_mate/screens/student/recommendation_dashboard_screen.dart';
// 학번 로그인 화면을 가져온다
import 'package:dorm_mate/screens/student/student_login_screen.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 선택 시 로그인 여부 → 닉네임 → 내 정보 등록 여부 → 매칭 확정 여부를 판별하여 화면을 분기하는 게이트
class EntryGate extends StatefulWidget {
  // 생성자
  const EntryGate({super.key});

  // 상태 객체를 만든다
  @override
  State<EntryGate> createState() => _EntryGateState();
}

// 게이트의 상태
class _EntryGateState extends State<EntryGate> {
  // 로그인했는지
  bool _signedIn = false;
  // 내 생활 프로필 (등록 전이면 null)
  RegisteredUserProfile? _savedUser;
  // 확정 상대
  StudentRef? _confirmedPartner; // 최종 확정된 룸메이트 (있으면 추천 기능 차단)
  // 확인 중인지 (로딩 표시)
  bool _checking = true;
  // 확인 중 오류 문구
  String? _initError;

  // 화면이 처음 만들어질 때
  @override
  void initState() {
    // 부모 초기화
    super.initState();
    // 상태 확인 시작
    _checkRegistration();
  }

  /// 로그인·프로필·확정 상태를 다시 확인한다.
  /// [silent]가 true면 로딩 화면 없이 뒤에서 확인한다 (다른 화면에서 돌아올 때)
  Future<void> _checkRegistration({bool silent = false}) async {
    // 조용히 확인하는 게 아니면
    if (!silent) {
      // 로딩 화면을 켜고 오류를 지운다
      setState(() {
        // 로딩 중
        _checking = true;
        // 오류 지우기
        _initError = null;
      });
    }

    // 로그인하지 않았으면
    if (!UserStorageService.isSignedIn) {
      // 모든 상태를 비우고 로그인 화면으로
      setState(() {
        // 로그아웃 상태
        _signedIn = false;
        // 프로필 없음
        _savedUser = null;
        // 확정 상대 없음
        _confirmedPartner = null;
        // 확인 끝
        _checking = false;
      });
      // 더 확인할 것 없음
      return;
    }

    // 서버에서 상태를 읽는다
    try {
      // 명단 정보 (20초 안에 응답이 없으면 시간 초과)
      final account = await UserStorageService.getMyAccount().timeout(
        // 20초
        const Duration(seconds: 20),
      );
      // 명단에 없는 학번이면
      if (account == null) {
        // 안내 예외
        throw Exception('명단에 없는 학번이에요.');
      }
      // 생활 프로필 (등록 전이면 null)
      final user = await UserStorageService.getMyProfile().timeout(
        // 20초
        const Duration(seconds: 20),
      );
      // 프로필이 없으면 확정도 있을 수 없으니 건너뛰고, 있으면 확정 상대를 읽는다
      final partner = user == null
          ? null
          : await UserStorageService.getConfirmedPartner().timeout(
              // 20초
              const Duration(seconds: 20),
            );
      // 기다리는 동안 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 읽은 값을 화면 상태에 넣는다
      setState(() {
        // 로그인 상태
        _signedIn = true;
        // 프로필
        _savedUser = user;
        // 확정 상대
        _confirmedPartner = partner;
        // 확인 끝
        _checking = false;
      });
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 오류 문구를 보여준다
      setState(() {
        // 한국어 오류 문구
        _initError = friendlyError(e);
        // 확인 끝
        _checking = false;
      });
    }
  }

  // 상태에 따라 보여줄 화면을 고른다
  @override
  Widget build(BuildContext context) {
    // 확인 중이면
    if (_checking) {
      // 가운데 로딩 원
      return const Scaffold(
        // 파란 로딩 원
        body: Center(child: CircularProgressIndicator(color: AppColors.blue)),
      );
    }

    // 오류가 있으면
    if (_initError != null) {
      // 오류 화면
      return Scaffold(
        // 위쪽 바
        appBar: AppBar(title: const AppBrandTitle()),
        // 본문
        body: SafeArea(
          // 공통 오류 화면
          child: ErrorStateView(
            // 구름 끊김 아이콘
            icon: Icons.cloud_off_rounded,
            // 제목
            title: '서버에 연결하지 못했어요',
            // 오류 설명
            message: _initError!,
            // 다시 시도하면 다시 확인
            onRetry: _checkRegistration,
          ),
        ),
      );
    }

    // 로그인하지 않았으면
    if (!_signedIn) {
      // 로그인 화면 (로그인하면 다시 확인)
      return StudentLoginScreen(onSignedIn: _checkRegistration);
    }

    // 생활 프로필이 없으면
    if (_savedUser == null) {
      // 프로필이 없으면 안내 화면 없이 바로 등록 화면을 연다
      return ProfileRegisterScreen(
        // 저장하면 그 프로필로 상태를 바꾼다 (대시보드로 넘어감)
        onSaved: (profile) => setState(() => _savedUser = profile),
        // 로그아웃
        onSignedOut: _signOut,
      );
    }

    // 최종 룸메이트가 확정된 학생은 추천·신청 기능 대신 매칭 완료 화면을 본다
    if (_confirmedPartner != null) {
      // 확정 후 홈
      return MatchedHomeScreen(
        // 내 학번
        myId: _savedUser!.studentId,
        // 내 이름
        myName: _savedUser!.name,
        // 룸메이트
        partner: _confirmedPartner!,
        // 쪽지함에서 돌아오면 조용히 다시 확인
        onReturnFromStatus: () => _checkRegistration(silent: true),
        // 로그아웃
        onSignedOut: _signOut,
      );
    }

    // 그 밖에는 추천 대시보드
    return RecommendationDashboardScreen(
      // 내 프로필
      user: _savedUser!,
      // 신청 현황에서 확정이 끝났을 수 있으니 돌아오면 상태를 다시 확인한다
      onReturnFromStatus: () => _checkRegistration(silent: true),
      // 프로필을 수정하면
      onProfileUpdated: (updated) {
        // 새 프로필로 바꾼다
        setState(() => _savedUser = updated);
      },
      // 로그아웃
      onSignedOut: _signOut,
    );
  }

  // 로그아웃하고 상태를 다시 확인한다 (로그인 화면으로)
  Future<void> _signOut() async {
    // 로그아웃
    await UserStorageService.signOut();
    // 다시 확인
    await _checkRegistration();
  }
}
