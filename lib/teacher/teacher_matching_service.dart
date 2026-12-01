import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import '../student/ai_matching_service.dart';
import '../student/dorm_stay_service.dart';
import '../student/roommate.dart';
import '../student/user_storage_service.dart';

/// 선생님 화면에서 다루는 학생 한 명 (프로필 + 매칭 방식 + 습관 우선순위)
class TeacherStudent {
  /// 우선순위를 등록하지 않은 학생(샘플 등)에게 쓰는 기본 순서
  static const defaultPriorities = [
    '잠귀 예민도',
    '코골이 여부',
    '청소 빈도',
    '방 안 식사',
    '방 안 통화',
    '음주 빈도',
  ];

  final Roommate profile;
  final String preference; // MatchingPreference.choose / auto
  final List<String> priorities; // 생활습관 중요도 순서 (앞일수록 중요)
  final String? uid; // users 문서 id (샘플 학생은 null)

  TeacherStudent({
    required this.profile,
    required this.preference,
    this.priorities = defaultPriorities,
    this.uid,
  });

  String get id => profile.studentId;
  String get name => profile.name;
  bool get wantsAuto => preference == MatchingPreference.auto;

  /// 같은 방 배정이 가능한 그룹 (동 + 흡연 여부)
  String get groupKey =>
      '${profile.dorm} · ${profile.smoking == 'O' ? '흡연' : '비흡연'}';

  /// AI 프롬프트에 넣을 학생 정보 (모든 항목)
  Map<String, dynamic> toAiJson() => {
    'id': id,
    'sleep': profile.sleep,
    'wake': profile.wake,
    'first_class': profile.firstClass,
    'stay': profile.stayLabel,
    if (profile.staySummary.isNotEmpty) 'stay_pattern': profile.staySummary,
    'drink_per_week': profile.drinkingPerWeek,
    'clean_per_week': profile.cleaningPerWeek,
    'eat_in_room': profile.eatInRoom,
    'call_in_room': profile.callInRoom,
    'light_sleeper': profile.lightSleeper,
    'snoring': profile.snoring,
    'priorities': priorities,
  };
}

/// 대시보드 요약 정보
class TeacherOverview {
  final int totalCount; // 프로필을 등록한 전체 학생
  final int matchedCount; // 이미 확정된 학생
  final List<TeacherStudent> unmatched; // 아직 룸메이트가 없는 학생 (배정 대상)
  final ApplicationPeriod period;

  TeacherOverview({
    required this.totalCount,
    required this.matchedCount,
    required this.unmatched,
    required this.period,
  });

  int get autoCount => unmatched.where((s) => s.wantsAuto).length;
  int get notAppliedCount => unmatched.length - autoCount;

  /// 그룹(동 · 흡연)별 배정 대상, 그룹 이름순
  Map<String, List<TeacherStudent>> get groups {
    final map = <String, List<TeacherStudent>>{};
    for (final s in unmatched) {
      map.putIfAbsent(s.groupKey, () => []).add(s);
    }
    final keys = map.keys.toList()..sort();
    return {for (final k in keys) k: map[k]!};
  }
}

/// AI가 제안한 한 쌍
class TeacherPair {
  final TeacherStudent a;
  final TeacherStudent b;
  final double score; // 40~100 (생활패턴 70% + 생활습관 30%)
  final double patternScore; // 생활패턴 점수 (취침·기상·첫 수업·체류)
  final double habitScore; // 생활습관 점수 (6가지 습관 + 우선순위)
  final String reason;
  final String? warning; // 흡연 여부가 다른 쌍 등 주의사항
  bool selected = true; // 확정할 쌍으로 선택됐는지 (화면에서 해제 가능)

  TeacherPair({
    required this.a,
    required this.b,
    required this.score,
    required this.patternScore,
    required this.habitScore,
    required this.reason,
    this.warning,
  });
}

/// 그룹 하나의 매칭 결과
class TeacherGroupResult {
  final String groupKey;
  final List<TeacherPair> pairs;

  TeacherGroupResult({required this.groupKey, required this.pairs});
}

/// 일괄 매칭 전체 결과
class TeacherMatchResult {
  final List<TeacherGroupResult> groups;
  final List<TeacherPair> crossGroupPairs; // 같은 동, 흡연 여부가 다른 남은 학생끼리
  final List<TeacherStudent> leftovers; // 짝을 찾지 못한 학생

  TeacherMatchResult({
    required this.groups,
    required this.crossGroupPairs,
    required this.leftovers,
  });

  List<TeacherPair> get allPairs => [
    for (final g in groups) ...g.pairs,
    ...crossGroupPairs,
  ];
}

/// 확정 저장 결과
class TeacherConfirmSummary {
  final int saved;
  final List<String> skipped; // 이미 다른 사람과 확정되어 건너뛴 쌍

  TeacherConfirmSummary({required this.saved, required this.skipped});
}

/// 선생님(생활관 관리자) 쪽 데이터 접근 + AI 일괄 매칭
///
/// 흐름: loadOverview() → generateMatches() → (화면에서 선택) → confirmPairs()
class TeacherMatchingService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// 데모용 관리자 코드. 실제 서비스라면 관리자 계정 인증으로 바꿔야 한다.
  static const demoAdminCode = 'roomfit-admin';

  /// 이 인원 이하 그룹은 전체 합이 최대인 조합을 정확히 계산한다
  static const exactMaxGroupSize = 20;

  /// AI 요청 한 번에 넣을 쌍의 수. 무료 키는 분당 요청 수 제한(429)이 빡빡해서
  /// 요청 수를 줄이려고 크게 잡는다 (샘플 60명 ≈ 270쌍 → 2번 요청)
  static const aiPairsPerRequest = 150;

  /// AI 요청 한 번의 최대 대기 시간 (429 재시도 대기와 모델 여러 개를 시도하는 시간 포함)
  static const aiRequestTimeout = Duration(seconds: 180);

  /// 응답이 실패하거나 일부 쌍이 빠졌을 때 다시 요청하는 횟수 (첫 요청 포함)
  static const aiMaxAttempts = 3;

  /// 동시에 보낼 AI 요청 수 (무료 키 분당 한도 때문에 하나씩 보낸다)
  static const aiConcurrency = 1;

  /// 요청 하나에서 시도할 AI 모델 수 (모델이 많아 하나씩 다 시도하면 너무 오래 걸림)
  static const aiMaxModels = 3;

  // ---------------------------------------------------------------------------
  // 로그인
  // ---------------------------------------------------------------------------

  /// 관리자 코드 확인 후 Firestore 접근용으로 로그인 (이미 로그인돼 있으면 그대로 사용)
  static Future<void> signInAsTeacher(String code) async {
    if (code.trim() != demoAdminCode) {
      throw Exception('관리자 코드가 올바르지 않습니다.');
    }
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) {
      try {
        await auth.signInAnonymously();
      } catch (e) {
        throw Exception(friendlyError(e));
      }
    }
  }

  /// Firebase 오류를 관리자에게 보여줄 한국어 안내로 바꾼다
  static String friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'network-request-failed':
          return '인터넷에 연결되어 있지 않아요. Wi‑Fi나 모바일 데이터를 확인한 뒤 다시 시도해 주세요.';
        case 'operation-not-allowed':
        case 'admin-restricted-operation':
          return 'Firebase 콘솔에서 익명 로그인이 꺼져 있어요. Authentication → 로그인 방법에서 "익명"을 켜 주세요.';
        case 'too-many-requests':
          return '시도가 너무 많아요. 잠시 후 다시 시도해 주세요.';
      }
      return '로그인에 실패했어요. (${error.code})';
    }
    if (error is FirebaseException) {
      switch (error.code) {
        case 'unavailable':
        case 'deadline-exceeded':
          return '서버에 연결할 수 없어요. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';
        case 'permission-denied':
          return '데이터에 접근할 권한이 없어요. Firestore 보안 규칙을 확인해 주세요.';
      }
      return '요청을 처리하지 못했어요. (${error.code})';
    }
    if (error is TimeoutException) {
      return 'AI 응답이 너무 오래 걸려요. 잠시 후 다시 시도해 주세요.';
    }
    if (error is SocketException) {
      return '인터넷에 연결되어 있지 않아요. Wi‑Fi나 모바일 데이터를 확인한 뒤 다시 시도해 주세요.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  // ---------------------------------------------------------------------------
  // 데이터 불러오기
  // ---------------------------------------------------------------------------

  static Future<TeacherOverview> loadOverview() async {
    final usersSnap = await _db.collection('users').get();
    final matchedIds = (await _db.collection('matches').get()).docs
        .map((d) => d.id)
        .toSet();
    final settings = (await _db.collection('settings').doc('application').get())
        .data();
    final deadline = settings?['deadline'];

    final students = <String, TeacherStudent>{};
    for (final doc in usersSnap.docs) {
      final data = doc.data();
      try {
        final profile = Roommate.fromJson(data);
        if (profile.studentId.isEmpty || profile.name.isEmpty) continue;
        students[profile.studentId] = TeacherStudent(
          profile: profile,
          preference: data['matching_preference'] == MatchingPreference.auto
              ? MatchingPreference.auto
              : MatchingPreference.choose,
          priorities: _readPriorities(data['rank3_priorities']),
          uid: doc.id,
        );
      } catch (_) {
        // 학번 등 필드가 빠진 문서(예전 익명 사용자)는 건너뜀
      }
    }

    // 테스트 모드: 샘플 학생 60명도 배정 대상에 포함 (모두 '미신청'으로 취급)
    if (UserStorageService.useSeedData) {
      final raw = await rootBundle.loadString('assets/roommates.json');
      for (final e in jsonDecode(raw) as List<dynamic>) {
        final profile = Roommate.fromJson(Map<String, dynamic>.from(e as Map));
        students.putIfAbsent(
          profile.studentId,
          () => TeacherStudent(
            profile: profile,
            preference: MatchingPreference.choose,
          ),
        );
      }
    }

    final all = students.values.toList();
    // 이미 분석해 둔 GPS 체류 결과만 붙인다 (분석은 AI 매칭을 시작할 때 함)
    await DormStayService.applyCached(all.map((s) => s.profile));
    final unmatched = all.where((s) => !matchedIds.contains(s.id)).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return TeacherOverview(
      totalCount: all.length,
      matchedCount: all.length - unmatched.length,
      unmatched: unmatched,
      period: ApplicationPeriod(
        deadline: deadline is Timestamp ? deadline.toDate() : null,
      ),
    );
  }

  static List<String> _readPriorities(dynamic raw) {
    final list = (raw as List?)?.map((e) => e.toString()).toList();
    return (list == null || list.isEmpty)
        ? TeacherStudent.defaultPriorities
        : list;
  }

  // ---------------------------------------------------------------------------
  // 일괄 매칭
  // ---------------------------------------------------------------------------

  /// 그룹(동 · 흡연)별로 모든 쌍의 점수를 AI로 매기고, 그룹마다 점수 합이 최대인 조합을 만든다.
  /// 그룹에서 남은 학생은 같은 동의 다른 그룹에서 남은 학생과 한 번 더 짝지어 본다(이것도 AI 점수).
  /// 점수는 항상 AI가 매긴다. AI가 끝내 점수를 주지 못한 쌍이 있으면 예외를 던진다(앱이 임의로 계산하지 않음).
  static Future<TeacherMatchResult> generateMatches(
    List<TeacherStudent> students, {
    void Function(String message)? onProgress,
  }) async {
    final groups = <String, List<TeacherStudent>>{};
    for (final s in students) {
      groups.putIfAbsent(s.groupKey, () => []).add(s);
    }
    final keys = groups.keys.toList()..sort();

    // 0) 기숙사 체류: 학생이 입력하지 않고, 지난 학기 GPS 기록을 AI가 먼저 분석한다
    await DormStayService.analyzeAndApply(
      students.map((s) => s.profile),
      onProgress: onProgress,
    );

    // 1) 그룹 안의 모든 쌍을 AI로 채점
    final groupPairs = <List<TeacherStudent>>[
      for (final key in keys) ..._allPairsOf(groups[key]!),
    ];
    final scores = await _scorePairsWithAi(
      groupPairs,
      onProgress: (done, total) =>
          onProgress?.call('AI가 모든 항목을 비교해 궁합을 분석 중이에요 ($done/$total 묶음 완료)'),
    );
    onProgress?.call('점수 합이 가장 큰 조합을 계산 중...');

    final groupResults = <TeacherGroupResult>[];
    final leftovers = <TeacherStudent>[];

    for (final key in keys) {
      final members = groups[key]!;
      final pairing = _bestPairing(
        members.length,
        (i, j) => scores[_pairKey(members[i].id, members[j].id)]!.score,
      );
      final pairs = [
        for (final p in pairing.pairs)
          _toPair(members[p[0]], members[p[1]], scores),
      ]..sort((x, y) => y.score.compareTo(x.score));
      if (pairing.leftover != null) leftovers.add(members[pairing.leftover!]);
      groupResults.add(TeacherGroupResult(groupKey: key, pairs: pairs));
    }

    // 2) 남은 학생: 같은 동끼리는 흡연 여부가 달라도 짝지어 보고 경고를 붙인다
    final byDorm = <String, List<TeacherStudent>>{};
    for (final s in leftovers) {
      byDorm.putIfAbsent(s.profile.dorm, () => []).add(s);
    }
    final leftoverPairs = <List<TeacherStudent>>[
      for (final members in byDorm.values) ..._allPairsOf(members),
    ];
    if (leftoverPairs.isNotEmpty) {
      onProgress?.call('남은 학생끼리 궁합을 분석 중이에요...');
      scores.addAll(await _scorePairsWithAi(leftoverPairs));
    }

    final crossPairs = <TeacherPair>[];
    final finalLeftovers = <TeacherStudent>[];
    for (final members in byDorm.values) {
      if (members.length < 2) {
        finalLeftovers.addAll(members);
        continue;
      }
      final pairing = _bestPairing(
        members.length,
        (i, j) => scores[_pairKey(members[i].id, members[j].id)]!.score,
      );
      for (final p in pairing.pairs) {
        final a = members[p[0]];
        final b = members[p[1]];
        crossPairs.add(
          _toPair(
            a,
            b,
            scores,
            warning: a.profile.smoking != b.profile.smoking
                ? '흡연 여부가 서로 달라요. 같은 조건의 남은 학생이 없어 같은 동끼리 짝지었어요.'
                : null,
          ),
        );
      }
      if (pairing.leftover != null) {
        finalLeftovers.add(members[pairing.leftover!]);
      }
    }

    return TeacherMatchResult(
      groups: groupResults,
      crossGroupPairs: crossPairs,
      leftovers: finalLeftovers,
    );
  }

  static String _pairKey(String a, String b) =>
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  static List<List<TeacherStudent>> _allPairsOf(List<TeacherStudent> members) =>
      [
        for (var i = 0; i < members.length; i++)
          for (var j = i + 1; j < members.length; j++) [members[i], members[j]],
      ];

  static TeacherPair _toPair(
    TeacherStudent a,
    TeacherStudent b,
    Map<String, _PairScore> scores, {
    String? warning,
  }) {
    final s = scores[_pairKey(a.id, b.id)]!;
    return TeacherPair(
      a: a,
      b: b,
      score: s.score,
      patternScore: s.pattern,
      habitScore: s.habit,
      reason: s.reason,
      warning: warning,
    );
  }

  /// 쌍 목록을 aiPairsPerRequest개씩 묶어 AI에 채점을 요청한다.
  /// 묶음마다 실패하거나 빠진 쌍이 있으면 빠진 쌍만 다시 요청한다(최대 aiMaxAttempts번).
  /// 그래도 점수를 못 받은 쌍이 있으면 예외를 던진다.
  static Future<Map<String, _PairScore>> _scorePairsWithAi(
    List<List<TeacherStudent>> pairs, {
    void Function(int done, int total)? onProgress,
  }) async {
    final result = <String, _PairScore>{};
    if (pairs.isEmpty) return result;

    final batches = <List<List<TeacherStudent>>>[
      for (var i = 0; i < pairs.length; i += aiPairsPerRequest)
        pairs.sublist(i, (i + aiPairsPerRequest).clamp(0, pairs.length)),
    ];
    var done = 0;
    onProgress?.call(done, batches.length);

    Future<void> scoreBatch(List<List<TeacherStudent>> batch) async {
      var missing = batch;
      Object? lastError;
      for (
        var attempt = 1;
        attempt <= aiMaxAttempts && missing.isNotEmpty;
        attempt++
      ) {
        try {
          result.addAll(
            await _requestScores(missing).timeout(aiRequestTimeout),
          );
        } on AiRateLimitException {
          // 사용량 초과는 바로 다시 요청해도 또 거절되므로 재시도하지 않고 안내한다
          rethrow;
        } catch (e) {
          lastError = e;
        }
        missing = missing
            .where((p) => !result.containsKey(_pairKey(p[0].id, p[1].id)))
            .toList();
      }
      if (missing.isNotEmpty) {
        final reason = lastError == null
            ? 'AI가 ${missing.length}개 쌍의 점수를 주지 않았어요.'
            : friendlyError(lastError);
        throw Exception('AI 분석에 실패했어요. $reason 잠시 후 다시 시도해 주세요.');
      }
      done++;
      onProgress?.call(done, batches.length);
    }

    // 무료 API 사용량 제한을 고려해 aiConcurrency개씩 나눠서 동시에 요청
    for (var i = 0; i < batches.length; i += aiConcurrency) {
      await Future.wait(
        batches.skip(i).take(aiConcurrency).map(scoreBatch),
        eagerError: true,
      );
    }
    return result;
  }

  /// AI 요청 한 번: 주어진 쌍들의 점수를 받아온다 (받은 만큼만 돌려줌)
  static Future<Map<String, _PairScore>> _requestScores(
    List<List<TeacherStudent>> pairs,
  ) {
    final studentsById = <String, TeacherStudent>{
      for (final p in pairs) ...{p[0].id: p[0], p[1].id: p[1]},
    };
    final pairIds = [
      for (final p in pairs) [p[0].id, p[1].id],
    ];
    // 쌍마다 두 학생의 중요도 순위 가중치를 평균해서 함께 보낸다 (habitItems 순서)
    final pairsWithWeights = [
      for (final p in pairs)
        [
          p[0].id,
          p[1].id,
          AiMatchingService.pairWeights(
            p[0].priorities,
            p[1].priorities,
          ).map((w) => w == w.roundToDouble() ? w.toInt() : w).toList(),
        ],
    ];
    final itemOrder = AiMatchingService.habitItems.join(', ');
    final rankWeightText = [
      for (var i = 0; i < AiMatchingService.rankWeights.length; i++)
        '${i + 1}순위 ${AiMatchingService.rankWeights[i]}%',
    ].join(', ');

    final prompt =
        '''
기숙사 룸메이트 배정 평가관으로서 '평가할 쌍'의 각 쌍이 한 방을 쓸 때의 생활 만족도를 평가하라.
학생 정보의 모든 항목을 빠짐없이 비교해야 한다.

[pattern_score: 생활패턴 40~100]
- 취침 시간(sleep)과 기상 시간(wake)의 차이. 자정을 넘긴 취침은 전날 밤의 연장으로 본다(23:30과 00:30은 1시간 차이)
- 요일별 첫 수업 시간(first_class): 같은 요일에 한 명만 일찍 일어나야 하면 상대의 수면을 방해할 수 있다. 요일마다 비교한다
- 기숙사 체류(stay, stay_pattern): 지난 학기 GPS 지오펜싱 기록을 AI가 분석한 08~24시 기숙사 체류 수준(비율)과 패턴. 체류 비율이 비슷할수록 좋다. 한쪽이라도 'GPS 데이터 없음'이면 이 항목은 비교하지 않는다

[habit_score: 생활습관 40~100]
- 음주 빈도(drink_per_week), 청소 빈도(clean_per_week): 주당 횟수 차이
- 방 안 식사(eat_in_room), 방 안 통화(call_in_room): O/X/상관없음. '상관없음'은 감점하지 않는다
- 잠귀 예민(light_sleeper)과 코골이(snoring): 한 명이 잠귀 예민 O이고 상대가 코골이 O이면 크게 감점
- 위 6항목을 각각 40~100점으로 매긴 뒤, 쌍에 주어진 가중치(weights, %)로 가중평균한 값이 habit_score다
- weights는 [$itemOrder] 순서이며 합은 100이다. 각 학생의 priorities(중요도 순서)를 $rankWeightText로 바꾼 뒤 두 학생의 값을 평균한 것이다

[score] pattern_score × 0.7 + habit_score × 0.3 (소수점 1자리)
[reason] 가장 잘 맞는 점과 가장 주의할 점을 담은 한국어 1~2문장

학생 정보: ${jsonEncode(studentsById.values.map((s) => s.toAiJson()).toList())}

평가할 쌍 [id1, id2, weights] (총 ${pairIds.length}개, 하나도 빠짐없이 출력): ${jsonEncode(pairsWithWeights)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"a":"id1","b":"id2","pattern_score":90.0,"habit_score":80.0,"score":87.0,"reason":"1~2문장"}]
''';

    final wanted = {for (final p in pairIds) _pairKey(p[0], p[1])};
    return AiMatchingService.generateJson(
      prompt,
      (json) {
        final scores = <String, _PairScore>{};
        for (final item in json as List<dynamic>) {
          final a = item['a']?.toString();
          final b = item['b']?.toString();
          if (a == null || b == null) continue;
          final key = _pairKey(a, b);
          if (!wanted.contains(key)) continue;

          final pattern = item['pattern_score'];
          final habit = item['habit_score'];
          if (pattern is! num || habit is! num) continue;
          final p = pattern.toDouble().clamp(40.0, 100.0);
          final h = habit.toDouble().clamp(40.0, 100.0);
          // 총점은 AI가 매긴 두 점수를 70:30으로 합쳐 맞춘다 (AI의 덧셈 실수 방지)
          final t = double.parse((p * 0.7 + h * 0.3).toStringAsFixed(1));
          scores[key] = _PairScore(t, p, h, item['reason']?.toString() ?? '');
        }
        if (scores.isEmpty) {
          throw Exception('AI 응답에서 점수를 읽지 못했어요.');
        }
        return scores;
      },
      timeout: const Duration(seconds: 60),
      maxModels: aiMaxModels,
    );
  }

  // ---------------------------------------------------------------------------
  // 조합 최적화: 점수 합이 최대가 되도록 짝짓기 (홀수면 1명 남김)
  // ---------------------------------------------------------------------------

  static _Pairing _bestPairing(int n, double Function(int i, int j) weight) {
    if (n < 2) return _Pairing([], n == 1 ? 0 : null);

    // 점수는 한 번만 계산해 둔다
    final w = List.generate(
      n,
      (i) => List.generate(n, (j) => i == j ? 0.0 : weight(i, j)),
    );

    return n <= exactMaxGroupSize ? _exactPairing(n, w) : _greedyPairing(n, w);
  }

  /// 비트마스크 DP: 아직 짝이 없는 가장 낮은 번호의 학생을 누구와 짝지을지 모두 시도
  static _Pairing _exactPairing(int n, List<List<double>> w) {
    final odd = n.isOdd;
    final full = (1 << n) - 1;
    final size = 1 << (n + 1); // [mask][skipUsed]
    final memo = Float64List(size)..fillRange(0, size, double.nan);
    final choice = Int32List(size);

    double solve(int mask, int skip) {
      if (mask == full) {
        return (odd && skip == 0) ? double.negativeInfinity : 0;
      }
      final idx = (mask << 1) | skip;
      final cached = memo[idx];
      if (!cached.isNaN) return cached;

      var i = 0;
      while ((mask >> i) & 1 == 1) {
        i++;
      }

      var best = double.negativeInfinity;
      var bestJ = -2;
      for (var j = i + 1; j < n; j++) {
        if ((mask >> j) & 1 == 1) continue;
        final v = w[i][j] + solve(mask | (1 << i) | (1 << j), skip);
        if (v > best) {
          best = v;
          bestJ = j;
        }
      }
      if (odd && skip == 0) {
        final v = solve(mask | (1 << i), 1); // i를 남는 학생으로
        if (v > best) {
          best = v;
          bestJ = -1;
        }
      }
      memo[idx] = best;
      choice[idx] = bestJ;
      return best;
    }

    solve(0, 0);

    final pairs = <List<int>>[];
    int? leftover;
    var mask = 0;
    var skip = 0;
    while (mask != full) {
      var i = 0;
      while ((mask >> i) & 1 == 1) {
        i++;
      }
      final j = choice[(mask << 1) | skip];
      if (j == -1) {
        leftover = i;
        mask |= 1 << i;
        skip = 1;
      } else {
        pairs.add([i, j]);
        mask |= (1 << i) | (1 << j);
      }
    }
    return _Pairing(pairs, leftover);
  }

  /// 큰 그룹용: 점수 높은 쌍부터 짝지은 뒤, 두 쌍의 짝을 바꿔 합이 커지면 교체를 반복
  static _Pairing _greedyPairing(int n, List<List<double>> w) {
    final edges = <List<int>>[
      for (var i = 0; i < n; i++)
        for (var j = i + 1; j < n; j++) [i, j],
    ]..sort((x, y) => w[y[0]][y[1]].compareTo(w[x[0]][x[1]]));

    final used = List.filled(n, false);
    final pairs = <List<int>>[];
    for (final e in edges) {
      if (used[e[0]] || used[e[1]]) continue;
      used[e[0]] = used[e[1]] = true;
      pairs.add(e);
    }

    // 홀수일 때 남은 학생 (교체 대상에 포함)
    var leftover = used.indexOf(false);

    var improved = true;
    var rounds = 0;
    while (improved && rounds < 50) {
      improved = false;
      rounds++;
      // 남은 학생을 어떤 쌍의 한 명과 바꾸면 합이 커지는지
      if (leftover != -1) {
        for (var x = 0; x < pairs.length; x++) {
          final a = pairs[x][0], b = pairs[x][1];
          if (w[leftover][b] > w[a][b] + 1e-9) {
            pairs[x] = [leftover, b];
            leftover = a;
            improved = true;
          } else if (w[a][leftover] > w[a][b] + 1e-9) {
            pairs[x] = [a, leftover];
            leftover = b;
            improved = true;
          }
        }
      }
      for (var x = 0; x < pairs.length; x++) {
        for (var y = x + 1; y < pairs.length; y++) {
          final a = pairs[x][0], b = pairs[x][1];
          final c = pairs[y][0], d = pairs[y][1];
          final now = w[a][b] + w[c][d];
          if (w[a][c] + w[b][d] > now + 1e-9) {
            pairs[x] = [a, c];
            pairs[y] = [b, d];
            improved = true;
          } else if (w[a][d] + w[b][c] > now + 1e-9) {
            pairs[x] = [a, d];
            pairs[y] = [b, c];
            improved = true;
          }
        }
      }
    }

    return _Pairing(pairs, leftover == -1 ? null : leftover);
  }

  // ---------------------------------------------------------------------------
  // 확정 저장
  // ---------------------------------------------------------------------------

  /// 선택된 쌍을 matches에 저장하고, 두 사람의 다른 신청을 정리하고, 쪽지로 알린다.
  /// 그 사이 학생이 직접 확정한 경우 등 이미 확정된 사람이 있는 쌍은 건너뛴다.
  static Future<TeacherConfirmSummary> confirmPairs(
    List<TeacherPair> pairs,
  ) async {
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;
    var saved = 0;
    final skipped = <String>[];

    for (final pair in pairs.where((p) => p.selected)) {
      final a = pair.a;
      final b = pair.b;
      final refA = _db.collection('matches').doc(a.id);
      final refB = _db.collection('matches').doc(b.id);

      final ok = await _db.runTransaction<bool>((tx) async {
        final docA = await tx.get(refA);
        final docB = await tx.get(refB);
        if (docA.exists || docB.exists) return false;

        final now = FieldValue.serverTimestamp();
        Map<String, dynamic> doc(TeacherStudent me, TeacherStudent partner) => {
          'studentId': me.id,
          'name': me.name,
          'uid': me.uid,
          'partnerId': partner.id,
          'partnerName': partner.name,
          'partnerUid': partner.uid,
          'confirmedBy': 'TEACHER',
          'teacherUid': teacherUid,
          'source': 'teacher_ai',
          'score': pair.score,
          'patternScore': pair.patternScore,
          'habitScore': pair.habitScore,
          'reason': pair.reason,
          'confirmedAt': now,
        };
        tx.set(refA, doc(a, b));
        tx.set(refB, doc(b, a));
        return true;
      });

      if (!ok) {
        skipped.add('${a.name} · ${b.name}');
        continue;
      }
      saved++;

      // 확정은 끝났으므로 아래 정리/알림이 실패해도 확정 자체는 유지한다
      try {
        await UserStorageService.closeOtherRequests(a.id, b.id);
      } catch (_) {}
      try {
        await _sendAssignmentNotice(pair, teacherUid);
      } catch (_) {}
    }

    return TeacherConfirmSummary(saved: saved, skipped: skipped);
  }

  static Future<void> _sendAssignmentNotice(
    TeacherPair pair,
    String? teacherUid,
  ) async {
    final chatRef = _db
        .collection('chats')
        .doc(UserStorageService.chatPairKey(pair.a.id, pair.b.id));
    final text =
        '🏠 기숙사에서 AI 매칭으로 ${pair.a.name}님과 ${pair.b.name}님을 룸메이트로 배정했습니다. '
        '(궁합 점수 ${pair.score.toStringAsFixed(1)}점) ${pair.reason}';

    await chatRef.set({
      'members': [pair.a.id, pair.b.id],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await chatRef.collection('messages').add({
      'senderId': ChatMessage.systemSender,
      'senderName': ChatMessage.systemSender,
      'senderUid': teacherUid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 테스트 모드용: 샘플 학생의 배정 기록(matches)을 지워 다시 시연할 수 있게 한다
  static Future<int> clearSampleMatches() async {
    final snap = await _db.collection('matches').get();
    final batch = _db.batch();
    var count = 0;
    for (final doc in snap.docs) {
      if (Roommate.isSampleId(doc.id)) {
        batch.delete(doc.reference);
        count++;
      }
    }
    if (count > 0) await batch.commit();
    return count;
  }
}

class _PairScore {
  final double score;
  final double pattern;
  final double habit;
  final String reason;

  const _PairScore(this.score, this.pattern, this.habit, this.reason);
}

class _Pairing {
  final List<List<int>> pairs; // [i, j] 인덱스 쌍
  final int? leftover; // 홀수일 때 남는 학생 인덱스

  _Pairing(this.pairs, this.leftover);
}
