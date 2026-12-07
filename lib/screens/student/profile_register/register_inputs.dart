// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 공통 색상을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';

/// 내 정보 등록 단계들이 같이 쓰는 입력 조각

/// 단계 맨 위 제목 (큰 글씨 설정에서도 한 줄로, 넘치면 글자를 줄인다) + 있으면 한 줄 설명
class StepTitle extends StatelessWidget {
  // 제목
  final String title;
  // 설명 (없을 수 있음)
  final String? subtitle;

  // 생성자 (제목은 위치 인자)
  const StepTitle(this.title, {super.key, this.subtitle});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 세로 배치
    return Column(
      // 왼쪽 정렬
      crossAxisAlignment: CrossAxisAlignment.start,
      // 내용
      children: [
        // 넘치면 글자를 줄여 한 줄에 맞춘다
        FittedBox(
          // 작아지기만 하고 커지지는 않게
          fit: BoxFit.scaleDown,
          // 왼쪽 가운데 정렬
          alignment: Alignment.centerLeft,
          // 제목 글자
          child: Text(
            // 글자
            title,
            // 한 줄
            maxLines: 1,
            // 화면 제목 글자 모양
            style: const TextStyle(
              // 크기 22
              fontSize: 22,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
              // 줄 간격
              height: 1.32,
            ),
          ),
        ),
        // 설명이 있을 때만
        if (subtitle != null) ...[
          // 간격
          const SizedBox(height: 8),
          // 설명 글자
          Text(
            // 글자
            subtitle!,
            // 크기 14, 회색
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
        ],
        // 아래 간격
        const SizedBox(height: 20),
      ],
    );
  }
}

/// 입력 항목 이름 (기숙사 동, 흡연 여부, 방 안 식사 허용 …)
class FieldLabel extends StatelessWidget {
  // 이름 글자
  final String text;

  // 생성자
  const FieldLabel(this.text, {super.key});

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 글자
    return Text(
      // 이름
      text,
      // 크기 15, 굵게
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
  }
}

/// 드롭다운 (기숙사 동·흡연 여부): 둥근 회색 상자 + 왼쪽 아이콘
class RegisterDropdown extends StatelessWidget {
  // 지금 고른 값
  final String value;
  // 왼쪽 아이콘
  final IconData icon;
  // 값 → 보여줄 글자
  final Map<String, String> options;
  // 고르면 호출
  final ValueChanged<String> onChanged;

  // 생성자
  const RegisterDropdown({
    // 위젯 키
    super.key,
    // 값
    required this.value,
    // 아이콘
    required this.icon,
    // 선택지
    required this.options,
    // 변경 처리
    required this.onChanged,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 테두리 모양을 만드는 작은 함수 (색, 두께)
    OutlineInputBorder border(Color color, [double width = 1]) =>
        // 둥근 테두리
        OutlineInputBorder(
          // 반지름 14
          borderRadius: BorderRadius.circular(14),
          // 선 색과 두께
          borderSide: BorderSide(color: color, width: width),
        );
    // 입력칸 모양의 드롭다운
    return DropdownButtonFormField<String>(
      // 처음 값
      initialValue: value,
      // 가로를 꽉 채운다
      isExpanded: true,
      // 펼친 메뉴 최대 높이
      menuMaxHeight: 360,
      // 펼친 메뉴 모서리
      borderRadius: BorderRadius.circular(14),
      // 오른쪽 펼침 아이콘
      icon: const Icon(Icons.expand_more_rounded, color: AppColors.muted),
      // 입력칸 꾸미기
      decoration: InputDecoration(
        // 왼쪽 아이콘 (파랑)
        prefixIcon: Icon(icon, color: AppColors.blue),
        // 배경 채우기
        filled: true,
        // 배경색
        fillColor: AppColors.background,
        // 안쪽 여백
        contentPadding: const EdgeInsets.symmetric(
          // 좌우 14
          horizontal: 14,
          // 위아래 14
          vertical: 14,
        ),
        // 기본 테두리
        border: border(AppColors.border),
        // 입력 가능 테두리
        enabledBorder: border(AppColors.border),
        // 선택 중 테두리 (파랑, 두껍게)
        focusedBorder: border(AppColors.blue, 1.5),
      ),
      // 고른 값 글자 모양
      style: const TextStyle(
        // 크기 15
        fontSize: 15,
        // 굵게
        fontWeight: FontWeight.w700,
        // 기본 글자색
        color: AppColors.text,
      ),
      // 메뉴 항목들
      items: [
        // 선택지마다
        for (final e in options.entries)
          // 값과 글자로 항목 하나
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      // 고르면
      onChanged: (v) {
        // null이 아니면 알린다
        if (v != null) onChanged(v);
      },
    );
  }
}

/// 시각 한 줄: 아이콘 · 항목 이름 · 누르면 시각을 고르는 파란 상자
class TimePickerTile extends StatelessWidget {
  // 왼쪽 아이콘
  final IconData icon;
  // 항목 이름
  final String label;
  // 보여줄 시각 글자
  final String timeText;
  // 눌렀을 때 할 일
  final VoidCallback onTap;

  // 생성자
  const TimePickerTile({
    // 위젯 키
    super.key,
    // 아이콘
    required this.icon,
    // 이름
    required this.label,
    // 시각 글자
    required this.timeText,
    // 누름 처리
    required this.onTap,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가로 배치
    return Row(
      // 내용
      children: [
        // 아이콘 (파랑)
        Icon(icon, size: 20, color: AppColors.blue),
        // 간격
        const SizedBox(width: 8),
        // 남는 너비를 이름에
        Expanded(
          // 이름 글자
          child: Text(
            // 글자
            label,
            // 크기 15, 굵게
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        // 간격
        const SizedBox(width: 8),
        // 좁으면 줄어들 수 있게
        Flexible(
          // 누를 수 있는 영역
          child: InkWell(
            // 누름 효과 모서리
            borderRadius: BorderRadius.circular(12),
            // 누르면
            onTap: onTap,
            // 파란 상자
            child: Container(
              // 안쪽 여백
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              // 꾸미기
              decoration: BoxDecoration(
                // 연한 파랑 배경
                color: AppColors.lightBlue,
                // 둥근 모서리
                borderRadius: BorderRadius.circular(12),
              ),
              // 시각 + 연필 아이콘
              child: Row(
                // 내용만큼만 차지
                mainAxisSize: MainAxisSize.min,
                // 내용
                children: [
                  // 좁으면 줄어들 수 있게
                  Flexible(
                    // 넘치면 글자를 줄인다
                    child: FittedBox(
                      // 작아지기만
                      fit: BoxFit.scaleDown,
                      // 시각 글자
                      child: Text(
                        // 글자
                        timeText,
                        // 글자 모양
                        style: const TextStyle(
                          // 크기 16
                          fontSize: 16,
                          // 아주 굵게
                          fontWeight: FontWeight.w800,
                          // 파랑
                          color: AppColors.blue,
                        ),
                      ),
                    ),
                  ),
                  // 간격
                  const SizedBox(width: 6),
                  // 연필 아이콘
                  const Icon(
                    // 모양
                    Icons.edit_outlined,
                    // 크기
                    size: 16,
                    // 파랑
                    color: AppColors.blue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 주당 횟수 한 줄: 항목 이름 · [-] 주 N회 [+] (0~7회)
class CounterRow extends StatelessWidget {
  // 항목 이름
  final String label;
  // 지금 횟수
  final int value;
  // 바뀌면 호출
  final ValueChanged<int> onChanged;

  // 생성자
  const CounterRow({
    // 위젯 키
    super.key,
    // 이름
    required this.label,
    // 횟수
    required this.value,
    // 변경 처리
    required this.onChanged,
  });

  // 그린다
  @override
  Widget build(BuildContext context) {
    // 가로 배치
    return Row(
      // 내용
      children: [
        // 남는 너비를 이름에
        Expanded(
          // 이름 글자
          child: Text(
            // 글자
            label,
            // 크기 15, 굵게
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        // - 횟수 + 묶음
        Row(
          // 내용만큼만
          mainAxisSize: MainAxisSize.min,
          // 내용
          children: [
            // 빼기 버튼
            IconButton(
              // 촘촘하게
              visualDensity: VisualDensity.compact,
              // - 아이콘
              icon: const Icon(Icons.remove_circle_outline),
              // 0보다 크면 1 줄이고, 0이면 비활성
              onPressed: value > 0 ? () => onChanged(value - 1) : null,
            ),
            // 횟수 글자
            Text(
              // '주 N회'
              '주 $value회',
              // 크기 15, 굵게
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            // 더하기 버튼
            IconButton(
              // 촘촘하게
              visualDensity: VisualDensity.compact,
              // + 아이콘
              icon: const Icon(Icons.add_circle_outline),
              // 7보다 작으면 1 늘리고, 7이면 비활성
              onPressed: value < 7 ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// 시계 모양으로 시각을 고르는 창 (앱 파란색). 고르면 [onSelected]를 부른다
Future<void> pickTime(
  // 창을 띄울 화면
  BuildContext context, {
  // 처음 보여줄 시각
  required TimeOfDay initial,
  // 고른 뒤 할 일
  required ValueChanged<TimeOfDay> onSelected,
}) async {
  // 시각 선택 창을 띄우고 결과를 기다린다 (취소하면 null)
  final picked = await showTimePicker(
    // 화면
    context: context,
    // 처음 시각
    initialTime: initial,
    // 시계 모양으로 시작
    initialEntryMode: TimePickerEntryMode.dial,
    // 창의 색을 앱 색으로 바꾼다
    builder: (context, child) {
      // 테마를 덮어쓴다
      return Theme(
        // 지금 테마를 복사해서
        data: Theme.of(context).copyWith(
          // 색 구성
          colorScheme: const ColorScheme.light(
            // 주 색: 파랑
            primary: AppColors.blue,
            // 주 색 위 글자: 흰색
            onPrimary: Colors.white,
            // 표면 위 글자: 기본색
            onSurface: AppColors.text,
          ),
        ),
        // 원래 창
        child: child!,
      );
    },
  );
  // 시각을 골랐으면
  if (picked != null) {
    // 알린다
    onSelected(picked);
  }
}
