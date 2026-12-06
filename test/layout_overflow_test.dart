// 작은 휴대폰 화면과 큰 글씨 설정에서 화면 요소가 넘치지(overflow) 않는지 확인한다.
// Firebase가 없어도 그릴 수 있는 화면은 모두 실제로 그려 본다.
// (Firebase를 쓰는 화면은 불러오기 실패 화면까지 그려진다)
import 'package:dorm_mate/main.dart';
import 'package:dorm_mate/models/profile_constants.dart';
import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/screens/role_selection_screen.dart';
import 'package:dorm_mate/screens/student/matched_home_screen.dart';
import 'package:dorm_mate/screens/student/nickname_screen.dart';
import 'package:dorm_mate/screens/student/profile_register_screen.dart';
import 'package:dorm_mate/screens/student/recommendation_dashboard_screen.dart';
import 'package:dorm_mate/screens/student/recommendation_detail_sheet.dart';
import 'package:dorm_mate/screens/student/result_screen.dart';
import 'package:dorm_mate/screens/student/roommate_chat_screen.dart';
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
import 'package:dorm_mate/screens/student/student_login_screen.dart';
import 'package:dorm_mate/screens/student/student_profile_sheet.dart';
import 'package:dorm_mate/screens/teacher/teacher_dashboard_page.dart';
import 'package:dorm_mate/screens/teacher/teacher_login_page.dart';
import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/services/teacher_matching_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 확인할 화면 크기와 글씨 배율. 320x568은 가장 작은 축에 드는 안드로이드 화면이고,
/// 글씨 2배는 휴대폰 설정의 '가장 큰 글씨'에 가깝다
const _configs = [
  (size: Size(320, 568), scale: 1.0),
  (size: Size(320, 568), scale: 1.3),
  (size: Size(320, 568), scale: 2.0),
  (size: Size(360, 640), scale: 1.5),
  (size: Size(360, 640), scale: 2.0),
  (size: Size(412, 915), scale: 2.0),
];

RegisteredUserProfile _me() => RegisteredUserProfile(
  studentId: '2026100001',
  name: '남궁민준',
  nickname: '부지런한부엉이',
  dorm: '101동',
  smoking: 'X',
  sleep: '23:30',
  wake: '07:30',
  firstClass: '월 09:00, 화 10:30, 수 09:00, 목 10:30, 금 $noClassText',
  dailyFirstClasses: const ['09:00', '10:30', '09:00', '10:30', noClassText],
  drinkingPerWeek: 7,
  cleaningPerWeek: 7,
  eatInRoom: '상관없음',
  callInRoom: '상관없음',
  lightSleeper: 'O',
  snoring: 'O',
  rank3Priorities: habitItems,
);

Roommate _mate(int i) => Roommate(
  studentId: '20261000${10 + i}',
  name: '남궁민준',
  nickname: '부지런한부엉이$i',
  dorm: '101동',
  smoking: 'X',
  sleep: '01:30',
  wake: '09:30',
  firstClass: '월 09:00, 화 10:30, 수 $noClassText, 목 10:30, 금 13:30',
  drinkingPerWeek: 7,
  cleaningPerWeek: 0,
  eatInRoom: '상관없음',
  callInRoom: '상관없음',
  lightSleeper: 'O',
  snoring: 'O',
).withStay(level: '중간', ratio: 42, summary: '평일 낮에는 거의 밖에 있고 밤 늦게 들어오는 편이에요.');

AiRecommendation _rec(int i) => AiRecommendation(
  profile: _mate(i),
  totalScore: 100,
  patternScore: 100,
  habitScore: 100,
  reason: '취침과 기상 시간이 비슷하고 첫 수업 시간도 대부분 겹쳐서 생활 리듬이 잘 맞아요. 청소 횟수는 차이가 있어요.',
  warnings: const ['잠귀가 예민한데 상대가 코를 골아요. 귀마개를 준비하는 게 좋아요.'],
);

TeacherStudent _student(int i, {bool auto = true}) => TeacherStudent(
  profile: _mate(i),
  preference: auto ? MatchingPreference.auto : MatchingPreference.choose,
);

TeacherPair _pair(int i, {String? warning}) => TeacherPair(
  a: _student(i),
  b: _student(i + 1),
  score: 100,
  patternScore: 100,
  habitScore: 100,
  reason: '취침·기상 시간이 비슷하고 생활습관 중요도도 잘 맞아요. 첫 수업 요일 차이는 조금 있어요.',
  warning: warning,
);

TeacherMatchResult _teacherResult() => TeacherMatchResult(
  groups: [
    TeacherGroupResult(groupKey: '101동 · 비흡연', pairs: [_pair(1), _pair(3)]),
  ],
  crossGroupPairs: [_pair(5, warning: '흡연 여부가 서로 달라요')],
  leftovers: [_student(7)],
);

TeacherOverview _overview({bool empty = false}) => TeacherOverview(
  totalCount: 60,
  matchedCount: 52,
  unmatched: empty
      ? const []
      : [for (var i = 0; i < 7; i++) _student(i, auto: i.isEven)],
  period: ApplicationPeriod(deadline: DateTime(2030, 12, 15, 23, 59)),
);

Future<void> _noop() async {}

/// 화면 이름 → 그 화면을 만드는 함수
final Map<String, Widget Function()> _screens = {
  '첫 화면': () => const RoleSelectionScreen(),
  '학생 로그인': () => StudentLoginScreen(onSignedIn: () {}),
  '닉네임 설정': () => NicknameScreen(onSaved: () {}, onSignedOut: _noop),
  '선생님 로그인': () => const TeacherLoginPage(),
  '선생님 대시보드': () => TeacherDashboardPage(initialOverview: _overview()),
  '선생님 대시보드(배정 대상 없음)': () =>
      TeacherDashboardPage(initialOverview: _overview(empty: true)),
  '선생님 대시보드(불러오기 실패)': () => const TeacherDashboardPage(),
  '선생님 매칭 결과': () => TeacherResultPage(result: _teacherResult()),
  '학생 대시보드': () => RecommendationDashboardScreen(
    user: _me(),
    onProfileUpdated: (_) {},
    onSignedOut: _noop,
    onReturnFromStatus: _noop,
  ),
  '추천 결과': () => ResultScreen(
    response: AiMatchResponse(
      recommendations: [for (var i = 0; i < 5; i++) _rec(i)],
      myStayLabel: '많음 (75%)',
    ),
    me: _me(),
  ),
  '쪽지함(불러오기 실패)': () => const RoommateStatusScreen(),
  '쪽지(불러오기 실패)': () => const RoommateChatScreen(
    myId: '2026100001',
    myName: '부지런한부엉이',
    partnerId: '2026100002',
    partnerName: '느긋한고양이',
  ),
  '확정 후 홈': () => MatchedHomeScreen(
    myId: '2026100001',
    myName: '남궁민준',
    partner: const StudentRef(id: '2026100002', name: '남궁서준'),
    onReturnFromStatus: _noop,
    onSignedOut: _noop,
  ),
};

/// 위젯을 그리고, 그동안 생긴 넘침(overflow) 오류를 모아 돌려준다
Future<List<String>> _collectOverflows(
  WidgetTester tester,
  Size size,
  double scale,
  Widget home, {
  Future<void> Function(WidgetTester tester)? afterPump,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final errors = <String>[];
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString();
    if (!text.contains('overflowed')) return; // Firebase 없음 등은 무시
    final where = RegExp(r'lib/[\w/]+\.dart:\d+')
        .allMatches(text)
        .map((m) => m.group(0))
        .toSet()
        .join(', ');
    errors.add('${details.exceptionAsString().split('\n').first} ($where)');
  };
  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    );
    await _settle(tester);
    if (afterPump != null) await afterPump(tester);
    // 남은 타이머(시간 제한, 스낵바)를 흘려보낸다
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpWidget(const SizedBox());
  } finally {
    FlutterError.onError = original;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
  return errors;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// 버튼 하나만 있는 화면에서 그 버튼으로 시트를 연다
Widget _sheetOpener(void Function(BuildContext context) open) => Scaffold(
  body: Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => open(context),
        child: const Text('열기'),
      ),
    ),
  ),
);

/// 접힌 카드(FoldableCard)를 모두 펼친다 (펼친 내용도 넘치지 않는지 보려고)
Future<void> _openAllFolds(WidgetTester tester) async {
  final arrows = find.byIcon(Icons.expand_more_rounded);
  final count = arrows.evaluate().length;
  for (var i = 0; i < count; i++) {
    if (i >= arrows.evaluate().length) break;
    await tester.ensureVisible(arrows.at(i));
    await tester.tap(arrows.at(i), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tapOpen(WidgetTester tester) async {
  await tester.tap(find.text('열기'));
  await _settle(tester);
}

void main() {
  for (final c in _configs) {
    final label =
        '${c.size.width.toInt()}x${c.size.height.toInt()} 글씨 ${c.scale}배';

    for (final entry in _screens.entries) {
      testWidgets('$label: ${entry.key}', (tester) async {
        final errors = await _collectOverflows(
          tester,
          c.size,
          c.scale,
          entry.value(),
          afterPump: _openAllFolds,
        );
        expect(errors, isEmpty);
      });
    }

    for (final step in ['1. 기본 조건', '2. 생활패턴', '3. 생활습관', '4. 중요도']) {
      for (final edit in [false, true]) {
        testWidgets('$label: 내 정보 ${edit ? '수정' : '등록'} $step', (tester) async {
          final errors = await _collectOverflows(
            tester,
            c.size,
            c.scale,
            edit
                ? ProfileRegisterScreen(initialProfile: _me())
                : ProfileRegisterScreen(onSaved: (_) {}, onSignedOut: _noop),
            afterPump: (tester) async {
              await tester.tap(find.text(step));
              await _settle(tester);
            },
          );
          expect(errors, isEmpty);
        });
      }
    }

    testWidgets('$label: 선생님 매칭 상세 시트', (tester) async {
      final errors = await _collectOverflows(
        tester,
        c.size,
        c.scale,
        TeacherResultPage(result: _teacherResult()),
        afterPump: (tester) async {
          await tester.tap(find.text('1위').first);
          await _settle(tester);
        },
      );
      expect(errors, isEmpty);
    });

    testWidgets('$label: 추천 상세 시트', (tester) async {
      final errors = await _collectOverflows(
        tester,
        c.size,
        c.scale,
        _sheetOpener(
          (context) => showRecommendationDetail(
            context,
            item: _rec(0),
            rank: 1,
            me: _me(),
            myStayLabel: '많음 (75%)',
            isLiked: () => true,
            onToggleLike: _noop,
          ),
        ),
        afterPump: _tapOpen,
      );
      expect(errors, isEmpty);
    });

    testWidgets('$label: 학생 프로필 시트', (tester) async {
      final errors = await _collectOverflows(
        tester,
        c.size,
        c.scale,
        _sheetOpener((context) => showStudentProfileSheet(context, _mate(0))),
        afterPump: _tapOpen,
      );
      expect(errors, isEmpty);
    });
  }
}
