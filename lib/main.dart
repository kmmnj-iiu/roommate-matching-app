import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:dorm_mate/config/firebase_config.dart';
import 'package:dorm_mate/screens/role_selection_screen.dart';
import 'package:dorm_mate/ui/clean_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
  runApp(const RoommateApp());
}

class RoommateApp extends StatelessWidget {
  const RoommateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dorm Mate',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const RoleSelectionScreen(),
    );
  }
}

/// 앱 전체 테마 (화면 넘침 테스트도 같은 테마로 그린다)
ThemeData appTheme() {
  final baseTheme = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      surface: Colors.white,
    ),
  );

  return baseTheme.copyWith(
    // 채워진 버튼(FilledButton)은 기본이 파란 배경 + 흰 글자.
    // 다른 색이 필요한 버튼(연한 파랑 tonal, 빨간 초기화 등)만 화면에서 따로 지정한다
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
      ),
    ),
    // 창 제목이 화면 제목(22)보다 크지 않게 맞춘다
    dialogTheme: const DialogThemeData(
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: AppColors.text,
      ),
      contentTextStyle: TextStyle(
        fontSize: 15,
        height: 1.45,
        color: AppColors.text,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
    ),
  );
}
