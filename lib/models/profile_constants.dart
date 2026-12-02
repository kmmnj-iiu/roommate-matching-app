/// 프로필 항목에서 여러 화면·서비스가 함께 쓰는 값과 시간 변환 (순수 Dart)
library;

/// 생활습관 6항목. 중요도 순위의 기본 순서이자 AI에게 가중치를 줄 때의 항목 순서
const habitItems = [
  '잠귀 예민도',
  '코골이 여부',
  '청소 빈도',
  '방 안 식사',
  '방 안 통화',
  '음주 빈도',
];

/// 그 요일에 수업이 없을 때 저장하는 값
const noClassText = '수업 없음';

/// 수업이 없는 요일인지 ('오전수업 없음'은 예전 버전에서 저장한 값)
bool isNoClass(String value) =>
    value == noClassText || value == '오전수업 없음';

/// 요일 이름 (월요일부터)
const weekdayShort = ['월', '화', '수', '목', '금', '토', '일'];
const weekdayLong = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];

String twoDigits(int n) => n.toString().padLeft(2, '0');

/// 시·분 → "HH:MM"
String formatHhmm(int hour, int minute) =>
    '${twoDigits(hour)}:${twoDigits(minute)}';

/// 분 → "HH:MM" (24시간을 넘으면 다음 날 시각으로)
String formatMinutes(int minutes) =>
    formatHhmm((minutes ~/ 60) % 24, minutes % 60);

/// "HH:MM" → [시, 분]. 형식이 틀리면 null
List<int>? parseHhmm(String value) {
  final parts = value.split(':');
  if (parts.length != 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || m < 0 || m > 59) return null;
  return [h % 24, m];
}

/// "HH:MM" → 정오(12:00) 이후 기준 분. 자정을 넘긴 시각은 다음 날로 센다
/// (예: 23:30 → 1410, 00:30 → 1470). 취침 시각처럼 자정을 넘길 수 있는 시각을 비교할 때 쓴다.
/// 형식이 틀리면 null
int? minutesFromNoon(String value) {
  final p = parseHhmm(value);
  if (p == null) return null;
  final h = p[0] < 12 ? p[0] + 24 : p[0];
  return h * 60 + p[1];
}

// ---------------------------------------------------------------- 화면 표기 (나와 상대를 같은 말로)

/// 방 안 식사·통화: 'O'·'X'·'상관없음' → 허용·비허용·상관없음
String roomOptionLabel(String value) => switch (value) {
  'O' => '허용',
  'X' => '비허용',
  _ => '상관없음',
};

/// 잠귀 예민: 'O' → 예민함, 그 밖 → 무던함
String lightSleeperLabel(String value) => value == 'O' ? '예민함' : '무던함';

/// 코골이: 'O' → 있음, 그 밖 → 없음
String snoringLabel(String value) => value == 'O' ? '있음' : '없음';

/// 요일별 첫 수업 한 칸 표기 (수업이 없으면 '없음')
String firstClassLabel(String value) =>
    isNoClass(value) || value == '없음' ? '없음' : value;

/// "월 09:00, 화 없음, ..." 요약 문자열 → 월~금 첫 수업 5칸. 빠진 요일은 '-'
List<String> firstClassesFromSummary(String summary) {
  final byDay = <String, String>{};
  for (final part in summary.split(',')) {
    final words = part.trim().split(' ');
    if (words.length >= 2) {
      byDay[words.first] = firstClassLabel(words.sublist(1).join(' '));
    }
  }
  return [for (final day in weekdayShort.take(5)) byDay[day] ?? '-'];
}
