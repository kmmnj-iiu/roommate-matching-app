// 작은 휴대폰 화면과 큰 글씨 설정에서 화면 요소가 넘치지(overflow) 않는지 확인한다.
// Firebase가 없어도 그릴 수 있는 화면은 모두 실제로 그려 본다.
// (Firebase를 쓰는 화면은 불러오기 실패 화면까지 그려진다)
// 앱 테마(appTheme)
import 'package:dorm_mate/main.dart';
// 습관 항목, 수업 없음 글자
import 'package:dorm_mate/models/profile_constants.dart';
// Roommate 모델
import 'package:dorm_mate/models/roommate.dart';
// 학생 모델들
import 'package:dorm_mate/models/student_models.dart';
// 첫 화면
import 'package:dorm_mate/screens/role_selection_screen.dart';
// 확정 후 홈
import 'package:dorm_mate/screens/student/matched_home_screen.dart';
// 내 정보 등록
import 'package:dorm_mate/screens/student/profile_register/profile_register_screen.dart';
// 학생 대시보드
import 'package:dorm_mate/screens/student/recommendation_dashboard_screen.dart';
// 추천 상세 시트
import 'package:dorm_mate/screens/student/recommendation_detail_sheet.dart';
// 추천 결과
import 'package:dorm_mate/screens/student/result_screen.dart';
// 쪽지 화면
import 'package:dorm_mate/screens/student/roommate_chat_screen.dart';
// 쪽지함(신청 현황)
import 'package:dorm_mate/screens/student/roommate_status_screen.dart';
// 학생 로그인
import 'package:dorm_mate/screens/student/student_login_screen.dart';
// 학생 프로필 시트
import 'package:dorm_mate/screens/student/student_profile_sheet.dart';
// 선생님 대시보드
import 'package:dorm_mate/screens/teacher/teacher_dashboard_page.dart';
// 선생님 로그인
import 'package:dorm_mate/screens/teacher/teacher_login_page.dart';
// 선생님 매칭 결과
import 'package:dorm_mate/screens/teacher/teacher_result_page.dart';
// 선생님 모델들
import 'package:dorm_mate/models/teacher_models.dart';
// 추천 결과 모델
import 'package:dorm_mate/models/recommendation.dart';
// Flutter 위젯
import 'package:flutter/material.dart';
// Flutter 테스트 도구
import 'package:flutter_test/flutter_test.dart';

/// 확인할 화면 크기와 글씨 배율. 320x568은 가장 작은 축에 드는 안드로이드 화면이고,
/// 글씨 2배는 휴대폰 설정의 '가장 큰 글씨'에 가깝다
const _configs = [
  // 아주 작은 화면, 보통 글씨
  (size: Size(320, 568), scale: 1.0),
  // 아주 작은 화면, 조금 큰 글씨
  (size: Size(320, 568), scale: 1.3),
  // 아주 작은 화면, 가장 큰 글씨
  (size: Size(320, 568), scale: 2.0),
  // 작은 화면, 큰 글씨
  (size: Size(360, 640), scale: 1.5),
  // 작은 화면, 가장 큰 글씨
  (size: Size(360, 640), scale: 2.0),
  // 큰 화면, 가장 큰 글씨
  (size: Size(412, 915), scale: 2.0),
];

// 테스트용 내 프로필 (값을 일부러 길고 극단적으로)
RegisteredUserProfile _me() => RegisteredUserProfile(
  // 학번
  studentId: '2026100001',
  // 긴 실명
  name: '남궁민준',
  // 긴 닉네임
  nickname: '부지런한부엉이',
  // 동
  dorm: '101동',
  // 비흡연
  smoking: 'X',
  // 취침
  sleep: '23:30',
  // 기상
  wake: '07:30',
  // 첫 수업 요약
  firstClass: '월 09:00, 화 10:30, 수 09:00, 목 10:30, 금 $noClassText',
  // 요일별 첫 수업
  dailyFirstClasses: const ['09:00', '10:30', '09:00', '10:30', noClassText],
  // 음주 최대
  drinkingPerWeek: 7,
  // 청소 최대
  cleaningPerWeek: 7,
  // 방 안 식사
  eatInRoom: '상관없음',
  // 방 안 통화
  callInRoom: '상관없음',
  // 잠귀 예민
  lightSleeper: 'O',
  // 코골이
  snoring: 'O',
  // 기본 중요도 순서
  rank3Priorities: habitItems,
);

// 테스트용 후보 학생 i번
Roommate _mate(int i) => Roommate(
  // 학번 (i에 따라 다름)
  studentId: '20261000${10 + i}',
  // 실명
  name: '남궁민준',
  // 긴 닉네임 + 번호
  nickname: '부지런한부엉이$i',
  // 동
  dorm: '101동',
  // 비흡연
  smoking: 'X',
  // 취침
  sleep: '01:30',
  // 기상
  wake: '09:30',
  // 첫 수업 요약
  firstClass: '월 09:00, 화 10:30, 수 $noClassText, 목 10:30, 금 13:30',
  // 음주
  drinkingPerWeek: 7,
  // 청소
  cleaningPerWeek: 0,
  // 방 안 식사
  eatInRoom: '상관없음',
  // 방 안 통화
  callInRoom: '상관없음',
  // 잠귀
  lightSleeper: 'O',
  // 코골이
  snoring: 'O',
  // 긴 체류 설명을 붙인다
).withStay(level: '중간', ratio: 42, summary: '평일 낮에는 거의 밖에 있고 밤 늦게 들어오는 편이에요.');

// 테스트용 추천 항목 (긴 이유와 주의사항)
AiRecommendation _rec(int i) => AiRecommendation(
  // 후보
  profile: _mate(i),
  // 종합 점수 (세 자리)
  totalScore: 100,
  // 생활패턴 점수
  patternScore: 100,
  // 생활습관 점수
  habitScore: 100,
  // 긴 이유
  reason: '취침과 기상 시간이 비슷하고 첫 수업 시간도 대부분 겹쳐서 생활 리듬이 잘 맞아요. 청소 횟수는 차이가 있어요.',
  // 긴 주의사항
  warnings: const ['잠귀가 예민한데 상대가 코를 골아요. 귀마개를 준비하는 게 좋아요.'],
);

// 테스트용 선생님 화면 학생
TeacherStudent _student(int i, {bool auto = true}) => TeacherStudent(
  // 프로필
  profile: _mate(i),
  // 자동 또는 직접
  preference: auto ? MatchingPreference.auto : MatchingPreference.choose,
);

// 테스트용 쌍
TeacherPair _pair(int i, {String? warning}) => TeacherPair(
  // 학생 a
  a: _student(i),
  // 학생 b
  b: _student(i + 1),
  // 종합 점수
  score: 100,
  // 생활패턴
  patternScore: 100,
  // 생활습관
  habitScore: 100,
  // 긴 이유
  reason: '취침·기상 시간이 비슷하고 생활습관 중요도도 잘 맞아요. 첫 수업 요일 차이는 조금 있어요.',
  // 주의사항
  warning: warning,
);

// 테스트용 선생님 매칭 결과
TeacherMatchResult _teacherResult() => TeacherMatchResult(
  // 그룹 결과 하나 (쌍 2개)
  groups: [
    // 101동 비흡연 그룹
    TeacherGroupResult(groupKey: '101동 · 비흡연', pairs: [_pair(1), _pair(3)]),
  ],
  // 그룹 간 쌍 (주의사항 있음)
  crossGroupPairs: [_pair(5, warning: '흡연 여부가 서로 달라요')],
  // 남은 학생
  leftovers: [_student(7)],
);

// 테스트용 대시보드 요약 (empty면 배정 대상 없음)
TeacherOverview _overview({bool empty = false}) => TeacherOverview(
  // 전체 학생
  totalCount: 60,
  // 확정 학생
  matchedCount: 52,
  // 배정 대상
  unmatched: empty
      ? const []
      // 7명 (짝수 번은 자동, 홀수 번은 직접)
      : [for (var i = 0; i < 7; i++) _student(i, auto: i.isEven)],
  // 마감일
  period: ApplicationPeriod(deadline: DateTime(2030, 12, 15, 23, 59)),
);

// 아무것도 안 하는 비동기 함수 (콜백 자리 채우기용)
Future<void> _noop() async {}

/// 화면 이름 → 그 화면을 만드는 함수
final Map<String, Widget Function()> _screens = {
  // 첫 화면
  '첫 화면': () => const RoleSelectionScreen(),
  // 학생 로그인
  '학생 로그인': () => StudentLoginScreen(onSignedIn: () {}),
  // 선생님 로그인
  '선생님 로그인': () => const TeacherLoginPage(),
  // 선생님 대시보드 (테스트용 요약을 바로 넣음)
  '선생님 대시보드': () => TeacherDashboardPage(initialOverview: _overview()),
  // 배정 대상이 없는 대시보드
  '선생님 대시보드(배정 대상 없음)': () =>
      TeacherDashboardPage(initialOverview: _overview(empty: true)),
  // Firebase 없이 열어 실패 화면이 나오는 대시보드
  '선생님 대시보드(불러오기 실패)': () => const TeacherDashboardPage(),
  // 선생님 매칭 결과
  '선생님 매칭 결과': () => TeacherResultPage(result: _teacherResult()),
  // 학생 대시보드
  '학생 대시보드': () => RecommendationDashboardScreen(
    // 내 프로필
    user: _me(),
    // 프로필 수정 처리 (아무것도 안 함)
    onProfileUpdated: (_) {},
    // 로그아웃
    onSignedOut: _noop,
    // 쪽지함 복귀
    onReturnFromStatus: _noop,
  ),
  // 추천 결과
  '추천 결과': () => ResultScreen(
    // 추천 5개
    response: AiMatchResponse(
      // 5명
      recommendations: [for (var i = 0; i < 5; i++) _rec(i)],
      // 내 체류
      myStayLabel: '많음 (75%)',
    ),
    // 내 프로필
    me: _me(),
  ),
  // 쪽지함 (Firebase 없어 실패 화면)
  '쪽지함(불러오기 실패)': () => const RoommateStatusScreen(),
  // 쪽지 화면 (Firebase 없어 실패 화면)
  '쪽지(불러오기 실패)': () => const RoommateChatScreen(
    // 내 학번
    myId: '2026100001',
    // 내 닉네임
    myName: '부지런한부엉이',
    // 상대 학번
    partnerId: '2026100002',
    // 상대 닉네임
    partnerName: '느긋한고양이',
  ),
  // 확정 후 홈
  '확정 후 홈': () => MatchedHomeScreen(
    // 내 학번
    myId: '2026100001',
    // 내 이름
    myName: '남궁민준',
    // 룸메이트
    partner: const StudentRef(id: '2026100002', name: '남궁서준'),
    // 쪽지함 복귀
    onReturnFromStatus: _noop,
    // 로그아웃
    onSignedOut: _noop,
  ),
};

/// 위젯을 그리고, 그동안 생긴 넘침(overflow) 오류를 모아 돌려준다
Future<List<String>> _collectOverflows(
  // 테스트 도구
  WidgetTester tester,
  // 화면 크기
  Size size,
  // 글씨 배율
  double scale,
  // 그릴 화면
  Widget home, {
  // 그린 뒤 할 일 (탭 누르기 등)
  Future<void> Function(WidgetTester tester)? afterPump,
}) async {
  // 화면 크기 설정
  tester.view.physicalSize = size;
  // 픽셀 비율 1
  tester.view.devicePixelRatio = 1;
  // 모은 넘침 오류
  final errors = <String>[];
  // 원래 오류 처리기 (나중에 되돌림)
  final original = FlutterError.onError;
  // 오류 처리기를 바꾼다
  FlutterError.onError = (details) {
    // 오류 전체 글자
    final text = details.toString();
    // 넘침 오류가 아니면 무시
    if (!text.contains('overflowed')) return; // Firebase 없음 등은 무시
    // 오류가 난 코드 위치들 (lib/...dart:줄)
    final where = RegExp(r'lib/[\w/]+\.dart:\d+')
        // 모두 찾기
        .allMatches(text)
        // 찾은 글자
        .map((m) => m.group(0))
        // 중복 제거
        .toSet()
        // 쉼표로 잇기
        .join(', ');
    // 첫 줄 + 위치를 기록
    errors.add('${details.exceptionAsString().split('\n').first} ($where)');
  };
  // 끝나면 설정을 꼭 되돌린다
  try {
    // 화면을 그린다
    await tester.pumpWidget(
      // 앱 틀
      MaterialApp(
        // 앱 테마
        theme: appTheme(),
        // 글씨 배율을 덮어쓴다
        builder: (context, child) => MediaQuery(
          // 지금 값에서 글씨 배율만 바꿈
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          // 원래 화면
          child: child!,
        ),
        // 그릴 화면
        home: home,
      ),
    );
    // 애니메이션을 흘려보낸다
    await _settle(tester);
    // 추가 동작이 있으면 실행
    if (afterPump != null) await afterPump(tester);
    // 남은 타이머(시간 제한, 스낵바)를 흘려보낸다
    await tester.pump(const Duration(seconds: 30));
    // 화면을 비운다
    await tester.pumpWidget(const SizedBox());
  } finally {
    // 오류 처리기 되돌리기
    FlutterError.onError = original;
    // 화면 크기 되돌리기
    tester.view.resetPhysicalSize();
    // 픽셀 비율 되돌리기
    tester.view.resetDevicePixelRatio();
  }
  // 모은 오류
  return errors;
}

// 0.3초씩 5번 시간을 흘려보낸다 (애니메이션·로딩 끝나기 기다리기)
Future<void> _settle(WidgetTester tester) async {
  // 5번
  for (var i = 0; i < 5; i++) {
    // 0.3초
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// 버튼 하나만 있는 화면에서 그 버튼으로 시트를 연다
Widget _sheetOpener(void Function(BuildContext context) open) => Scaffold(
  // 본문
  body: Builder(
    // context를 얻기 위한 Builder
    builder: (context) => Center(
      // '열기' 버튼
      child: TextButton(
        // 누르면 시트 열기
        onPressed: () => open(context),
        // 글자
        child: const Text('열기'),
      ),
    ),
  ),
);

/// 접힌 카드(FoldableCard)를 모두 펼친다 (펼친 내용도 넘치지 않는지 보려고)
Future<void> _openAllFolds(WidgetTester tester) async {
  // 펼침 화살표 아이콘들
  final arrows = find.byIcon(Icons.expand_more_rounded);
  // 처음 개수
  final count = arrows.evaluate().length;
  // 하나씩
  for (var i = 0; i < count; i++) {
    // 펼치다 개수가 줄었으면 그만
    if (i >= arrows.evaluate().length) break;
    // 화면에 보이게 스크롤
    await tester.ensureVisible(arrows.at(i));
    // 누른다 (가려져도 경고 안 함)
    await tester.tap(arrows.at(i), warnIfMissed: false);
    // 0.3초 흘려보내기
    await tester.pump(const Duration(milliseconds: 300));
  }
}

// '열기' 버튼을 누르고 기다린다
Future<void> _tapOpen(WidgetTester tester) async {
  // 누르기
  await tester.tap(find.text('열기'));
  // 기다리기
  await _settle(tester);
}

// 테스트 시작점
void main() {
  // 화면 크기·글씨 배율 조합마다
  for (final c in _configs) {
    // 테스트 이름 앞부분 (예: '320x568 글씨 2.0배')
    final label =
        '${c.size.width.toInt()}x${c.size.height.toInt()} 글씨 ${c.scale}배';

    // 화면마다
    for (final entry in _screens.entries) {
      // 테스트 하나
      testWidgets('$label: ${entry.key}', (tester) async {
        // 그려 보고 넘침 오류를 모은다
        final errors = await _collectOverflows(
          // 도구
          tester,
          // 크기
          c.size,
          // 배율
          c.scale,
          // 화면
          entry.value(),
          // 접힌 카드를 모두 펼친다
          afterPump: _openAllFolds,
        );
        // 오류가 없어야 통과
        expect(errors, isEmpty);
      });
    }

    // 등록 화면의 4단계마다
    for (final step in ['1. 기본 조건', '2. 생활패턴', '3. 생활습관', '4. 중요도']) {
      // 등록 모드와 수정 모드 둘 다
      for (final edit in [false, true]) {
        // 테스트 하나
        testWidgets('$label: 내 정보 ${edit ? '수정' : '등록'} $step', (tester) async {
          // 그려 보고 넘침 오류를 모은다
          final errors = await _collectOverflows(
            // 도구
            tester,
            // 크기
            c.size,
            // 배율
            c.scale,
            // 수정이면 기존 프로필로, 등록이면 빈 폼으로
            edit
                ? ProfileRegisterScreen(initialProfile: _me())
                : ProfileRegisterScreen(onSaved: (_) {}, onSignedOut: _noop),
            // 그린 뒤
            afterPump: (tester) async {
              // 해당 단계 이름을 눌러 이동
              await tester.tap(find.text(step));
              // 기다리기
              await _settle(tester);
            },
          );
          // 오류가 없어야 통과
          expect(errors, isEmpty);
        });
      }
    }

    // 선생님 쌍 상세 시트
    testWidgets('$label: 선생님 매칭 상세 시트', (tester) async {
      // 그려 보고 넘침 오류를 모은다
      final errors = await _collectOverflows(
        // 도구
        tester,
        // 크기
        c.size,
        // 배율
        c.scale,
        // 결과 화면
        TeacherResultPage(result: _teacherResult()),
        // 그린 뒤
        afterPump: (tester) async {
          // 첫 '1위' 쌍을 눌러 시트 열기
          await tester.tap(find.text('1위').first);
          // 기다리기
          await _settle(tester);
        },
      );
      // 오류가 없어야 통과
      expect(errors, isEmpty);
    });

    // 학생 추천 상세 시트
    testWidgets('$label: 추천 상세 시트', (tester) async {
      // 그려 보고 넘침 오류를 모은다
      final errors = await _collectOverflows(
        // 도구
        tester,
        // 크기
        c.size,
        // 배율
        c.scale,
        // 버튼으로 시트를 여는 화면
        _sheetOpener(
          // 추천 상세 시트 열기
          (context) => showRecommendationDetail(
            // 화면
            context,
            // 추천 항목
            item: _rec(0),
            // 1위
            rank: 1,
            // 내 프로필
            me: _me(),
            // 내 체류
            myStayLabel: '많음 (75%)',
            // 신청한 상태
            isLiked: () => true,
            // 하트 처리
            onToggleLike: _noop,
          ),
        ),
        // '열기' 누르기
        afterPump: _tapOpen,
      );
      // 오류가 없어야 통과
      expect(errors, isEmpty);
    });

    // 학생 프로필 시트
    testWidgets('$label: 학생 프로필 시트', (tester) async {
      // 그려 보고 넘침 오류를 모은다
      final errors = await _collectOverflows(
        // 도구
        tester,
        // 크기
        c.size,
        // 배율
        c.scale,
        // 버튼으로 프로필 시트를 여는 화면
        _sheetOpener((context) => showStudentProfileSheet(context, _mate(0))),
        // '열기' 누르기
        afterPump: _tapOpen,
      );
      // 오류가 없어야 통과
      expect(errors, isEmpty);
    });
  }
}
