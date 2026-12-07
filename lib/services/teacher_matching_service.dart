// 비동기 도구를 가져온다
import 'dart:async';

// Firestore를 쓰기 위해 가져온다
import 'package:cloud_firestore/cloud_firestore.dart';
// 익명 로그인을 위해 가져온다
import 'package:firebase_auth/firebase_auth.dart';
// compute(별도 isolate 실행)를 위해 가져온다
import 'package:flutter/foundation.dart';

// Roommate 모델을 가져온다
import 'package:dorm_mate/models/roommate.dart';
// 매칭 방식, 신청 기간, ChatMessage를 가져온다
import 'package:dorm_mate/models/student_models.dart';
// GPS 체류 분석 서비스를 가져온다
import 'package:dorm_mate/services/dorm_stay_service.dart';
// 오류 문구 함수를 messages라는 이름으로 가져온다
import 'package:dorm_mate/services/error_messages.dart' as messages;
// Firestore 경로 모음을 가져온다
import 'package:dorm_mate/services/firestore_refs.dart';
// Blossom 최대 가중치 매칭을 가져온다
import 'package:dorm_mate/services/max_weight_matching.dart';
// AI 쌍 점수 요청을 가져온다
import 'package:dorm_mate/services/teacher_pair_scoring.dart';
// 다른 신청 닫기·쪽지 저장을 위해 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 선생님용 모델을 가져온다
import 'package:dorm_mate/models/teacher_models.dart';

/// 선생님(생활관 관리자) 쪽 데이터 접근 + AI 일괄 매칭
///
/// 흐름: loadOverview() → generateMatches() → (화면에서 선택) → confirmPairs()
class TeacherMatchingService {
  // Firestore 인스턴스 (트랜잭션용)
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
    // 코드가 틀리면
    if (code.trim() != demoAdminCode) {
      // 안내 예외
      throw Exception('관리자 코드가 틀렸어요.');
    }
    // Firebase 로그인 인스턴스
    final auth = FirebaseAuth.instance;
    // 시도
    try {
      // 지금 로그인한 사용자
      final user = auth.currentUser;
      // 학생 계정이면
      if (user != null && !user.isAnonymous) {
        // 로그아웃
        await auth.signOut();
      }
      // 로그인 안 된 상태면
      if (auth.currentUser == null) {
        // 익명 로그인
        await auth.signInAnonymously();
      }
      // 실패하면
    } catch (e) {
      // 로그인 오류 문구로 예외
      throw Exception(messages.loginErrorMessage(e, anonymous: true));
    }
  }

  /// 관리자 로그아웃 (익명 세션 종료)
  static Future<void> signOutTeacher() => FirebaseAuth.instance.signOut();

  // ---------------------------------------------------------------------------
  // 데이터 불러오기
  // ---------------------------------------------------------------------------

  // 대시보드 현황 불러오기
  static Future<TeacherOverview> loadOverview() async {
    // users 전체
    final usersSnap = await FirestoreRefs.users.get();
    // 확정된 학번들 (matches 문서 id)
    final matchedIds = (await FirestoreRefs.matches.get()).docs
        // 문서 id
        .map((d) => d.id)
        // 집합으로
        .toSet();
    // 신청 기간 설정
    final settings = (await FirestoreRefs.applicationSettings.get()).data();
    // 마감일 값
    final deadline = settings?['deadline'];

    // 학번 → 학생 (같은 학번은 나중 것으로)
    final students = <String, TeacherStudent>{};
    // 문서마다
    for (final doc in usersSnap.docs) {
      // 문서 내용
      final data = doc.data();
      // 프로필로 바꿔 본다
      try {
        // 문서 → Roommate
        final profile = Roommate.fromJson(data);
        // 학번이나 이름이 없으면 건너뛴다
        if (profile.studentId.isEmpty || profile.name.isEmpty) continue;
        // 선생님용 학생으로 저장
        students[profile.studentId] = TeacherStudent(
          // 프로필
          profile: profile,
          // 매칭 방식
          preference: MatchingPreference.normalize(data['matching_preference']),
          // 습관 중요도 순서
          priorities: _readPriorities(data['rank3_priorities']),
          // 문서 id
          uid: doc.id,
        );
      } catch (_) {
        // 학번 등 필드가 빠진 문서(예전 익명 사용자)는 건너뜀
      }
    }

    // 학생 목록
    final raw = students.values.toList();
    // 이미 분석해 둔 GPS 체류 결과만 붙인다 (분석은 AI 매칭을 시작할 때 함)
    final profiles = await DormStayService.withCachedStay([
      // 학생마다 프로필
      for (final s in raw) s.profile,
    ]);
    // 체류 결과를 붙인 학생들
    final all = [
      // 같은 순서로 프로필 교체
      for (var i = 0; i < raw.length; i++) raw[i].withProfile(profiles[i]),
    ];
    // 확정되지 않은 학생 (이름순)
    final unmatched = all.where((s) => !matchedIds.contains(s.id)).toList()
      // 이름 가나다순 정렬
      ..sort((a, b) => a.name.compareTo(b.name));

    // 현황
    return TeacherOverview(
      // 전체
      totalCount: all.length,
      // 확정 수
      matchedCount: all.length - unmatched.length,
      // 배정 대상
      unmatched: unmatched,
      // 신청 기간
      period: ApplicationPeriod(
        // 타임스탬프면 날짜, 아니면 없음
        deadline: deadline is Timestamp ? deadline.toDate() : null,
      ),
    );
  }

  // 저장된 중요도 순서를 읽는다 (없으면 기본 순서)
  static List<String> _readPriorities(dynamic raw) {
    // 글자 목록으로
    final list = (raw as List?)?.map((e) => e.toString()).toList();
    // 없거나 비었으면 기본 순서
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
    // 대상 학생
    List<TeacherStudent> students, {
    // 진행 상황 알림
    void Function(String message)? onProgress,
  }) async {
    // 0) 기숙사 체류: 학생이 입력하지 않고, 지난 학기 GPS 기록을 AI가 먼저 분석한다
    final analyzed = await DormStayService.analyze([
      // 학생마다 프로필
      for (final s in students) s.profile,
      // 진행 알림 전달
    ], onProgress: onProgress);
    // 체류 결과를 붙인 학생들
    final withStay = [
      // 같은 순서로
      for (var i = 0; i < students.length; i++)
        // 프로필 교체
        students[i].withProfile(analyzed[i]),
    ];

    // 그룹 이름 → 학생들
    final groups = <String, List<TeacherStudent>>{};
    // 학생마다
    for (final s in withStay) {
      // 그룹에 넣는다
      groups.putIfAbsent(s.groupKey, () => []).add(s);
    }
    // 그룹 이름 정렬
    final keys = groups.keys.toList()..sort();

    // 1) 그룹 안의 모든 쌍을 AI로 채점
    final groupPairs = <List<TeacherStudent>>[
      // 그룹마다 가능한 모든 쌍
      for (final key in keys) ..._allPairsOf(groups[key]!),
    ];
    // AI 점수 받기
    final scores = await TeacherPairScoring.scorePairs(
      // 쌍들
      groupPairs,
      // 진행 알림
      onProgress: (done, total) =>
          // '(끝난 묶음/전체 묶음)'
          onProgress?.call('AI 궁합 분석 중 ($done/$total)'),
    );
    // 다음 단계 알림
    onProgress?.call('최적 조합 계산 중...');

    // 그룹별 결과
    final groupResults = <TeacherGroupResult>[];
    // 그룹에서 남은 학생
    final leftovers = <TeacherStudent>[];

    // 그룹마다
    for (final key in keys) {
      // 그룹 학생들
      final members = groups[key]!;
      // 점수 합이 최대인 짝짓기
      final pairing = await _bestPairing(
        // 인원
        members.length,
        // i, j 학생 쌍의 점수
        (i, j) =>
            scores[TeacherPairScoring.pairKey(members[i].id, members[j].id)]!
                .score,
      );
      // 짝을 TeacherPair로 바꾸고 점수 높은 순 정렬
      final pairs = [
        // 짝마다
        for (final p in pairing.pairs)
          // 쌍 객체
          _toPair(members[p[0]], members[p[1]], scores),
      ]..sort((x, y) => y.score.compareTo(x.score));
      // 홀수라 남은 학생이 있으면 모은다
      if (pairing.leftover != null) leftovers.add(members[pairing.leftover!]);
      // 그룹 결과 추가
      groupResults.add(TeacherGroupResult(groupKey: key, pairs: pairs));
    }

    // 2) 남은 학생: 같은 동끼리는 흡연 여부가 달라도 짝지어 보고 경고를 붙인다
    final byDorm = <String, List<TeacherStudent>>{};
    // 남은 학생마다
    for (final s in leftovers) {
      // 동별로 모은다
      byDorm.putIfAbsent(s.profile.dorm, () => []).add(s);
    }
    // 동마다 남은 학생끼리의 모든 쌍
    final leftoverPairs = <List<TeacherStudent>>[
      // 동마다
      for (final members in byDorm.values) ..._allPairsOf(members),
    ];
    // 쌍이 있으면
    if (leftoverPairs.isNotEmpty) {
      // 진행 알림
      onProgress?.call('남은 학생 분석 중...');
      // 그 쌍들도 AI 점수를 받아 더한다
      scores.addAll(await TeacherPairScoring.scorePairs(leftoverPairs));
    }

    // 그룹 간 쌍
    final crossPairs = <TeacherPair>[];
    // 끝까지 남은 학생
    final finalLeftovers = <TeacherStudent>[];
    // 동마다
    for (final members in byDorm.values) {
      // 1명뿐이면
      if (members.length < 2) {
        // 그대로 남긴다
        finalLeftovers.addAll(members);
        // 다음 동
        continue;
      }
      // 최적 짝짓기
      final pairing = await _bestPairing(
        // 인원
        members.length,
        // 쌍 점수
        (i, j) =>
            scores[TeacherPairScoring.pairKey(members[i].id, members[j].id)]!
                .score,
      );
      // 짝마다
      for (final p in pairing.pairs) {
        // 첫 학생
        final a = members[p[0]];
        // 둘째 학생
        final b = members[p[1]];
        // 쌍 추가
        crossPairs.add(
          // 쌍 객체
          _toPair(
            // a
            a,
            // b
            b,
            // 점수표
            scores,
            // 흡연 여부가 다르면 경고
            warning: a.profile.smoking != b.profile.smoking
                ? '흡연 여부가 서로 달라요.'
                : null,
          ),
        );
      }
      // 홀수라 남은 학생이 있으면
      if (pairing.leftover != null) {
        // 최종 남은 학생으로
        finalLeftovers.add(members[pairing.leftover!]);
      }
    }

    // 전체 결과
    return TeacherMatchResult(
      // 그룹별 결과
      groups: groupResults,
      // 그룹 간 쌍
      crossGroupPairs: crossPairs,
      // 남은 학생
      leftovers: finalLeftovers,
    );
  }

  // 학생 목록에서 만들 수 있는 모든 쌍 (i < j)
  static List<List<TeacherStudent>> _allPairsOf(List<TeacherStudent> members) =>
      [
        // 첫 학생
        for (var i = 0; i < members.length; i++)
          // 그 뒤 학생과 짝
          for (var j = i + 1; j < members.length; j++) [members[i], members[j]],
      ];

  // 두 학생과 점수표로 TeacherPair를 만든다
  static TeacherPair _toPair(
    // 학생 a
    TeacherStudent a,
    // 학생 b
    TeacherStudent b,
    // 점수표
    Map<String, PairScore> scores, {
    // 경고
    String? warning,
  }) {
    // 이 쌍의 점수
    final s = scores[TeacherPairScoring.pairKey(a.id, b.id)]!;
    // 쌍 객체
    return TeacherPair(
      // a
      a: a,
      // b
      b: b,
      // 종합
      score: s.score,
      // 생활패턴
      patternScore: s.pattern,
      // 생활습관
      habitScore: s.habit,
      // 이유
      reason: s.reason,
      // 경고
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
    // 인원
    int n,
    // i, j 쌍의 점수
    double Function(int i, int j) weight,
  ) async {
    // 2명 미만이면 짝 없음 (1명이면 0번이 남음)
    if (n < 2) return _Pairing([], n == 1 ? 0 : null);
    // n×n 점수표 (자기 자신은 0)
    final w = List.generate(
      // 행
      n,
      // 열
      (i) => List.generate(n, (j) => i == j ? 0.0 : weight(i, j)),
    );
    // 별도 isolate에서 Blossom 계산
    final result = await compute(bestPairingOfCompleteGraph, w);
    // 결과를 _Pairing으로
    return _Pairing([
      // 쌍마다 [i, j]
      for (final p in result['pairs'] as List) List<int>.from(p as List),
      // 남은 학생 번호
    ], result['leftover'] as int?);
  }

  // ---------------------------------------------------------------------------
  // 확정 저장
  // ---------------------------------------------------------------------------

  /// 선택된 쌍을 matches에 저장하고, 두 사람의 다른 신청을 정리하고, 쪽지로 알린다.
  /// 그 사이 학생이 직접 확정한 경우 등 이미 확정된 사람이 있는 쌍은 건너뛴다.
  static Future<TeacherConfirmSummary> confirmPairs(
    // 쌍들
    List<TeacherPair> pairs,
  ) async {
    // 선생님(익명) uid
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;
    // 저장한 수
    var saved = 0;
    // 건너뛴 쌍
    final skipped = <String>[];

    // 체크된 쌍마다
    for (final pair in pairs.where((p) => p.selected)) {
      // 학생 a
      final a = pair.a;
      // 학생 b
      final b = pair.b;
      // a의 확정 문서 위치
      final refA = FirestoreRefs.matches.doc(a.id);
      // b의 확정 문서 위치
      final refB = FirestoreRefs.matches.doc(b.id);

      // 트랜잭션으로 둘 다 확정 전일 때만 저장
      final ok = await _db.runTransaction<bool>((tx) async {
        // a 확정 문서
        final docA = await tx.get(refA);
        // b 확정 문서
        final docB = await tx.get(refB);
        // 둘 중 하나라도 이미 확정이면 실패
        if (docA.exists || docB.exists) return false;

        // 서버 시각
        final now = FieldValue.serverTimestamp();
        // 한 사람 몫의 확정 문서 내용
        Map<String, dynamic> doc(TeacherStudent me, TeacherStudent partner) => {
          // 학번
          'studentId': me.id,
          // 실명
          'name': me.name,
          // uid
          'uid': me.uid,
          // 상대 학번
          'partnerId': partner.id,
          // 상대 실명
          'partnerName': partner.name,
          // 상대 uid
          'partnerUid': partner.uid,
          // 선생님이 확정
          'confirmedBy': 'TEACHER',
          // 선생님 uid
          'teacherUid': teacherUid,
          // 출처: 선생님 AI 배정
          'source': 'teacher_ai',
          // 종합 점수
          'score': pair.score,
          // 생활패턴 점수
          'patternScore': pair.patternScore,
          // 생활습관 점수
          'habitScore': pair.habitScore,
          // 이유
          'reason': pair.reason,
          // 확정 시각
          'confirmedAt': now,
        };
        // a 문서 쓰기
        tx.set(refA, doc(a, b));
        // b 문서 쓰기
        tx.set(refB, doc(b, a));
        // 성공
        return true;
      });

      // 실패면
      if (!ok) {
        // 건너뛴 쌍으로 기록
        skipped.add('${a.name} · ${b.name}');
        // 다음 쌍
        continue;
      }
      // 저장 수 증가
      saved++;

      // 확정은 끝났으므로 아래 정리/알림이 실패해도 확정 자체는 유지한다
      try {
        // 두 사람의 다른 신청 닫기
        await UserStorageService.closeOtherRequests(a.id, b.id);
        // 실패해도 무시
      } catch (_) {}
      // 알림
      try {
        // 쪽지방에 배정 안내
        await _sendAssignmentNotice(pair, teacherUid);
        // 실패해도 무시
      } catch (_) {}
    }

    // 결과 요약
    return TeacherConfirmSummary(saved: saved, skipped: skipped);
  }

  // 두 학생의 쪽지방에 배정 안내 시스템 메시지를 남긴다
  static Future<void> _sendAssignmentNotice(
    // 쌍
    TeacherPair pair,
    // 선생님 uid
    String? teacherUid,
  ) async {
    // 안내 문구
    final text = '🏠 기숙사에서 룸메이트로 배정했어요.';

    // 쪽지 저장 (공용 함수)
    await UserStorageService.addChatMessage(
      // 학생 a
      idA: pair.a.id,
      // 학생 b
      idB: pair.b.id,
      // 시스템
      senderId: ChatMessage.systemSender,
      // 시스템
      senderName: ChatMessage.systemSender,
      // 선생님 uid
      senderUid: teacherUid,
      // 내용
      text: text,
    );
  }
}

// 짝짓기 결과 (번호 쌍 + 남은 번호)
class _Pairing {
  // 짝들
  final List<List<int>> pairs; // [i, j] 인덱스 쌍
  // 남은 학생
  final int? leftover; // 홀수일 때 남는 학생 인덱스

  // 생성자
  _Pairing(this.pairs, this.leftover);
}
