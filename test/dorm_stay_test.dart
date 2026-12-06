import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_mate/services/dorm_stay_service.dart';

const _header =
    'timestamp,date,day_of_week,student_id,student_name,dorm,zone_name,'
    'event_type,latitude,longitude,is_in_dorm,stay_duration_min';

String _row(String time, String id, String zone, String type) {
  final inDorm = zone.startsWith('기숙사') ? '1' : '0';
  return '2026-03-0$time,2026-03-02,월,$id,학생,101동,$zone,$type,0,0,$inDorm,';
}

Map<String, List<double>> _parse(List<String> rows, {int days = 2}) =>
    parseDailyHours({
      'csv': [_header, ...rows].join('\n'),
      'start': '2026-03-02',
      'days': days,
    });

void main() {
  group('parseDailyHours', () {
    test('08~24시 안의 기숙사 체류만 날짜별로 센다', () {
      final hours = _parse([
        // 첫 기록이 기숙사 EXIT → 그 전까지 기숙사에 있었다고 본다 (08~09시 = 1시간)
        _row('2 09:00:00', 'A', '기숙사(101동)', 'EXIT'),
        _row('2 09:10:00', 'A', '강의동', 'ENTER'),
        _row('2 19:50:00', 'A', '강의동', 'EXIT'),
        // 20시에 들어와 다음 날 10시에 나감 → 첫날 4시간, 다음 날 08~10시 2시간 (밤 0~8시는 빼고)
        _row('2 20:00:00', 'A', '기숙사(101동)', 'ENTER'),
        _row('3 10:00:00', 'A', '기숙사(101동)', 'EXIT'),
      ]);
      expect(hours['A']![0], closeTo(5, 1e-9));
      expect(hours['A']![1], closeTo(2, 1e-9));
    });

    test('기숙사 EXIT가 빠지면 다른 곳에 들어간 시각에 나간 것으로 본다', () {
      final hours = _parse([
        _row('2 10:00:00', 'B', '기숙사(101동)', 'ENTER'),
        _row('2 13:00:00', 'B', '중앙도서관', 'ENTER'),
        _row('2 15:00:00', 'B', '중앙도서관', 'EXIT'),
      ]);
      expect(hours['B']![0], closeTo(3, 1e-9));
    });

    test('마지막에 기숙사 안이면 기간 끝까지 있던 것으로 본다', () {
      final hours = _parse([_row('2 22:00:00', 'C', '기숙사(101동)', 'ENTER')]);
      expect(hours['C'], [closeTo(2, 1e-9), closeTo(16, 1e-9)]);
    });

    test('BOM과 열 순서가 달라도 읽는다', () {
      const csv =
          '\uFEFFstudent_id,event_type,zone_name,timestamp,is_in_dorm\n'
          'D,ENTER,기숙사(101동),2026-03-02 12:00:00,1\n'
          'D,EXIT,기숙사(101동),2026-03-02 18:30:00,1';
      final hours = parseDailyHours({
        'csv': csv,
        'start': '2026-03-02',
        'days': 1,
      });
      expect(hours['D']![0], closeTo(6.5, 1e-9));
    });

    test('필요한 열이 없으면 FormatException', () {
      expect(
        () => parseDailyHours({
          'csv': 'student_id,timestamp\nA,2026-03-02 09:00:00',
          'start': '2026-03-02',
          'days': 1,
        }),
        throwsFormatException,
      );
    });

    test('실제 GPS 파일: 60명 모두 하루 0~16시간 안', () {
      final csv = File(DormStayService.eventsAsset).readAsStringSync();
      final hours = parseDailyHours({
        'csv': csv,
        'start': '2026-03-02',
        'days': DormStayService.semesterWeeks * 7,
      });
      expect(hours.length, 60);
      expect(hours.keys, contains('2026100001'));
      for (final daily in hours.values) {
        expect(daily.length, DormStayService.semesterWeeks * 7);
        for (final h in daily) {
          expect(h, inInclusiveRange(0, DormStayService.windowHours));
        }
      }
    });
  });
}
