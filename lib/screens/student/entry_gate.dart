import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/matched_home_screen.dart';
import 'package:dorm_mate/screens/student/recommendation_dashboard_screen.dart';
import 'package:dorm_mate/screens/student/student_login_screen.dart';
import 'package:dorm_mate/screens/student/welcome_screen.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 모드 입구: 로그인 여부 → 내 정보 등록 여부 → 매칭 확정 여부를 확인해
/// 로그인 / 환영(등록) / 추천 대시보드 / 확정 후 홈 중 하나를 보여준다
class EntryGate extends StatefulWidget {
  const EntryGate({super.key});

  @override
  State<EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<EntryGate> {
  static const _timeout = Duration(seconds: 20);

  bool _signedIn = false;
  RegisteredUserProfile? _savedUser;
  StudentRef? _confirmedPartner; // 최종 확정된 룸메이트 (있으면 추천 기능 차단)
  bool _checking = true;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _checkRegistration();
  }

  /// 로그인·프로필·확정 상태를 다시 확인한다.
  /// [silent]가 true면 로딩 화면 없이 뒤에서 확인한다 (다른 화면에서 돌아올 때)
  Future<void> _checkRegistration({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _checking = true;
        _initError = null;
      });
    }

    if (!UserStorageService.isSignedIn) {
      setState(() {
        _signedIn = false;
        _savedUser = null;
        _confirmedPartner = null;
        _checking = false;
      });
      return;
    }

    try {
      final user = await UserStorageService.getMyProfile().timeout(_timeout);
      final partner = user == null
          ? null
          : await UserStorageService.getConfirmedPartner().timeout(_timeout);
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _savedUser = user;
        _confirmedPartner = partner;
        _checking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = friendlyError(e);
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.blue)),
      );
    }

    if (_initError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: ErrorRetryView(
            title: '정보를 불러오지 못했어요',
            message: _initError!,
            onRetry: _checkRegistration,
            // 다른 학번으로 로그인할 수 있게
            extra: UserStorageService.isSignedIn
                ? TextButton(
                    onPressed: _signOut,
                    child: const Text('로그아웃하고 다른 학번으로 로그인'),
                  )
                : null,
          ),
        ),
      );
    }

    if (!_signedIn) {
      return StudentLoginScreen(onSignedIn: _checkRegistration);
    }

    if (_savedUser == null) {
      return WelcomeScreen(
        onRegistered: (profile) {
          setState(() => _savedUser = profile);
        },
        onSignedOut: _signOut,
      );
    }

    // 최종 룸메이트가 확정된 학생은 추천·신청 기능 대신 매칭 완료 화면을 본다
    if (_confirmedPartner != null) {
      return MatchedHomeScreen(
        myId: _savedUser!.studentId,
        myName: _savedUser!.name,
        partner: _confirmedPartner!,
        onReturnFromStatus: _recheckSilently,
        onSignedOut: _signOut,
      );
    }

    return RecommendationDashboardScreen(
      user: _savedUser!,
      // 신청 현황에서 확정이 끝났을 수 있으니 돌아오면 상태를 다시 확인한다
      onReturnFromStatus: _recheckSilently,
      onProfileUpdated: (updated) {
        setState(() => _savedUser = updated);
      },
      onSignedOut: _signOut,
    );
  }

  Future<void> _recheckSilently() => _checkRegistration(silent: true);

  Future<void> _signOut() async {
    try {
      await UserStorageService.signOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('로그아웃하지 못했어요. ${friendlyError(e)}')),
      );
      return;
    }
    await _checkRegistration();
  }
}
