/// 프로필 항목에서 여러 화면·서비스가 함께 쓰는 값과 시간 변환 (순수 Dart)
library;

/// 생활습관 6항목. 중요도 순위의 기본 순서이자 AI에게 가중치를 줄 때의 항목 순서
const habitItems = ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도'];

// 저장된 습관 중요도 순서를 읽는다 (없거나 비어 있으면 기본 순서 habitItems)
List<String> readPriorities(dynamic raw) {
  // 목록이면 각 값을 글자로, 아니면 빈 목록
  final list = raw is List
      ? [for (final e in raw) e.toString()]
      : const <String>[];
  // 비어 있으면 기본 순서
  return list.isEmpty ? habitItems : list;
}

/// 그 요일에 수업이 없을 때 저장하는 값
const noClassText = '수업 없음';

/// 수업이 없는 요일인지 ('오전수업 없음'은 예전 버전에서 저장한 값)
bool isNoClass(String value) => value == noClassText || value == '오전수업 없음';

/// 요일 이름 (월요일부터)
// 짧은 이름 (표의 칸 제목 등)
const weekdayShort = ['월', '화', '수', '목', '금', '토', '일'];
// 긴 이름 (입력 화면의 줄 제목 등)
const weekdayLong = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];

// 숫자를 두 자리 글자로 (7 → '07')
String twoDigits(int n) => n.toString().padLeft(2, '0');

/// 시·분 → "HH:MM"
String formatHhmm(int hour, int minute) =>
    // 시와 분을 각각 두 자리로 만들어 ':'로 잇는다
    '${twoDigits(hour)}:${twoDigits(minute)}';

/// "HH:MM" → [시, 분]. 형식이 틀리면 null
List<int>? parseHhmm(String value) {
  // ':'를 기준으로 나눈다
  final parts = value.split(':');
  // 두 조각이 아니면 형식이 틀린 것
  if (parts.length != 2) return null;
  // 시 숫자
  final h = int.tryParse(parts[0]);
  // 분 숫자
  final m = int.tryParse(parts[1]);
  // 숫자가 아니거나 분이 0~59가 아니면 형식이 틀린 것
  if (h == null || m == null || m < 0 || m > 59) return null;
  // 시는 24로 나눈 나머지(24:00 → 0시)로 돌려준다
  return [h % 24, m];
}

// ---------------------------------------------------------------- 화면 표기 (나와 상대를 같은 말로)

/// 방 안 식사·통화: 'O'·'X'·'상관없음' → 허용·비허용·상관없음
String roomOptionLabel(String value) => switch (value) {
  // O는 허용
  'O' => '허용',
  // X는 비허용
  'X' => '비허용',
  // 그 밖은 상관없음
  _ => '상관없음',
};

/// 잠귀 예민: 'O' → 예민함, 그 밖 → 무던함
String lightSleeperLabel(String value) => value == 'O' ? '예민함' : '무던함';

/// 코골이: 'O' → 있음, 그 밖 → 없음
String snoringLabel(String value) => value == 'O' ? '있음' : '없음';

/// 요일별 첫 수업 한 칸 표기 (수업이 없으면 '없음')
String firstClassLabel(String value) =>
    // 수업 없음 값이면 '없음', 아니면 시간 그대로
    isNoClass(value) || value == '없음' ? '없음' : value;

/// "월 09:00, 화 없음, ..." 요약 문자열 → 월~금 첫 수업 5칸. 빠진 요일은 '-'
List<String> firstClassesFromSummary(String summary) {
  // 요일 → 표기 글자
  final byDay = <String, String>{};
  // 쉼표로 나눈 '월 09:00' 조각마다
  for (final part in summary.split(',')) {
    // 앞뒤 공백을 지우고 띄어쓰기로 나눈다 (['월', '09:00'])
    final words = part.trim().split(' ');
    // 요일과 값이 모두 있으면
    if (words.length >= 2) {
      // 요일을 키로, 나머지 글자를 칸 표기로 바꿔 저장한다
      byDay[words.first] = firstClassLabel(words.sublist(1).join(' '));
    }
  }
  // 월~금 순서로 5칸을 만들고, 없는 요일은 '-'
  return [for (final day in weekdayShort.take(5)) byDay[day] ?? '-'];
}
