import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:dorm_mate/models/roommate.dart';
import 'package:dorm_mate/models/student_models.dart';
import 'package:dorm_mate/services/dorm_stay_service.dart';
import 'package:dorm_mate/services/error_messages.dart' as messages;
import 'package:dorm_mate/services/firestore_refs.dart';
import 'package:dorm_mate/services/max_weight_matching.dart';
import 'package:dorm_mate/services/teacher_pair_scoring.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/models/teacher_models.dart';

/// 선생님(생활관 관리자) 쪽 데이터 접근 + AI 일괄 매칭
///
/// 흐름: loadOverview() → generateMatches() → (화면에서 선택) → confirmPairs()
class TeacherMatchingService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// 데모용 관리자 코드. 실제 서비스라면 관리자 계정 인증으로 바꿔야 한다.
  static const demoAdminCode = '1234';

  // ---------------------------------------------------------------------------
  // 로그인
  // ---------------------------------------------------------------------------

  /// 관리자 코드 확인 후 Firestore 접근용 관리자 세션(익명 로그인)으로 들어간다.
  /// 같은 기기에 학생 계정이 로그인돼 있으면 로그아웃시킨다
  /// (학생 계정으로 배정이 기록되거나, 관리자 작업이 학생 이름으로 남지 않게).
  static Future<void> signInAsTeacher(String code) async {
    if (code.trim() != demoAdminCode) {
      throw Exception('관리자 코드가 틀렸어요.');
    }
    final auth = FirebaseAuth.instance;
    try {
      final user = auth.currentUser;
      if (user != null && !user.isAnonymous) {
        await auth.signOut();
      }
      if (auth.currentUser == null) {
        await auth.signInAnonymously();
      }
    } catch (e) {
      throw Exception(messages.loginErrorMessage(e, anonymous: true));
    }
  }

  /// 관리자 로그아웃 (익명 세션 종료)
  static Future<void> signOutTeacher() => FirebaseAuth.instance.signOut();

  // ---------------------------------------------------------------------------
  // 데이터 불러오기
  // ---------------------------------------------------------------------------

  static Future<TeacherOverview> loadOverview() async {
    final usersSnap = await FirestoreRefs.users.get();
    final matchedIds = (await FirestoreRefs.matches.get()).docs
        .map((d) => d.id)
        .toSet();
    final settings = (await FirestoreRefs.applicationSettings.get()).data();
    final deadline = settings?['deadline'];

    final students = <String, TeacherStudent>{};
    for (final doc in usersSnap.docs) {
      final data = doc.data();
      try {
        final profile = Roommate.fromJson(data);
        if (profile.studentId.isEmpty || profile.name.isEmpty) continue;
        students[profile.studentId] = TeacherStudent(
          profile: profile,
          preference: MatchingPreference.normalize(data['matching_preference']),
          priorities: _readPriorities(data['rank3_priorities']),
          uid: doc.id,
        );
      } catch (_) {
        // 학번 등 필드가 빠진 문서(예전 익명 사용자)는 건너뜀
      }
    }

    final raw = students.values.toList();
    // 이미 분석해 둔 GPS 체류 결과만 붙인다 (분석은 AI 매칭을 시작할 때 함)
    final profiles = await DormStayService.withCachedStay([
      for (final s in raw) s.profile,
    ]);
    final all = [
      for (var i = 0; i < raw.length; i++) raw[i].withProfile(profiles[i]),
    ];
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
    // 0) 기숙사 체류: 학생이 입력하지 않고, 지난 학기 GPS 기록을 AI가 먼저 분석한다
    final analyzed = await DormStayService.analyze([
      for (final s in students) s.profile,
    ], onProgress: onProgress);
    final withStay = [
      for (var i = 0; i < students.length; i++)
        students[i].withProfile(analyzed[i]),
    ];

    final groups = <String, List<TeacherStudent>>{};
    for (final s in withStay) {
      groups.putIfAbsent(s.groupKey, () => []).add(s);
    }
    final keys = groups.keys.toList()..sort();

    // 1) 그룹 안의 모든 쌍을 AI로 채점
    final groupPairs = <List<TeacherStudent>>[
      for (final key in keys) ..._allPairsOf(groups[key]!),
    ];
    final scores = await TeacherPairScoring.scorePairs(
      groupPairs,
      onProgress: (done, total) =>
          onProgress?.call('AI 궁합 분석 중 ($done/$total)'),
    );
    onProgress?.call('최적 조합 계산 중...');

    final groupResults = <TeacherGroupResult>[];
    final leftovers = <TeacherStudent>[];

    for (final key in keys) {
      final members = groups[key]!;
      final pairing = await _bestPairing(
        members.length,
        (i, j) =>
            scores[TeacherPairScoring.pairKey(members[i].id, members[j].id)]!
                .score,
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
      onProgress?.call('남은 학생 분석 중...');
      scores.addAll(await TeacherPairScoring.scorePairs(leftoverPairs));
    }

    final crossPairs = <TeacherPair>[];
    final finalLeftovers = <TeacherStudent>[];
    for (final members in byDorm.values) {
      if (members.length < 2) {
        finalLeftovers.addAll(members);
        continue;
      }
      final pairing = await _bestPairing(
        members.length,
        (i, j) =>
            scores[TeacherPairScoring.pairKey(members[i].id, members[j].id)]!
                .score,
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
                ? '흡연 여부가 서로 달라요.'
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

  static List<List<TeacherStudent>> _allPairsOf(List<TeacherStudent> members) =>
      [
        for (var i = 0; i < members.length; i++)
          for (var j = i + 1; j < members.length; j++) [members[i], members[j]],
      ];

  static TeacherPair _toPair(
    TeacherStudent a,
    TeacherStudent b,
    Map<String, PairScore> scores, {
    String? warning,
  }) {
    final s = scores[TeacherPairScoring.pairKey(a.id, b.id)]!;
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

  // ---------------------------------------------------------------------------
  // 조합 최적화: 점수 합이 최대가 되도록 짝짓기 (홀수면 1명 남김)
  // ---------------------------------------------------------------------------

  /// 그룹 안에서 AI 점수 합이 최대인 짝짓기를 인원 수와 상관없이 정확히 구한다
  /// (최대 가중치 매칭, Blossom 알고리즘 — max_weight_matching.dart).
  /// 계산은 화면이 멈추지 않도록 별도 isolate에서 한다.
  static Future<_Pairing> _bestPairing(
    int n,
    double Function(int i, int j) weight,
  ) async {
    if (n < 2) return _Pairing([], n == 1 ? 0 : null);
    final w = List.generate(
      n,
      (i) => List.generate(n, (j) => i == j ? 0.0 : weight(i, j)),
    );
    final result = await compute(bestPairingOfCompleteGraph, w);
    return _Pairing([
      for (final p in result['pairs'] as List) List<int>.from(p as List),
    ], result['leftover'] as int?);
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
      final refA = FirestoreRefs.matches.doc(a.id);
      final refB = FirestoreRefs.matches.doc(b.id);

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
    final text = '🏠 기숙사에서 룸메이트로 배정했어요.';

    await UserStorageService.addChatMessage(
      idA: pair.a.id,
      idB: pair.b.id,
      senderId: ChatMessage.systemSender,
      senderName: ChatMessage.systemSender,
      senderUid: teacherUid,
      text: text,
    );
  }
}

class _Pairing {
  final List<List<int>> pairs; // [i, j] 인덱스 쌍
  final int? leftover; // 홀수일 때 남는 학생 인덱스

  _Pairing(this.pairs, this.leftover);
}
