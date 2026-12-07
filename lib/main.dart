// Firestore 설정(Settings)을 쓰기 위해 가져온다
import 'package:cloud_firestore/cloud_firestore.dart';
// Firebase 초기화를 위해 가져온다
import 'package:firebase_core/firebase_core.dart';
// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// Firebase 프로젝트 설정값(firebaseOptions)을 가져온다
import 'package:dorm_mate/config/firebase_config.dart';
// 첫 화면(학생/관리자 선택)을 가져온다
import 'package:dorm_mate/screens/role_selection_screen.dart';
// 앱 공통 색상(AppColors)을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

// 앱이 시작되는 곳
Future<void> main() async {
  // Flutter 엔진을 먼저 준비한다 (await를 쓰기 전에 필요)
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase를 우리 프로젝트 설정으로 연결한다
  await Firebase.initializeApp(options: firebaseOptions);
  // Firestore 설정을 바꾼다
  FirebaseFirestore.instance.settings = const Settings(
    // 기기에 데이터를 캐시하지 않는다 (항상 서버의 최신 값을 쓰기 위해)
    persistenceEnabled: false,
  );
  // 앱 화면을 띄운다
  runApp(const RoommateApp());
}

// 앱 전체를 감싸는 최상위 위젯
class RoommateApp extends StatelessWidget {
  // 생성자
  const RoommateApp({super.key});

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // Material 디자인 앱
    return MaterialApp(
      // 앱 이름 (최근 앱 목록 등에 표시)
      title: 'Dorm Mate',
      // 오른쪽 위 DEBUG 띠를 숨긴다
      debugShowCheckedModeBanner: false,
      // 앱 전체 테마
      theme: appTheme(),
      // 첫 화면
      home: const RoleSelectionScreen(),
    );
  }
}

/// 앱 전체 테마 (화면 넘침 테스트도 같은 테마로 그린다)
ThemeData appTheme() {
  // 기본 테마
  final baseTheme = ThemeData(
    // Material 3 디자인 사용
    useMaterial3: true,
    // 화면 배경색
    scaffoldBackgroundColor: AppColors.background,
    // 앱 색 구성 (파란색을 기준으로 자동 생성)
    colorScheme: ColorScheme.fromSeed(
      // 기준 색
      seedColor: AppColors.blue,
      // 카드 등 표면 색은 흰색
      surface: Colors.white,
    ),
  );

  // 기본 테마에서 일부만 바꾼 테마를 돌려준다
  return baseTheme.copyWith(
    // 채워진 버튼(FilledButton)은 기본이 파란 배경 + 흰 글자.
    // 다른 색이 필요한 버튼(연한 파랑 tonal, 빨간 초기화 등)만 화면에서 따로 지정한다
    filledButtonTheme: FilledButtonThemeData(
      // 버튼 모양
      style: FilledButton.styleFrom(
        // 배경 파랑
        backgroundColor: AppColors.blue,
        // 글자 흰색
        foregroundColor: Colors.white,
      ),
    ),
    // 창 제목이 화면 제목(22)보다 크지 않게 맞춘다
    dialogTheme: const DialogThemeData(
      // 창 제목 글자 모양
      titleTextStyle: TextStyle(
        // 크기 19
        fontSize: 19,
        // 아주 굵게
        fontWeight: FontWeight.w800,
        // 기본 글자색
        color: AppColors.text,
      ),
      // 창 본문 글자 모양
      contentTextStyle: TextStyle(
        // 크기 15
        fontSize: 15,
        // 줄 간격
        height: 1.45,
        // 기본 글자색
        color: AppColors.text,
      ),
    ),
    // 화면 위쪽 바(AppBar) 모양
    appBarTheme: const AppBarTheme(
      // 배경은 화면 배경과 같게
      backgroundColor: AppColors.background,
      // 글자·아이콘 색
      foregroundColor: AppColors.text,
      // 스크롤 시 색이 덮이지 않게
      surfaceTintColor: Colors.transparent,
      // 그림자 없음
      elevation: 0,
      // 스크롤해도 그림자 없음
      scrolledUnderElevation: 0,
    ),
    // 입력칸(TextField) 모양
    inputDecorationTheme: InputDecorationTheme(
      // 배경을 채운다
      filled: true,
      // 흰 배경
      fillColor: Colors.white,
      // 안쪽 여백
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      // 기본 테두리
      border: OutlineInputBorder(
        // 둥근 모서리
        borderRadius: BorderRadius.circular(14),
        // 연한 테두리 색
        borderSide: const BorderSide(color: AppColors.border),
      ),
      // 입력 가능 상태의 테두리
      enabledBorder: OutlineInputBorder(
        // 둥근 모서리
        borderRadius: BorderRadius.circular(14),
        // 연한 테두리 색
        borderSide: const BorderSide(color: AppColors.border),
      ),
      // 입력 중(포커스) 테두리
      focusedBorder: OutlineInputBorder(
        // 둥근 모서리
        borderRadius: BorderRadius.circular(14),
        // 파란 테두리, 조금 두껍게
        borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
    ),
  );
}
