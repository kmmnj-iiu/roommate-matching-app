import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import '../student/ai_matching_service.dart';
import '../student/roommate.dart';
import '../student/user_storage_service.dart';

/// 선생님 화면에서 다루는 학생 한 명 (프로필 + 매칭 방식)
class TeacherStudent {
  final Roommate profile;
  final String preference; // MatchingPreference.choose / auto
  final String? uid; // users 문서 id (샘플 학생은 null)

  TeacherStudent({required this.profile, required this.preference, this.uid});

  String get id => profile.studentId;
  String get name => profile.name;
  bool get wantsAuto => preference == MatchingPreference.auto;

  /// 같은 방 배정이 가능한 그룹 (동 + 흡연 여부)
  String get groupKey =>
      '${profile.dorm} · ${profile.smoking == 'O' ? '흡연' : '비흡연'}';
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
  final double score; // 40~100
  final String reason;
  final bool byAi; // AI 점수인지 (false면 기본 점수 계산)
  final String? warning; // 흡연 여부가 다른 쌍 등 주의사항
  bool selected = true; // 확정할 쌍으로 선택됐는지 (화면에서 해제 가능)

  TeacherPair({
    required this.a,
    required this.b,
    required this.score,
    required this.reason,
    required this.byAi,
    this.warning,
  });
}

/// 그룹 하나의 매칭 결과
class TeacherGroupResult {
  final String groupKey;
  final List<TeacherPair> pairs;
  final bool usedAi;
  final String? aiError; // AI 실패로 기본 점수를 쓴 경우 그 이유

  TeacherGroupResult({
    required this.groupKey,
    required this.pairs,
    required this.usedAi,
    this.aiError,
  });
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

  /// 이 인원 이하 그룹은 AI가 모든 쌍의 점수를 매긴다 (14명 = 91쌍)
  static const aiMaxGroupSize = 14;

  /// 이 인원 이하 그룹은 전체 합이 최대인 조합을 정확히 계산한다
  static const exactMaxGroupSize = 20;

  /// 그룹 하나의 AI 점수 요청에 쓸 최대 시간 (넘으면 기본 점수로 계산)
  static const aiGroupTimeout = Duration(seconds: 45);

  /// 동시에 보낼 AI 요청 수
  static const aiConcurrency = 4;

  /// 그룹 하나에서 시도할 AI 모델 수 (모델이 많아 하나씩 다 시도하면 너무 오래 걸림)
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
          uid: doc.id,
        );
      } catch (_) {
        // 학번 등 필드가 빠진 문서(예전 익명 사용자)는 건너뜀
      }
    }

    // 테스트 모드: 샘플 학생 75명도 배정 대상에 포함 (모두 '미신청'으로 취급)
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

  // ---------------------------------------------------------------------------
  // 일괄 매칭
  // ---------------------------------------------------------------------------

  /// 그룹(동 · 흡연)별로 점수를 매기고, 그룹마다 점수 합이 최대인 조합을 만든다.
  /// 그룹에서 남은 학생은 같은 동의 다른 그룹에서 남은 학생과 한 번 더 짝지어 본다.
  static Future<TeacherMatchResult> generateMatches(
    List<TeacherStudent> students, {
    void Function(String message)? onProgress,
  }) async {
    final groups = <String, List<TeacherStudent>>{};
    for (final s in students) {
      groups.putIfAbsent(s.groupKey, () => []).add(s);
    }
    final keys = groups.keys.toList()..sort();

    // 1) 쌍별 점수: 작은 그룹은 AI(여러 그룹 동시 요청, 그룹당 시간 제한),
    //    실패·시간 초과·큰 그룹은 기본 점수
    final aiScoresByGroup = <String, Map<String, _PairScore>>{};
    final aiErrorByGroup = <String, String>{};
    final aiTargets = keys.where((k) {
      final n = groups[k]!.length;
      if (n > aiMaxGroupSize) {
        aiErrorByGroup[k] = '인원이 많아($aiMaxGroupSize명 초과) 기본 점수로 계산했어요.';
      }
      return n >= 2 && n <= aiMaxGroupSize;
    }).toList();

    var done = 0;
    void report() => onProgress?.call(
      'AI가 그룹별 궁합을 분석 중이에요 ($done/${aiTargets.length} 그룹 완료)',
    );
    report();

    Future<void> scoreGroup(String key) async {
      try {
        aiScoresByGroup[key] = await _scorePairsWithAi(groups[key]!)
            .timeout(aiGroupTimeout);
      } on TimeoutException {
        aiErrorByGroup[key] =
            'AI 응답이 ${aiGroupTimeout.inSeconds}초 안에 오지 않아 기본 점수로 계산했어요.';
      } catch (e) {
        aiErrorByGroup[key] =
            'AI 분석에 실패해 기본 점수로 계산했어요. (${e.toString().replaceFirst('Exception: ', '')})';
      }
      done++;
      report();
    }

    // 무료 API 사용량 제한을 고려해 aiConcurrency개씩 나눠서 동시에 요청
    for (var i = 0; i < aiTargets.length; i += aiConcurrency) {
      await Future.wait(aiTargets.skip(i).take(aiConcurrency).map(scoreGroup));
    }
    onProgress?.call('최적 조합 계산 중...');

    final groupResults = <TeacherGroupResult>[];
    final leftovers = <TeacherStudent>[];

    for (final key in keys) {
      final members = groups[key]!;

      if (members.length < 2) {
        leftovers.addAll(members);
        groupResults.add(
          TeacherGroupResult(groupKey: key, pairs: [], usedAi: false),
        );
        continue;
      }

      final aiScores = aiScoresByGroup[key] ?? const <String, _PairScore>{};
      final aiError = aiErrorByGroup[key];

      _PairScore scoreOf(int i, int j) {
        final ai = aiScores[_pairKey(members[i].id, members[j].id)];
        return ai ?? _localScore(members[i].profile, members[j].profile);
      }

      // 2) 점수 합이 최대인 조합
      final pairing = _bestPairing(
        members.length,
        (i, j) => scoreOf(i, j).score,
      );

      final pairs = <TeacherPair>[];
      for (final p in pairing.pairs) {
        final s = scoreOf(p[0], p[1]);
        pairs.add(
          TeacherPair(
            a: members[p[0]],
            b: members[p[1]],
            score: s.score,
            reason: s.reason,
            byAi: s.byAi,
          ),
        );
      }
      pairs.sort((x, y) => y.score.compareTo(x.score));
      if (pairing.leftover != null) leftovers.add(members[pairing.leftover!]);

      groupResults.add(
        TeacherGroupResult(
          groupKey: key,
          pairs: pairs,
          usedAi: aiScores.isNotEmpty,
          aiError: aiScores.isEmpty ? aiError : null,
        ),
      );
    }

    // 3) 남은 학생: 같은 동끼리는 흡연 여부가 달라도 짝지어 보고 경고를 붙인다
    final crossPairs = <TeacherPair>[];
    final finalLeftovers = <TeacherStudent>[];
    final byDorm = <String, List<TeacherStudent>>{};
    for (final s in leftovers) {
      byDorm.putIfAbsent(s.profile.dorm, () => []).add(s);
    }
    for (final members in byDorm.values) {
      if (members.length < 2) {
        finalLeftovers.addAll(members);
        continue;
      }
      final pairing = _bestPairing(
        members.length,
        (i, j) => _localScore(members[i].profile, members[j].profile).score,
      );
      for (final p in pairing.pairs) {
        final a = members[p[0]];
        final b = members[p[1]];
        final s = _localScore(a.profile, b.profile);
        crossPairs.add(
          TeacherPair(
            a: a,
            b: b,
            score: s.score,
            reason: s.reason,
            byAi: false,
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

  /// AI에게 그룹 안의 모든 쌍의 점수를 한 번에 요청한다
  static Future<Map<String, _PairScore>> _scorePairsWithAi(
    List<TeacherStudent> members,
  ) async {
    final n = members.length;
    final expected = n * (n - 1) ~/ 2;
    final studentsJson = members
        .map(
          (s) => {
            'id': s.id,
            'sleep': s.profile.sleep,
            'wake': s.profile.wake,
            'first_class': s.profile.firstClass,
            'stay': s.profile.stayInDorm,
            'drink': s.profile.drinkingPerWeek,
            'clean': s.profile.cleaningPerWeek,
            'eat': s.profile.eatInRoom,
            'call': s.profile.callInRoom,
            'light_sleeper': s.profile.lightSleeper,
            'snoring': s.profile.snoring,
          },
        )
        .toList();

    final prompt =
        '''
기숙사 룸메이트 배정 평가관으로서 아래 학생 $n명의 가능한 모든 2인 조합(쌍)에 대해 같은 방을 쓸 때의 생활 만족도 점수를 산출하라.
- 기준: 생활패턴(취침, 기상, 첫수업, 체류) 70% + 생활습관(음주, 청소, 방 안 식사, 방 안 통화, 잠귀예민, 코골이) 30%
- '상관없음'은 감점 없음. 한 명이 잠귀예민 O이고 상대가 코골이 O이면 크게 감점
- score: 40~100 (소수점 1자리)
- reason: 두 사람이 잘 맞는 점 또는 주의할 점을 담은 한국어 1문장
- 쌍은 정확히 $expected개이며 빠짐없이 출력. a, b에는 학생 id를 그대로 사용

학생: ${jsonEncode(studentsJson)}

다른 설명 없이 순수 JSON 배열만 출력:
[{"a":"id1","b":"id2","score":88.5,"reason":"한 문장"}]
''';

    final ids = members.map((s) => s.id).toSet();
    return AiMatchingService.generateJson(
      prompt,
      (json) {
        final result = <String, _PairScore>{};
        for (final item in json as List<dynamic>) {
          final a = item['a']?.toString();
          final b = item['b']?.toString();
          final score = item['score'];
          if (a == null || b == null || a == b || score is! num) continue;
          if (!ids.contains(a) || !ids.contains(b)) continue;
          result[_pairKey(a, b)] = _PairScore(
            score.toDouble().clamp(40.0, 100.0),
            item['reason']?.toString() ?? '',
            true,
          );
        }
        // 절반도 못 받았으면 이 모델의 응답은 쓰지 않고 다음 모델로 넘어감
        if (result.length < expected / 2) {
          throw Exception('AI 응답에 쌍이 부족합니다 (${result.length}/$expected)');
        }
        return result;
      },
      timeout: const Duration(seconds: 20),
      maxModels: aiMaxModels,
    );
  }

  // ---------------------------------------------------------------------------
  // 기본 점수 (AI를 못 쓸 때) — AI 프롬프트와 같은 기준: 패턴 70% + 습관 30%
  // ---------------------------------------------------------------------------

  static int _minutes(String hhmm, {required bool isSleep}) {
    try {
      final p = hhmm.split(':');
      var h = int.parse(p[0]);
      // 취침은 새벽(12시 이전)을 전날 밤의 연장으로 본다 (23:30과 00:30은 1시간 차이)
      if (isSleep && h < 12) h += 24;
      return h * 60 + int.parse(p[1]);
    } catch (_) {
      return isSleep ? 24 * 60 : 8 * 60;
    }
  }

  static _PairScore _localScore(Roommate a, Roommate b) {
    final sleepDiff =
        (_minutes(a.sleep, isSleep: true) - _minutes(b.sleep, isSleep: true))
            .abs();
    final wakeDiff =
        (_minutes(a.wake, isSleep: false) - _minutes(b.wake, isSleep: false))
            .abs();
    double timeScore(int diff) => (100 - diff / 3).clamp(40, 100).toDouble();

    const stays = ['거의 없음', '중간', '많음'];
    final stayGap = (stays.indexOf(a.stayInDorm) - stays.indexOf(b.stayInDorm))
        .abs()
        .clamp(0, 2);
    final stayScore = 100.0 - stayGap * 25;

    final pattern =
        (timeScore(sleepDiff) + timeScore(wakeDiff) + stayScore) / 3;

    double countScore(int diff) => (100 - diff * 15).clamp(40, 100).toDouble();
    double roomOption(String x, String y) =>
        (x == y || x == '상관없음' || y == '상관없음') ? 100 : 50;
    final noiseClash =
        (a.lightSleeper == 'O' && b.snoring == 'O') ||
        (b.lightSleeper == 'O' && a.snoring == 'O');

    final habit =
        (countScore((a.drinkingPerWeek - b.drinkingPerWeek).abs()) +
            countScore((a.cleaningPerWeek - b.cleaningPerWeek).abs()) +
            roomOption(a.eatInRoom, b.eatInRoom) +
            roomOption(a.callInRoom, b.callInRoom) +
            (noiseClash ? 40 : 100)) /
        5;

    final total = (pattern * 0.7 + habit * 0.3).clamp(40.0, 100.0);

    final notes = <String>['취침 차이 $sleepDiff분, 기상 차이 $wakeDiff분'];
    if (noiseClash) notes.add('잠귀 예민·코골이 조합은 미리 조율이 필요해요');
    if (stayGap == 2) notes.add('기숙사 체류 시간 차이가 커요');
    if (roomOption(a.eatInRoom, b.eatInRoom) < 100) {
      notes.add('방 안 식사 선호가 달라요');
    }

    return _PairScore(
      double.parse(total.toStringAsFixed(1)),
      '${notes.join(' · ')}.',
      false,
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
      if (doc.id.startsWith(Roommate.seedIdPrefix)) {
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
  final String reason;
  final bool byAi;

  const _PairScore(this.score, this.reason, this.byAi);
}

class _Pairing {
  final List<List<int>> pairs; // [i, j] 인덱스 쌍
  final int? leftover; // 홀수일 때 남는 학생 인덱스

  _Pairing(this.pairs, this.leftover);
}
