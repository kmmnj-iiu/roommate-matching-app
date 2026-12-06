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
  final int i;
  final int j;
  final double weight;

  const WeightedEdge(this.i, this.j, this.weight);
}

/// [edges]로 이루어진 그래프에서 가중치 합이 최대인 매칭을 구한다.
/// [maxCardinality]가 true면 짝의 수가 가장 많은 매칭 중에서 가중치 합이 최대인 것을 구한다.
///
/// 반환값 mate: mate[v]는 v와 짝지어진 정점 (짝이 없으면 -1).
/// 가중치가 정수(또는 0.5 단위)이면 계산이 정확하다.
List<int> maxWeightMatching(
  List<WeightedEdge> edges, {
  bool maxCardinality = false,
}) {
  if (edges.isEmpty) return [];

  final nedge = edges.length;
  var nvertex = 0;
  for (final e in edges) {
    if (e.i >= nvertex) nvertex = e.i + 1;
    if (e.j >= nvertex) nvertex = e.j + 1;
  }
  var maxweight = 0.0;
  for (final e in edges) {
    if (e.weight > maxweight) maxweight = e.weight;
  }

  // endpoint[p]: 간선 p~/2의 p%2 쪽 정점
  final endpoint = List<int>.generate(
    2 * nedge,
    (p) => p.isEven ? edges[p ~/ 2].i : edges[p ~/ 2].j,
  );
  // neighbend[v]: v에 붙은 간선들의 "반대쪽 끝" 번호
  final neighbend = List<List<int>>.generate(nvertex, (_) => <int>[]);
  for (var k = 0; k < nedge; k++) {
    neighbend[edges[k].i].add(2 * k + 1);
    neighbend[edges[k].j].add(2 * k);
  }

  final mate = List<int>.filled(nvertex, -1);
  final label = List<int>.filled(2 * nvertex, 0);
  final labelend = List<int>.filled(2 * nvertex, -1);
  final inblossom = List<int>.generate(nvertex, (i) => i);
  final blossomparent = List<int>.filled(2 * nvertex, -1);
  final blossomchilds = List<List<int>?>.filled(2 * nvertex, null);
  final blossombase = List<int>.generate(
    2 * nvertex,
    (i) => i < nvertex ? i : -1,
  );
  final blossomendps = List<List<int>?>.filled(2 * nvertex, null);
  final bestedge = List<int>.filled(2 * nvertex, -1);
  final blossombestedges = List<List<int>?>.filled(2 * nvertex, null);
  final unusedblossoms = <int>[for (var i = nvertex; i < 2 * nvertex; i++) i];
  final dualvar = List<double>.generate(
    2 * nvertex,
    (i) => i < nvertex ? maxweight : 0.0,
  );
  final allowedge = List<bool>.filled(nedge, false);
  final queue = <int>[];

  double slack(int k) {
    final e = edges[k];
    return dualvar[e.i] + dualvar[e.j] - 2 * e.weight;
  }

  List<int> blossomLeaves(int b) {
    if (b < nvertex) return [b];
    final out = <int>[];
    void walk(int t) {
      if (t < nvertex) {
        out.add(t);
      } else {
        for (final c in blossomchilds[t]!) {
          walk(c);
        }
      }
    }

    walk(b);
    return out;
  }

  void assignLabel(int w, int t, int p) {
    final b = inblossom[w];
    label[w] = label[b] = t;
    labelend[w] = labelend[b] = p;
    bestedge[w] = bestedge[b] = -1;
    if (t == 1) {
      queue.addAll(blossomLeaves(b));
    } else if (t == 2) {
      final base = blossombase[b];
      assignLabel(endpoint[mate[base]], 1, mate[base] ^ 1);
    }
  }

  int scanBlossom(int v, int w) {
    final path = <int>[];
    var base = -1;
    while (v != -1 || w != -1) {
      var b = inblossom[v];
      if (label[b] & 4 != 0) {
        base = blossombase[b];
        break;
      }
      path.add(b);
      label[b] = 5;
      if (labelend[b] == -1) {
        v = -1;
      } else {
        v = endpoint[labelend[b]];
        b = inblossom[v];
        v = endpoint[labelend[b]];
      }
      if (w != -1) {
        final tmp = v;
        v = w;
        w = tmp;
      }
    }
    for (final b in path) {
      label[b] = 1;
    }
    return base;
  }

  void addBlossom(int base, int k) {
    var v = edges[k].i;
    var w = edges[k].j;
    final bb = inblossom[base];
    var bv = inblossom[v];
    var bw = inblossom[w];
    final b = unusedblossoms.removeLast();
    blossombase[b] = base;
    blossomparent[b] = -1;
    blossomparent[bb] = b;
    final path = <int>[];
    final endps = <int>[];
    while (bv != bb) {
      blossomparent[bv] = b;
      path.add(bv);
      endps.add(labelend[bv]);
      v = endpoint[labelend[bv]];
      bv = inblossom[v];
    }
    path.add(bb);
    final pathR = path.reversed.toList();
    final endpsR = endps.reversed.toList();
    endpsR.add(2 * k);
    while (bw != bb) {
      blossomparent[bw] = b;
      pathR.add(bw);
      endpsR.add(labelend[bw] ^ 1);
      w = endpoint[labelend[bw]];
      bw = inblossom[w];
    }
    blossomchilds[b] = pathR;
    blossomendps[b] = endpsR;
    label[b] = 1;
    labelend[b] = labelend[bb];
    dualvar[b] = 0;
    for (final leaf in blossomLeaves(b)) {
      if (label[inblossom[leaf]] == 2) queue.add(leaf);
      inblossom[leaf] = b;
    }
    final bestedgeto = List<int>.filled(2 * nvertex, -1);
    for (final child in pathR) {
      final List<List<int>> nblists;
      if (blossombestedges[child] == null) {
        nblists = [
          for (final leaf in blossomLeaves(child))
            [for (final p in neighbend[leaf]) p ~/ 2],
        ];
      } else {
        nblists = [blossombestedges[child]!];
      }
      for (final nblist in nblists) {
        for (final kk in nblist) {
          var i = edges[kk].i;
          var j = edges[kk].j;
          if (inblossom[j] == b) {
            final tmp = i;
            i = j;
            j = tmp;
          }
          final bj = inblossom[j];
          if (bj != b &&
              label[bj] == 1 &&
              (bestedgeto[bj] == -1 || slack(kk) < slack(bestedgeto[bj]))) {
            bestedgeto[bj] = kk;
          }
        }
      }
      blossombestedges[child] = null;
      bestedge[child] = -1;
    }
    blossombestedges[b] = [
      for (final kk in bestedgeto)
        if (kk != -1) kk,
    ];
    bestedge[b] = -1;
    for (final kk in blossombestedges[b]!) {
      if (bestedge[b] == -1 || slack(kk) < slack(bestedge[b])) {
        bestedge[b] = kk;
      }
    }
  }

  void expandBlossom(int b, bool endstage) {
    for (final s in blossomchilds[b]!) {
      blossomparent[s] = -1;
      if (s < nvertex) {
        inblossom[s] = s;
      } else if (endstage && dualvar[s] == 0) {
        expandBlossom(s, endstage);
      } else {
        for (final leaf in blossomLeaves(s)) {
          inblossom[leaf] = s;
        }
      }
    }
    if (!endstage && label[b] == 2) {
      final childs = blossomchilds[b]!;
      final endps = blossomendps[b]!;
      final entrychild = inblossom[endpoint[labelend[b] ^ 1]];
      var j = childs.indexOf(entrychild);
      final int jstep;
      final int endptrick;
      if (j.isOdd) {
        j -= childs.length;
        jstep = 1;
        endptrick = 0;
      } else {
        jstep = -1;
        endptrick = 1;
      }
      int at(List<int> list, int idx) =>
          list[idx < 0 ? idx + list.length : idx];
      var p = labelend[b];
      while (j != 0) {
        label[endpoint[p ^ 1]] = 0;
        label[endpoint[at(endps, j - endptrick) ^ endptrick ^ 1]] = 0;
        assignLabel(endpoint[p ^ 1], 2, p);
        allowedge[at(endps, j - endptrick) ~/ 2] = true;
        j += jstep;
        p = at(endps, j - endptrick) ^ endptrick;
        allowedge[p ~/ 2] = true;
        j += jstep;
      }
      var bv = at(childs, j);
      label[endpoint[p ^ 1]] = label[bv] = 2;
      labelend[endpoint[p ^ 1]] = labelend[bv] = p;
      bestedge[bv] = -1;
      j += jstep;
      while (at(childs, j) != entrychild) {
        bv = at(childs, j);
        if (label[bv] == 1) {
          j += jstep;
          continue;
        }
        int? found;
        for (final leaf in blossomLeaves(bv)) {
          if (label[leaf] != 0) {
            found = leaf;
            break;
          }
        }
        if (found != null) {
          label[found] = 0;
          label[endpoint[mate[blossombase[bv]]]] = 0;
          assignLabel(found, 2, labelend[found]);
        }
        j += jstep;
      }
    }
    label[b] = labelend[b] = -1;
    blossomchilds[b] = blossomendps[b] = null;
    blossombase[b] = -1;
    blossombestedges[b] = null;
    bestedge[b] = -1;
    unusedblossoms.add(b);
  }

  void augmentBlossom(int b, int v) {
    var t = v;
    while (blossomparent[t] != b) {
      t = blossomparent[t];
    }
    if (t >= nvertex) augmentBlossom(t, v);
    final childs = blossomchilds[b]!;
    final endps = blossomendps[b]!;
    final i = childs.indexOf(t);
    var j = i;
    final int jstep;
    final int endptrick;
    if (i.isOdd) {
      j -= childs.length;
      jstep = 1;
      endptrick = 0;
    } else {
      jstep = -1;
      endptrick = 1;
    }
    int at(List<int> list, int idx) => list[idx < 0 ? idx + list.length : idx];
    while (j != 0) {
      j += jstep;
      t = at(childs, j);
      final p = at(endps, j - endptrick) ^ endptrick;
      if (t >= nvertex) augmentBlossom(t, endpoint[p]);
      j += jstep;
      t = at(childs, j);
      if (t >= nvertex) augmentBlossom(t, endpoint[p ^ 1]);
      mate[endpoint[p]] = p ^ 1;
      mate[endpoint[p ^ 1]] = p;
    }
    blossomchilds[b] = [...childs.sublist(i), ...childs.sublist(0, i)];
    blossomendps[b] = [...endps.sublist(i), ...endps.sublist(0, i)];
    blossombase[b] = blossombase[blossomchilds[b]![0]];
  }

  void augmentMatching(int k) {
    final starts = [
      [edges[k].i, 2 * k + 1],
      [edges[k].j, 2 * k],
    ];
    for (final start in starts) {
      var s = start[0];
      var p = start[1];
      while (true) {
        final bs = inblossom[s];
        if (bs >= nvertex) augmentBlossom(bs, s);
        mate[s] = p;
        if (labelend[bs] == -1) break;
        final t = endpoint[labelend[bs]];
        final bt = inblossom[t];
        s = endpoint[labelend[bt]];
        final j = endpoint[labelend[bt] ^ 1];
        if (bt >= nvertex) augmentBlossom(bt, j);
        mate[j] = labelend[bt];
        p = labelend[bt] ^ 1;
      }
    }
  }

  // ---------------------------------------------------------------- 본 계산
  for (var stage = 0; stage < nvertex; stage++) {
    label.fillRange(0, label.length, 0);
    bestedge.fillRange(0, bestedge.length, -1);
    for (var b = nvertex; b < 2 * nvertex; b++) {
      blossombestedges[b] = null;
    }
    allowedge.fillRange(0, allowedge.length, false);
    queue.clear();
    for (var v = 0; v < nvertex; v++) {
      if (mate[v] == -1 && label[inblossom[v]] == 0) assignLabel(v, 1, -1);
    }

    var augmented = false;
    while (true) {
      while (queue.isNotEmpty && !augmented) {
        final v = queue.removeLast();
        for (final p in neighbend[v]) {
          final k = p ~/ 2;
          final w = endpoint[p];
          if (inblossom[v] == inblossom[w]) continue;
          var kslack = 0.0;
          if (!allowedge[k]) {
            kslack = slack(k);
            if (kslack <= 0) allowedge[k] = true;
          }
          if (allowedge[k]) {
            if (label[inblossom[w]] == 0) {
              assignLabel(w, 2, p ^ 1);
            } else if (label[inblossom[w]] == 1) {
              final base = scanBlossom(v, w);
              if (base >= 0) {
                addBlossom(base, k);
              } else {
                augmentMatching(k);
                augmented = true;
                break;
              }
            } else if (label[w] == 0) {
              label[w] = 2;
              labelend[w] = p ^ 1;
            }
          } else if (label[inblossom[w]] == 1) {
            final b = inblossom[v];
            if (bestedge[b] == -1 || kslack < slack(bestedge[b])) {
              bestedge[b] = k;
            }
          } else if (label[w] == 0) {
            if (bestedge[w] == -1 || kslack < slack(bestedge[w])) {
              bestedge[w] = k;
            }
          }
        }
      }
      if (augmented) break;

      var deltatype = -1;
      var delta = 0.0;
      var deltaedge = -1;
      var deltablossom = -1;

      if (!maxCardinality) {
        deltatype = 1;
        delta = dualvar.sublist(0, nvertex).reduce((a, b) => a < b ? a : b);
      }
      for (var v = 0; v < nvertex; v++) {
        if (label[inblossom[v]] == 0 && bestedge[v] != -1) {
          final d = slack(bestedge[v]);
          if (deltatype == -1 || d < delta) {
            delta = d;
            deltatype = 2;
            deltaedge = bestedge[v];
          }
        }
      }
      for (var b = 0; b < 2 * nvertex; b++) {
        if (blossomparent[b] == -1 && label[b] == 1 && bestedge[b] != -1) {
          final d = slack(bestedge[b]) / 2;
          if (deltatype == -1 || d < delta) {
            delta = d;
            deltatype = 3;
            deltaedge = bestedge[b];
          }
        }
      }
      for (var b = nvertex; b < 2 * nvertex; b++) {
        if (blossombase[b] >= 0 &&
            blossomparent[b] == -1 &&
            label[b] == 2 &&
            (deltatype == -1 || dualvar[b] < delta)) {
          delta = dualvar[b];
          deltatype = 4;
          deltablossom = b;
        }
      }
      if (deltatype == -1) {
        // maxCardinality일 때만 여기로 온다: 더 늘릴 수 없으니 마무리
        deltatype = 1;
        final minDual = dualvar
            .sublist(0, nvertex)
            .reduce((a, b) => a < b ? a : b);
        delta = minDual > 0 ? minDual : 0;
      }

      for (var v = 0; v < nvertex; v++) {
        if (label[inblossom[v]] == 1) {
          dualvar[v] -= delta;
        } else if (label[inblossom[v]] == 2) {
          dualvar[v] += delta;
        }
      }
      for (var b = nvertex; b < 2 * nvertex; b++) {
        if (blossombase[b] >= 0 && blossomparent[b] == -1) {
          if (label[b] == 1) {
            dualvar[b] += delta;
          } else if (label[b] == 2) {
            dualvar[b] -= delta;
          }
        }
      }

      if (deltatype == 1) {
        break;
      } else if (deltatype == 2) {
        allowedge[deltaedge] = true;
        var i = edges[deltaedge].i;
        if (label[inblossom[i]] == 0) i = edges[deltaedge].j;
        queue.add(i);
      } else if (deltatype == 3) {
        allowedge[deltaedge] = true;
        queue.add(edges[deltaedge].i);
      } else if (deltatype == 4) {
        expandBlossom(deltablossom, false);
      }
    }

    if (!augmented) break;

    for (var b = nvertex; b < 2 * nvertex; b++) {
      if (blossomparent[b] == -1 &&
          blossombase[b] >= 0 &&
          label[b] == 1 &&
          dualvar[b] == 0) {
        expandBlossom(b, true);
      }
    }
  }

  for (var v = 0; v < nvertex; v++) {
    if (mate[v] >= 0) mate[v] = endpoint[mate[v]];
  }
  return mate;
}

/// 완전 그래프(모두가 서로 짝이 될 수 있음)에서 점수 합이 최대인 짝짓기.
/// [weights]는 n×n 대칭 행렬. 홀수면 한 명이 남는다.
/// 반환: {'pairs': [[i, j], ...], 'leftover': 남은 학생 번호 또는 null}
/// (isolate로 넘기기 쉽게 기본 타입만 쓴다)
Map<String, dynamic> bestPairingOfCompleteGraph(List<List<double>> weights) {
  final n = weights.length;
  if (n < 2) return {'pairs': <List<int>>[], 'leftover': n == 1 ? 0 : null};

  // 점수(소수 첫째 자리)를 10배 해서 정수로 만들면 계산이 정확하다
  final edges = <WeightedEdge>[
    for (var i = 0; i < n; i++)
      for (var j = i + 1; j < n; j++)
        WeightedEdge(i, j, (weights[i][j] * 10).roundToDouble()),
  ];
  final mate = maxWeightMatching(edges, maxCardinality: true);

  final pairs = <List<int>>[];
  int? leftover;
  for (var v = 0; v < n; v++) {
    final m = v < mate.length ? mate[v] : -1;
    if (m == -1) {
      leftover = v;
    } else if (v < m) {
      pairs.add([v, m]);
    }
  }
  return {'pairs': pairs, 'leftover': leftover};
}
