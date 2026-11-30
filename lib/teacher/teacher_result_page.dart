// lib/teacher/teacher_result_page.dart
import 'package:flutter/material.dart';
import 'teacher_matching_logic.dart';

class TeacherResultPage extends StatelessWidget {
  final List<MatchPair> matchResults;

  const TeacherResultPage({super.key, required this.matchResults});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('룸메이트 최적 매칭 결과'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: matchResults.isEmpty
          ? const Center(
        child: Text(
          '매칭된 결과가 없습니다.',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      )
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 결과 안내 헤더
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '총 ${matchResults.length}개의 호실 매칭 완료',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    // 최종 확정 및 저장 로직 (필요시 구현)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('매칭 결과가 최종 확정되었습니다.')),
                    );
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('매칭 확정하기'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 매칭 카드 리스트
            Expanded(
              child: ListView.builder(
                itemCount: matchResults.length,
                itemBuilder: (context, index) {
                  final pair = matchResults[index];
                  final score = pair.compatibilityScore;

                  // 궁합 점수에 따른 색상 지정
                  Color scoreColor = Colors.green;
                  if (score < 70) scoreColor = Colors.orange;
                  if (score < 40) scoreColor = Colors.red;

                  return Card(
                    elevation: 3,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 호실 번호 및 궁합 점수 뱃지
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '제 ${index + 1}호실 매칭',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.indigo,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scoreColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: scoreColor),
                                ),
                                child: Text(
                                  '궁합 점수: $score점',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: scoreColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),

                          // 학생 1 vs 학생 2 정보 비교
                          Row(
                            children: [
                              Expanded(
                                child: _buildStudentInfoBox(pair.student1),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8.0),
                                child: Text(
                                  'VS',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _buildStudentInfoBox(pair.student2),
                              ),
                            ],
                          ),
                        ],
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

  // 개별 학생 정보 박스 위젯
  Widget _buildStudentInfoBox(StudentProfile student) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            student.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '학번: ${student.id}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const Divider(height: 12),
          Text(
            '취침: ${student.sleepTime}시 | 기상: ${student.wakeTime}시',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            '흡연 여부: ${student.smoking}',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}