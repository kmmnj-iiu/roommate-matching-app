/// 일반 그래프의 최대 가중치 매칭 (Edmonds의 Blossom 알고리즘, O(n³)).
///
/// 선생님 일괄 매칭에서 "그룹 안 모든 쌍의 AI 점수 합이 최대가 되는 짝짓기"를
/// 인원 수와 상관없이 정확하게 구하는 데 쓴다.
/// Joris van Rantwijk의 공개(public domain) 구현 mwmatching.py를 Dart로 옮겼다.
///
/// 이 파일은 Flutter에 의존하지 않는다 (isolate에서 실행하고, dart로 따로 테스트할 수 있게).
library;

/// 간선 하나: 정점 [i]와 [j] 사이, 가중치 [weight]
class WeightedEdge {
  // 한쪽 정점
  final int i;
  // 다른 쪽 정점
  final int j;
  // 가중치 (점수)
  final double weight;

  // 생성자
  const WeightedEdge(this.i, this.j, this.weight);
}

/// [edges]로 이루어진 그래프에서 가중치 합이 최대인 매칭을 구한다.
/// [maxCardinality]가 true면 짝의 수가 가장 많은 매칭 중에서 가중치 합이 최대인 것을 구한다.
///
/// 반환값 mate: mate[v]는 v와 짝지어진 정점 (짝이 없으면 -1).
/// 가중치가 정수(또는 0.5 단위)이면 계산이 정확하다.
List<int> maxWeightMatching(
  // 간선들
  List<WeightedEdge> edges, {
  // 짝 수 최대 우선 여부
  bool maxCardinality = false,
}) {
  // 간선이 없으면 빈 결과
  if (edges.isEmpty) return [];

  // 간선 수
  final nedge = edges.length;
  // 정점 수 (가장 큰 번호 + 1)
  var nvertex = 0;
  // 간선마다
  for (final e in edges) {
    // i가 더 크면 갱신
    if (e.i >= nvertex) nvertex = e.i + 1;
    // j가 더 크면 갱신
    if (e.j >= nvertex) nvertex = e.j + 1;
  }
  // 가장 큰 가중치
  var maxweight = 0.0;
  // 간선마다
  for (final e in edges) {
    // 더 크면 갱신
    if (e.weight > maxweight) maxweight = e.weight;
  }

  // endpoint[p]: 간선 p~/2의 p%2 쪽 정점
  final endpoint = List<int>.generate(
    // 간선마다 끝 두 개
    2 * nedge,
    // 짝수면 i, 홀수면 j
    (p) => p.isEven ? edges[p ~/ 2].i : edges[p ~/ 2].j,
  );
  // neighbend[v]: v에 붙은 간선들의 "반대쪽 끝" 번호
  final neighbend = List<List<int>>.generate(nvertex, (_) => <int>[]);
  // 간선마다
  for (var k = 0; k < nedge; k++) {
    // i 쪽에는 j 끝 번호
    neighbend[edges[k].i].add(2 * k + 1);
    // j 쪽에는 i 끝 번호
    neighbend[edges[k].j].add(2 * k);
  }

  // mate[v]: v와 짝인 끝 번호 (없으면 -1, 마지막에 정점 번호로 바꿈)
  final mate = List<int>.filled(nvertex, -1);
  // 꽃(blossom)/정점 표시: 0 없음, 1 S, 2 T (5는 탐색 중 임시 표시)
  final label = List<int>.filled(2 * nvertex, 0);
  // 표시를 붙여 준 간선 끝
  final labelend = List<int>.filled(2 * nvertex, -1);
  // 정점이 속한 가장 바깥 꽃
  final inblossom = List<int>.generate(nvertex, (i) => i);
  // 꽃의 부모 꽃
  final blossomparent = List<int>.filled(2 * nvertex, -1);
  // 꽃을 이루는 자식들 (순서대로)
  final blossomchilds = List<List<int>?>.filled(2 * nvertex, null);
  // 꽃의 기준 정점
  final blossombase = List<int>.generate(
    // 정점 + 꽃 자리
    2 * nvertex,
    // 정점은 자기 자신, 꽃 자리는 -1
    (i) => i < nvertex ? i : -1,
  );
  // 꽃 자식들을 잇는 간선 끝들
  final blossomendps = List<List<int>?>.filled(2 * nvertex, null);
  // 가장 여유가 적은 간선 (다음 단계 후보)
  final bestedge = List<int>.filled(2 * nvertex, -1);
  // 꽃의 후보 간선 목록
  final blossombestedges = List<List<int>?>.filled(2 * nvertex, null);
  // 아직 쓰지 않은 꽃 번호
  final unusedblossoms = <int>[for (var i = nvertex; i < 2 * nvertex; i++) i];
  // 쌍대 변수 (정점은 maxweight, 꽃은 0에서 시작)
  final dualvar = List<double>.generate(
    // 정점 + 꽃
    2 * nvertex,
    // 초기값
    (i) => i < nvertex ? maxweight : 0.0,
  );
  // 여유가 0이라 쓸 수 있는 간선
  final allowedge = List<bool>.filled(nedge, false);
  // 처리할 S 정점 대기열
  final queue = <int>[];

  // 간선 k의 여유(slack) = 두 끝 쌍대 변수 합 - 2×가중치
  double slack(int k) {
    // 간선
    final e = edges[k];
    // 여유
    return dualvar[e.i] + dualvar[e.j] - 2 * e.weight;
  }

  // 꽃 b 안의 모든 정점
  List<int> blossomLeaves(int b) {
    // 정점이면 자기 자신
    if (b < nvertex) return [b];
    // 결과
    final out = <int>[];
    // 재귀로 내려간다
    void walk(int t) {
      // 정점이면
      if (t < nvertex) {
        // 담는다
        out.add(t);
        // 꽃이면
      } else {
        // 자식마다
        for (final c in blossomchilds[t]!) {
          // 내려간다
          walk(c);
        }
      }
    }

    // 시작
    walk(b);
    // 결과
    return out;
  }

  // 정점 w(가 속한 꽃)에 표시 t를 붙인다 (p는 그 간선 끝)
  void assignLabel(int w, int t, int p) {
    // w의 바깥 꽃
    final b = inblossom[w];
    // 표시
    label[w] = label[b] = t;
    // 표시 간선
    labelend[w] = labelend[b] = p;
    // 후보 간선 초기화
    bestedge[w] = bestedge[b] = -1;
    // S 표시면
    if (t == 1) {
      // 꽃 안 정점을 모두 대기열에
      queue.addAll(blossomLeaves(b));
      // T 표시면
    } else if (t == 2) {
      // 꽃의 기준 정점
      final base = blossombase[b];
      // 그 짝에게 S 표시
      assignLabel(endpoint[mate[base]], 1, mate[base] ^ 1);
    }
  }

  // v와 w에서 거슬러 올라가 새 꽃의 기준을 찾는다 (없으면 -1: 늘림 경로 발견)
  int scanBlossom(int v, int w) {
    // 지나온 꽃들
    final path = <int>[];
    // 찾은 기준
    var base = -1;
    // 둘 중 하나라도 남아 있으면
    while (v != -1 || w != -1) {
      // v의 바깥 꽃
      var b = inblossom[v];
      // 이미 지나간 곳이면
      if (label[b] & 4 != 0) {
        // 그 기준이 답
        base = blossombase[b];
        // 끝
        break;
      }
      // 경로에 추가
      path.add(b);
      // 지나감 표시
      label[b] = 5;
      // 뿌리에 닿았으면
      if (labelend[b] == -1) {
        // 이쪽은 끝
        v = -1;
        // 아니면
      } else {
        // 한 칸 위로
        v = endpoint[labelend[b]];
        // 그 꽃
        b = inblossom[v];
        // 또 한 칸 위로
        v = endpoint[labelend[b]];
      }
      // 반대쪽이 남아 있으면
      if (w != -1) {
        // v와 w를 바꿔 번갈아 올라간다
        final tmp = v;
        // 교환
        v = w;
        // 교환
        w = tmp;
      }
    }
    // 지나감 표시를 되돌린다
    for (final b in path) {
      // S로 복원
      label[b] = 1;
    }
    // 결과
    return base;
  }

  // 기준 base와 간선 k로 새 꽃을 만든다
  void addBlossom(int base, int k) {
    // 간선 한쪽
    var v = edges[k].i;
    // 간선 다른 쪽
    var w = edges[k].j;
    // 기준의 꽃
    final bb = inblossom[base];
    // v의 꽃
    var bv = inblossom[v];
    // w의 꽃
    var bw = inblossom[w];
    // 새 꽃 번호
    final b = unusedblossoms.removeLast();
    // 기준
    blossombase[b] = base;
    // 바깥 꽃
    blossomparent[b] = -1;
    // 기준 꽃의 부모
    blossomparent[bb] = b;
    // 자식 경로
    final path = <int>[];
    // 경로 간선
    final endps = <int>[];
    // v 쪽에서 기준까지
    while (bv != bb) {
      // 부모 지정
      blossomparent[bv] = b;
      // 경로에 추가
      path.add(bv);
      // 간선 추가
      endps.add(labelend[bv]);
      // 위로
      v = endpoint[labelend[bv]];
      // 그 꽃
      bv = inblossom[v];
    }
    // 기준 꽃 추가
    path.add(bb);
    // 순서 뒤집기
    final pathR = path.reversed.toList();
    // 간선도 뒤집기
    final endpsR = endps.reversed.toList();
    // 닫는 간선
    endpsR.add(2 * k);
    // w 쪽에서 기준까지
    while (bw != bb) {
      // 부모 지정
      blossomparent[bw] = b;
      // 경로에 추가
      pathR.add(bw);
      // 반대 방향 간선
      endpsR.add(labelend[bw] ^ 1);
      // 위로
      w = endpoint[labelend[bw]];
      // 그 꽃
      bw = inblossom[w];
    }
    // 자식 저장
    blossomchilds[b] = pathR;
    // 간선 저장
    blossomendps[b] = endpsR;
    // S 표시
    label[b] = 1;
    // 표시 간선
    labelend[b] = labelend[bb];
    // 쌍대 변수 0
    dualvar[b] = 0;
    // 꽃 안 정점마다
    for (final leaf in blossomLeaves(b)) {
      // T였던 정점은 이제 S라 대기열에
      if (label[inblossom[leaf]] == 2) queue.add(leaf);
      // 새 꽃 소속
      inblossom[leaf] = b;
    }
    // 이웃 꽃별 가장 좋은 간선
    final bestedgeto = List<int>.filled(2 * nvertex, -1);
    // 자식마다
    for (final child in pathR) {
      // 살펴볼 간선 목록들
      final List<List<int>> nblists;
      // 자식의 후보 목록이 없으면
      if (blossombestedges[child] == null) {
        // 자식 안 정점들의 모든 간선
        nblists = [
          // 정점마다
          for (final leaf in blossomLeaves(child))
            // 간선 번호들
            [for (final p in neighbend[leaf]) p ~/ 2],
        ];
        // 있으면
      } else {
        // 그 목록
        nblists = [blossombestedges[child]!];
      }
      // 목록마다
      for (final nblist in nblists) {
        // 간선마다
        for (final kk in nblist) {
          // 한쪽
          var i = edges[kk].i;
          // 다른 쪽
          var j = edges[kk].j;
          // j가 새 꽃 안이면 바꾼다
          if (inblossom[j] == b) {
            // 교환
            final tmp = i;
            // 교환
            i = j;
            // 교환
            j = tmp;
          }
          // 바깥쪽 꽃
          final bj = inblossom[j];
          // 다른 S 꽃이고 더 여유가 적으면 기억
          if (bj != b &&
              label[bj] == 1 &&
              (bestedgeto[bj] == -1 || slack(kk) < slack(bestedgeto[bj]))) {
            // 기억
            bestedgeto[bj] = kk;
          }
        }
      }
      // 자식 목록 비우기
      blossombestedges[child] = null;
      // 자식 후보 비우기
      bestedge[child] = -1;
    }
    // 새 꽃의 후보 목록
    blossombestedges[b] = [
      // 기억한 간선마다
      for (final kk in bestedgeto)
        // 있으면 담는다
        if (kk != -1) kk,
    ];
    // 가장 좋은 간선 찾기
    bestedge[b] = -1;
    // 후보마다
    for (final kk in blossombestedges[b]!) {
      // 여유가 더 적으면
      if (bestedge[b] == -1 || slack(kk) < slack(bestedge[b])) {
        // 갱신
        bestedge[b] = kk;
      }
    }
  }

  // 꽃 b를 풀어 자식들을 바깥 꽃으로 되돌린다
  void expandBlossom(int b, bool endstage) {
    // 자식마다
    for (final s in blossomchilds[b]!) {
      // 부모 없음
      blossomparent[s] = -1;
      // 정점이면
      if (s < nvertex) {
        // 자기 자신 소속
        inblossom[s] = s;
        // 단계 끝이고 쌍대 변수가 0인 꽃이면
      } else if (endstage && dualvar[s] == 0) {
        // 그것도 푼다
        expandBlossom(s, endstage);
        // 그 밖의 꽃이면
      } else {
        // 안 정점들을
        for (final leaf in blossomLeaves(s)) {
          // 그 꽃 소속으로
          inblossom[leaf] = s;
        }
      }
    }
    // 단계 중간에 T 꽃을 푸는 경우 표시를 다시 붙인다
    if (!endstage && label[b] == 2) {
      // 자식들
      final childs = blossomchilds[b]!;
      // 간선들
      final endps = blossomendps[b]!;
      // 들어온 간선이 닿은 자식
      final entrychild = inblossom[endpoint[labelend[b] ^ 1]];
      // 그 자식 위치
      var j = childs.indexOf(entrychild);
      // 이동 방향
      final int jstep;
      // 간선 끝 보정
      final int endptrick;
      // 홀수 위치면
      if (j.isOdd) {
        // 음수 위치로
        j -= childs.length;
        // 앞으로
        jstep = 1;
        // 보정 없음
        endptrick = 0;
        // 짝수 위치면
      } else {
        // 뒤로
        jstep = -1;
        // 보정
        endptrick = 1;
      }
      // 음수 위치도 되는 목록 접근 (파이썬 방식)
      int at(List<int> list, int idx) => list[idx < 0 ? idx + list.length : idx];
      // 들어온 간선
      var p = labelend[b];
      // 기준 자식까지
      while (j != 0) {
        // 표시 지우기
        label[endpoint[p ^ 1]] = 0;
        // 표시 지우기
        label[endpoint[at(endps, j - endptrick) ^ endptrick ^ 1]] = 0;
        // T 표시
        assignLabel(endpoint[p ^ 1], 2, p);
        // 쓸 수 있는 간선
        allowedge[at(endps, j - endptrick) ~/ 2] = true;
        // 한 칸
        j += jstep;
        // 다음 간선
        p = at(endps, j - endptrick) ^ endptrick;
        // 쓸 수 있는 간선
        allowedge[p ~/ 2] = true;
        // 한 칸
        j += jstep;
      }
      // 기준 자식
      var bv = at(childs, j);
      // T 표시
      label[endpoint[p ^ 1]] = label[bv] = 2;
      // 표시 간선
      labelend[endpoint[p ^ 1]] = labelend[bv] = p;
      // 후보 비우기
      bestedge[bv] = -1;
      // 한 칸
      j += jstep;
      // 들어온 자식까지 나머지
      while (at(childs, j) != entrychild) {
        // 자식
        bv = at(childs, j);
        // 이미 S면 건너뛴다
        if (label[bv] == 1) {
          // 한 칸
          j += jstep;
          // 다음
          continue;
        }
        // 표시가 있는 정점 찾기
        int? found;
        // 안 정점마다
        for (final leaf in blossomLeaves(bv)) {
          // 표시가 있으면
          if (label[leaf] != 0) {
            // 찾음
            found = leaf;
            // 끝
            break;
          }
        }
        // 찾았으면
        if (found != null) {
          // 표시 지우기
          label[found] = 0;
          // 짝 표시 지우기
          label[endpoint[mate[blossombase[bv]]]] = 0;
          // T 표시 다시
          assignLabel(found, 2, labelend[found]);
        }
        // 한 칸
        j += jstep;
      }
    }
    // 꽃 지우기: 표시
    label[b] = labelend[b] = -1;
    // 자식·간선
    blossomchilds[b] = blossomendps[b] = null;
    // 기준
    blossombase[b] = -1;
    // 후보 목록
    blossombestedges[b] = null;
    // 후보
    bestedge[b] = -1;
    // 번호 반납
    unusedblossoms.add(b);
  }

  // 꽃 b 안에서 정점 v까지 짝을 바꿔 늘림 경로를 반영한다
  void augmentBlossom(int b, int v) {
    // v에서 시작
    var t = v;
    // b 바로 아래 자식까지 올라간다
    while (blossomparent[t] != b) {
      // 위로
      t = blossomparent[t];
    }
    // 그 자식이 꽃이면 안에서도 처리
    if (t >= nvertex) augmentBlossom(t, v);
    // 자식들
    final childs = blossomchilds[b]!;
    // 간선들
    final endps = blossomendps[b]!;
    // 그 자식 위치
    final i = childs.indexOf(t);
    // 이동 위치
    var j = i;
    // 이동 방향
    final int jstep;
    // 간선 끝 보정
    final int endptrick;
    // 홀수 위치면
    if (i.isOdd) {
      // 음수 위치로
      j -= childs.length;
      // 앞으로
      jstep = 1;
      // 보정 없음
      endptrick = 0;
      // 짝수 위치면
    } else {
      // 뒤로
      jstep = -1;
      // 보정
      endptrick = 1;
    }
    // 음수 위치도 되는 목록 접근
    int at(List<int> list, int idx) => list[idx < 0 ? idx + list.length : idx];
    // 기준까지
    while (j != 0) {
      // 한 칸
      j += jstep;
      // 자식
      t = at(childs, j);
      // 간선
      final p = at(endps, j - endptrick) ^ endptrick;
      // 꽃이면 안에서도 처리
      if (t >= nvertex) augmentBlossom(t, endpoint[p]);
      // 한 칸
      j += jstep;
      // 자식
      t = at(childs, j);
      // 꽃이면 안에서도 처리
      if (t >= nvertex) augmentBlossom(t, endpoint[p ^ 1]);
      // 짝 지정
      mate[endpoint[p]] = p ^ 1;
      // 짝 지정
      mate[endpoint[p ^ 1]] = p;
    }
    // 자식 순서를 돌려 t가 맨 앞(새 기준)이 되게
    blossomchilds[b] = [...childs.sublist(i), ...childs.sublist(0, i)];
    // 간선 순서도 같이
    blossomendps[b] = [...endps.sublist(i), ...endps.sublist(0, i)];
    // 새 기준 정점
    blossombase[b] = blossombase[blossomchilds[b]![0]];
  }

  // 간선 k를 지나는 늘림 경로로 짝을 바꾼다 (짝 수가 1 늘어남)
  void augmentMatching(int k) {
    // 간선 양쪽에서 시작
    final starts = [
      // i 쪽
      [edges[k].i, 2 * k + 1],
      // j 쪽
      [edges[k].j, 2 * k],
    ];
    // 양쪽마다
    for (final start in starts) {
      // 정점
      var s = start[0];
      // 간선 끝
      var p = start[1];
      // 뿌리까지
      while (true) {
        // s의 꽃
        final bs = inblossom[s];
        // 꽃이면 안에서 처리
        if (bs >= nvertex) augmentBlossom(bs, s);
        // 짝 지정
        mate[s] = p;
        // 뿌리면 끝
        if (labelend[bs] == -1) break;
        // 위 정점
        final t = endpoint[labelend[bs]];
        // 그 꽃
        final bt = inblossom[t];
        // 그 위 정점
        s = endpoint[labelend[bt]];
        // 반대 끝
        final j = endpoint[labelend[bt] ^ 1];
        // 꽃이면 안에서 처리
        if (bt >= nvertex) augmentBlossom(bt, j);
        // 짝 지정
        mate[j] = labelend[bt];
        // 다음 간선 끝
        p = labelend[bt] ^ 1;
      }
    }
  }

  // ---------------------------------------------------------------- 본 계산
  // 단계마다 짝을 하나씩 늘린다 (최대 정점 수만큼)
  for (var stage = 0; stage < nvertex; stage++) {
    // 표시 초기화
    label.fillRange(0, label.length, 0);
    // 후보 초기화
    bestedge.fillRange(0, bestedge.length, -1);
    // 꽃 후보 목록 초기화
    for (var b = nvertex; b < 2 * nvertex; b++) {
      // 비우기
      blossombestedges[b] = null;
    }
    // 쓸 수 있는 간선 초기화
    allowedge.fillRange(0, allowedge.length, false);
    // 대기열 비우기
    queue.clear();
    // 짝 없는 정점마다
    for (var v = 0; v < nvertex; v++) {
      // S 표시 (뿌리)
      if (mate[v] == -1 && label[inblossom[v]] == 0) assignLabel(v, 1, -1);
    }

    // 이번 단계에서 짝을 늘렸는지
    var augmented = false;
    // 늘리거나 더 못 늘릴 때까지
    while (true) {
      // 대기열의 S 정점을 처리
      while (queue.isNotEmpty && !augmented) {
        // 정점 꺼내기
        final v = queue.removeLast();
        // 이웃 간선마다
        for (final p in neighbend[v]) {
          // 간선 번호
          final k = p ~/ 2;
          // 반대쪽 정점
          final w = endpoint[p];
          // 같은 꽃 안이면 건너뛴다
          if (inblossom[v] == inblossom[w]) continue;
          // 여유
          var kslack = 0.0;
          // 아직 쓸 수 없는 간선이면
          if (!allowedge[k]) {
            // 여유 계산
            kslack = slack(k);
            // 0 이하면 쓸 수 있다
            if (kslack <= 0) allowedge[k] = true;
          }
          // 쓸 수 있는 간선이면
          if (allowedge[k]) {
            // w에 표시가 없으면
            if (label[inblossom[w]] == 0) {
              // T 표시
              assignLabel(w, 2, p ^ 1);
              // w가 S면
            } else if (label[inblossom[w]] == 1) {
              // 새 꽃인지 늘림 경로인지
              final base = scanBlossom(v, w);
              // 꽃이면
              if (base >= 0) {
                // 꽃 만들기
                addBlossom(base, k);
                // 늘림 경로면
              } else {
                // 짝 늘리기
                augmentMatching(k);
                // 늘림 표시
                augmented = true;
                // 끝
                break;
              }
              // w 자체가 표시 없는 정점이면 (T 꽃 안)
            } else if (label[w] == 0) {
              // T 표시
              label[w] = 2;
              // 표시 간선
              labelend[w] = p ^ 1;
            }
            // w가 S면 v 꽃의 후보 간선 갱신
          } else if (label[inblossom[w]] == 1) {
            // v의 꽃
            final b = inblossom[v];
            // 여유가 더 적으면
            if (bestedge[b] == -1 || kslack < slack(bestedge[b])) {
              // 갱신
              bestedge[b] = k;
            }
            // w에 표시가 없으면 w의 후보 간선 갱신
          } else if (label[w] == 0) {
            // 여유가 더 적으면
            if (bestedge[w] == -1 || kslack < slack(bestedge[w])) {
              // 갱신
              bestedge[w] = k;
            }
          }
        }
      }
      // 늘렸으면 다음 단계
      if (augmented) break;

      // 쌍대 변수 조정 종류 (1~4)
      var deltatype = -1;
      // 조정 크기
      var delta = 0.0;
      // 관련 간선
      var deltaedge = -1;
      // 관련 꽃
      var deltablossom = -1;

      // 짝 수 최대가 아니면
      if (!maxCardinality) {
        // 종류 1: 정점 쌍대 변수 최솟값
        deltatype = 1;
        // 최솟값
        delta = dualvar.sublist(0, nvertex).reduce((a, b) => a < b ? a : b);
      }
      // 종류 2: 표시 없는 정점과 S 정점 사이 간선의 최소 여유
      for (var v = 0; v < nvertex; v++) {
        // 표시 없고 후보가 있으면
        if (label[inblossom[v]] == 0 && bestedge[v] != -1) {
          // 여유
          final d = slack(bestedge[v]);
          // 더 작으면
          if (deltatype == -1 || d < delta) {
            // 갱신
            delta = d;
            // 종류 2
            deltatype = 2;
            // 간선
            deltaedge = bestedge[v];
          }
        }
      }
      // 종류 3: S 꽃끼리 간선의 최소 여유의 절반
      for (var b = 0; b < 2 * nvertex; b++) {
        // 바깥 S 꽃이고 후보가 있으면
        if (blossomparent[b] == -1 && label[b] == 1 && bestedge[b] != -1) {
          // 여유 / 2
          final d = slack(bestedge[b]) / 2;
          // 더 작으면
          if (deltatype == -1 || d < delta) {
            // 갱신
            delta = d;
            // 종류 3
            deltatype = 3;
            // 간선
            deltaedge = bestedge[b];
          }
        }
      }
      // 종류 4: T 꽃 쌍대 변수의 최솟값
      for (var b = nvertex; b < 2 * nvertex; b++) {
        // 살아 있는 바깥 T 꽃이고 더 작으면
        if (blossombase[b] >= 0 &&
            blossomparent[b] == -1 &&
            label[b] == 2 &&
            (deltatype == -1 || dualvar[b] < delta)) {
          // 갱신
          delta = dualvar[b];
          // 종류 4
          deltatype = 4;
          // 꽃
          deltablossom = b;
        }
      }
      // 아무것도 없으면
      if (deltatype == -1) {
        // maxCardinality일 때만 여기로 온다: 더 늘릴 수 없으니 마무리
        deltatype = 1;
        // 정점 쌍대 변수 최솟값
        final minDual = dualvar
            // 정점 부분
            .sublist(0, nvertex)
            // 최솟값
            .reduce((a, b) => a < b ? a : b);
        // 음수면 0
        delta = minDual > 0 ? minDual : 0;
      }

      // 정점 쌍대 변수 조정
      for (var v = 0; v < nvertex; v++) {
        // S면 빼고
        if (label[inblossom[v]] == 1) {
          // 감소
          dualvar[v] -= delta;
          // T면 더한다
        } else if (label[inblossom[v]] == 2) {
          // 증가
          dualvar[v] += delta;
        }
      }
      // 꽃 쌍대 변수 조정
      for (var b = nvertex; b < 2 * nvertex; b++) {
        // 살아 있는 바깥 꽃이면
        if (blossombase[b] >= 0 && blossomparent[b] == -1) {
          // S 꽃은 더하고
          if (label[b] == 1) {
            // 증가
            dualvar[b] += delta;
            // T 꽃은 뺀다
          } else if (label[b] == 2) {
            // 감소
            dualvar[b] -= delta;
          }
        }
      }

      // 종류 1이면 더 할 일이 없다
      if (deltatype == 1) {
        // 끝
        break;
        // 종류 2면
      } else if (deltatype == 2) {
        // 그 간선을 쓸 수 있게
        allowedge[deltaedge] = true;
        // 한쪽 정점
        var i = edges[deltaedge].i;
        // 표시 없는 쪽이면 반대쪽(S)으로
        if (label[inblossom[i]] == 0) i = edges[deltaedge].j;
        // 대기열에
        queue.add(i);
        // 종류 3이면
      } else if (deltatype == 3) {
        // 그 간선을 쓸 수 있게
        allowedge[deltaedge] = true;
        // 대기열에
        queue.add(edges[deltaedge].i);
        // 종류 4면
      } else if (deltatype == 4) {
        // 그 꽃을 푼다
        expandBlossom(deltablossom, false);
      }
    }

    // 이번 단계에서 못 늘렸으면 끝
    if (!augmented) break;

    // 단계 끝: 쌍대 변수가 0인 바깥 S 꽃을 푼다
    for (var b = nvertex; b < 2 * nvertex; b++) {
      // 조건에 맞으면
      if (blossomparent[b] == -1 &&
          blossombase[b] >= 0 &&
          label[b] == 1 &&
          dualvar[b] == 0) {
        // 풀기
        expandBlossom(b, true);
      }
    }
  }

  // 간선 끝 번호를 정점 번호로 바꾼다
  for (var v = 0; v < nvertex; v++) {
    // 짝이 있으면
    if (mate[v] >= 0) mate[v] = endpoint[mate[v]];
  }
  // 결과
  return mate;
}

/// 완전 그래프(모두가 서로 짝이 될 수 있음)에서 점수 합이 최대인 짝짓기.
/// [weights]는 n×n 대칭 행렬. 홀수면 한 명이 남는다.
/// 반환: {'pairs': [[i, j], ...], 'leftover': 남은 학생 번호 또는 null}
/// (isolate로 넘기기 쉽게 기본 타입만 쓴다)
Map<String, dynamic> bestPairingOfCompleteGraph(List<List<double>> weights) {
  // 인원
  final n = weights.length;
  // 2명 미만이면 짝 없음
  if (n < 2) return {'pairs': <List<int>>[], 'leftover': n == 1 ? 0 : null};

  // 점수(소수 첫째 자리)를 10배 해서 정수로 만들면 계산이 정확하다
  final edges = <WeightedEdge>[
    // 첫 학생
    for (var i = 0; i < n; i++)
      // 그 뒤 학생
      for (var j = i + 1; j < n; j++)
        // 간선 (가중치 = 점수 × 10)
        WeightedEdge(i, j, (weights[i][j] * 10).roundToDouble()),
  ];
  // 짝 수가 가장 많은 것 중 점수 합 최대
  final mate = maxWeightMatching(edges, maxCardinality: true);

  // 짝 목록
  final pairs = <List<int>>[];
  // 남은 학생
  int? leftover;
  // 학생마다
  for (var v = 0; v < n; v++) {
    // 짝 (없으면 -1)
    final m = v < mate.length ? mate[v] : -1;
    // 짝이 없으면
    if (m == -1) {
      // 남은 학생
      leftover = v;
      // 번호가 작은 쪽에서만 담는다 (중복 방지)
    } else if (v < m) {
      // 짝 추가
      pairs.add([v, m]);
    }
  }
  // 결과
  return {'pairs': pairs, 'leftover': leftover};
}
