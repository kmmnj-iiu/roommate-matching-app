// lib/teacher/teacher_dashboard_page.dart
import 'package:flutter/material.dart';
import 'teacher_matching_logic.dart';
import 'teacher_result_page.dart'; // 결과 페이지 임포트

class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key});

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  // 임시 미신청자 데이터 (추후 엑셀 파싱 데이터나 DB 데이터로 교체 가능)
  List<StudentProfile> unassignedStudents = [
    StudentProfile(id: '2022001', name: '김민수', sleepTime: 23, wakeTime: 7, smoking: '비흡연'),
    StudentProfile(id: '2022002', name: '박서준', sleepTime: 2, wakeTime: 9, smoking: '흡연'),
    StudentProfile(id: '2022003', name: '이지은', sleepTime: 23, wakeTime: 7, smoking: '비흡연'),
    StudentProfile(id: '2022004', name: '정도현', sleepTime: 1, wakeTime: 8, smoking: '비흡연'),
  ];

  bool isMatching = false;

  void _runAutoMatching() {
    setState(() {
      isMatching = true;
    });

    // 매칭 연산 시뮬레이션 (1초 딜레이 후 결과 화면으로 이동)
    Future.delayed(const Duration(seconds: 1), () {
      setState(() {
        isMatching = false;
      });

      // 최적 매칭 알고리즘 실행
      List<MatchPair> results = TeacherMatchingLogic.generateOptimalMatches(unassignedStudents);

      // 매칭 결과 페이지로 이동
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TeacherResultPage(matchResults: results),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('생활관 관리자 대시보드'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단 요약 카드
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSummaryItem('랜덤 매칭 대상', '${unassignedStudents.length}명', Colors.blue),
                    const VerticalDivider(thickness: 1),
                    _buildSummaryItem('상태', '매칭 대기중', Colors.orange),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 타이틀 및 버튼 영역
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '미신청자 목록',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isMatching ? null : _runAutoMatching,
                  icon: isMatching
                      ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                  )
                      : const Icon(Icons.auto_awesome),
                  label: Text(isMatching ? '매칭 분석 중...' : '자동 최적 매칭 실행'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 미신청자 리스트뷰
            Expanded(
              child: unassignedStudents.isEmpty
                  ? const Center(child: Text('매칭 대상자가 없습니다.'))
                  : ListView.builder(
                itemCount: unassignedStudents.length,
                itemBuilder: (context, index) {
                  final student = unassignedStudents[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.indigo.shade100,
                        child: Text(student.name[0]),
                      ),
                      title: Text('${student.name} (${student.id})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('취침: ${student.sleepTime}시 | 기상: ${student.wakeTime}시 | ${student.smoking}'),
                      trailing: const Chip(
                        label: Text('미신청', style: TextStyle(fontSize: 12)),
                        backgroundColor: Color(0xFFFFEBEE),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }
}