import 'package:flutter/material.dart';

import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/student/matched_home_screen.dart';
import 'package:dorm_mate/screens/student/nickname_screen.dart';
import 'package:dorm_mate/screens/student/recommendation_dashboard_screen.dart';
import 'package:dorm_mate/screens/student/student_login_screen.dart';
import 'package:dorm_mate/screens/student/welcome_screen.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

/// 학생 선택 시 로그인 여부 → 닉네임 → 내 정보 등록 여부 → 매칭 확정 여부를 판별하여 화면을 분기하는 게이트
class EntryGate extends StatefulWidget {
  const EntryGate({super.key});

  @override
  State<EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<EntryGate> {
  bool _signedIn = false;
  StudentAccount? _account; // 학교 명단 정보 (학번·실명·닉네임)
  RegisteredUserProfile? _savedUser;
  StudentRef? _confirmedPartner; // 최종 확정된 룸메이트 (있으면 추천 기능 차단)
  bool _checking = true;
  String? _initError;
  bool _notOnRoster = false; // 로그인은 됐지만 기숙사 신청 명단(users 문서)에 없는 학번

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
        _notOnRoster = false;
      });
    }

    if (!UserStorageService.isSignedIn) {
      setState(() {
        _signedIn = false;
        _account = null;
        _savedUser = null;
        _confirmedPartner = null;
        _checking = false;
      });
      return;
    }

    try {
      final account = await UserStorageService.getMyAccount().timeout(
        const Duration(seconds: 20),
      );
      if (account == null) {
        if (!mounted) return;
        setState(() {
          _initError = '기숙사 신청 명단에 없는 학번이에요. 학번을 확인하거나 기숙사 사무실에 문의해 주세요.';
          _notOnRoster = true;
          _checking = false;
        });
        return;
      }
      final user = await UserStorageService.getMyProfile().timeout(
        const Duration(seconds: 20),
      );
      final partner = user == null
          ? null
          : await UserStorageService.getConfirmedPartner().timeout(
              const Duration(seconds: 20),
            );
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _account = account;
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
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _notOnRoster
                      ? Icons.person_off_rounded
                      : Icons.cloud_off_rounded,
                  size: 48,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 16),
                Text(
                  _notOnRoster ? '로그인할 수 없어요' : '정보를 불러오지 못했어요',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _initError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                if (!_notOnRoster)
                  FilledButton(
                    onPressed: _checkRegistration,
                    child: const Text('다시 시도'),
                  ),
                // 다른 학번으로 로그인할 수 있게 (명단에 없는 학번이면 다시 시도해도 같은 결과)
                if (UserStorageService.isSignedIn)
                  TextButton(
                    onPressed: _signOut,
                    child: const Text('로그아웃하고 다른 학번으로 로그인'),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_signedIn) {
      return StudentLoginScreen(onSignedIn: _checkRegistration);
    }

    // 첫 로그인: 학생끼리 볼 닉네임부터 정한다
    if (_account!.nickname.isEmpty) {
      return NicknameScreen(onSaved: _checkRegistration, onSignedOut: _signOut);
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
        onReturnFromStatus: () => _checkRegistration(silent: true),
        onSignedOut: _signOut,
      );
    }

    return RecommendationDashboardScreen(
      user: _savedUser!,
      // 신청 현황에서 확정이 끝났을 수 있으니 돌아오면 상태를 다시 확인한다
      onReturnFromStatus: () => _checkRegistration(silent: true),
      onProfileUpdated: (updated) {
        setState(() => _savedUser = updated);
      },
      onSignedOut: _signOut,
    );
  }

  Future<void> _signOut() async {
    await UserStorageService.signOut();
    await _checkRegistration();
  }
}
