// Flutter 기본 위젯을 가져온다
import 'package:flutter/material.dart';

// 추천 상세 시트를 가져온다
import 'package:dorm_mate/screens/student/recommendation_detail_sheet.dart';
// 신청 보내기/취소 공용 함수를 가져온다
import 'package:dorm_mate/screens/student/request_actions.dart';
// 오류 문구 함수를 가져온다
import 'package:dorm_mate/services/error_messages.dart';
// 학생 데이터 서비스를 가져온다
import 'package:dorm_mate/services/user_storage_service.dart';
// 공통 색상·위젯을 가져온다
import 'package:dorm_mate/ui/clean_ui.dart';
// 순위 배지 등 상세 조각을 가져온다
import 'package:dorm_mate/ui/detail_widgets.dart';
// 내 프로필 모델을 가져온다
import 'package:dorm_mate/models/student_models.dart';
// 추천 결과 모델을 가져온다
import 'package:dorm_mate/models/recommendation.dart';

// AI 추천 TOP 5 결과 화면
class ResultScreen extends StatefulWidget {
  // AI 추천 결과
  final AiMatchResponse response;

  /// 내 프로필 (상세 비교의 '나' 쪽)
  final RegisteredUserProfile me;

  // 생성자
  const ResultScreen({super.key, required this.response, required this.me});

  // 상태 객체를 만든다
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

// 결과 화면의 상태
class _ResultScreenState extends State<ResultScreen> {
  // 신청한 학번들 (하트 표시)
  Set<String> _likedIds = {}; // 내가 신청한 상대 학번

  // 처음 만들어질 때
  @override
  void initState() {
    // 부모 초기화
    super.initState();
    // 내가 신청한 목록을 불러온다
    _loadLikes();
  }

  // 내가 신청한 학번 목록 불러오기
  Future<void> _loadLikes() async {
    // 시도
    try {
      // 서버에서 읽기
      final liked = await UserStorageService.getLikedRoommates();
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 하트 표시 갱신
      setState(() => _likedIds = liked);
    } catch (e) {
      // 신청 표시(하트)만 못 불러온 것이라 화면은 그대로 두고 안내만 한다
      if (!mounted) return;
      // 아래 알림
      showAppSnack(context, '신청 내역을 불러오지 못했어요. ${friendlyError(e)}');
    }
  }

  // 하트(신청) 버튼을 눌렀을 때
  Future<void> _toggleLike(String candidateId, String candidateName) async {
    // 누르기 전에 신청한 상태였는지
    final wasLiked = _likedIds.contains(candidateId);
    // 바뀐 신청 목록
    final Set<String>? updated;
    // 시도
    try {
      // 신청 보내기/취소 (수락된 신청이면 확인 창)
      updated = await toggleRoommateRequest(
        // 화면
        context,
        // 상대 학번
        targetId: candidateId,
        // 상대 닉네임
        targetName: candidateName,
      );
      // 실패하면
    } catch (e) {
      // 화면이 닫혔으면 멈춘다
      if (!mounted) return;
      // 오류 알림
      showAppSnack(context, friendlyError(e));
      // 끝
      return;
    }
    // 화면이 닫혔거나 확인 창에서 그만뒀으면 멈춘다
    if (!mounted || updated == null) return;
    // 하트 표시 갱신
    setState(() => _likedIds = updated!);

    // 하트 모양 알림을 띄운다
    ScaffoldMessenger.of(context)
      // 떠 있는 알림 닫기
      ..hideCurrentSnackBar()
      // 새 알림
      ..showSnackBar(
        // 알림 모양
        SnackBar(
          // 떠 있는 카드 모양
          behavior: SnackBarBehavior.floating,
          // 2초 동안
          duration: const Duration(seconds: 2),
          // 둥근 모서리
          shape: RoundedRectangleBorder(
            // 반지름 12
            borderRadius: BorderRadius.circular(12),
          ),
          // 취소면 진한 색, 신청이면 파랑
          backgroundColor: wasLiked ? AppColors.text : AppColors.blue,
          // 아이콘 + 글자
          content: Row(
            // 내용
            children: [
              // 하트 아이콘
              Icon(
                // 취소면 깨진 하트, 신청이면 꽉 찬 하트
                wasLiked ? Icons.heart_broken_rounded : Icons.favorite_rounded,
                // 흰색
                color: Colors.white,
                // 크기
                size: 18,
              ),
              // 간격
              const SizedBox(width: 8),
              // 남는 너비
              Expanded(
                // 글자
                child: Text(
                  // 취소/신청 문구
                  wasLiked ? '신청을 취소했어요.' : '신청을 보냈어요!',
                  // 글자 모양
                  style: const TextStyle(
                    // 조금 굵게
                    fontWeight: FontWeight.w600,
                    // 흰색
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  // 화면을 그린다
  @override
  Widget build(BuildContext context) {
    // 추천 목록
    final list = widget.response.recommendations;

    // 기본 화면 틀
    return Scaffold(
      // 위쪽 바
      appBar: AppBar(
        // 제목 왼쪽 간격
        titleSpacing: 8,
        // 앱 로고 + 이름
        title: const AppBrandTitle(),
        // 오른쪽
        actions: [
          // 신청한 사람이 있으면
          if (_likedIds.isNotEmpty)
            // 오른쪽 여백
            Padding(
              // 오른쪽 16
              padding: const EdgeInsets.only(right: 16),
              // 세로 가운데
              child: Center(
                // '신청 n명' 알약
                child: Container(
                  // 안쪽 여백
                  padding: const EdgeInsets.symmetric(
                    // 좌우 10
                    horizontal: 10,
                    // 위아래 5
                    vertical: 5,
                  ),
                  // 꾸미기
                  decoration: BoxDecoration(
                    // 연한 빨강
                    color: AppColors.dangerLight,
                    // 완전히 둥글게
                    borderRadius: BorderRadius.circular(99),
                  ),
                  // 아이콘 + 글자
                  child: Row(
                    // 내용만큼
                    mainAxisSize: MainAxisSize.min,
                    // 내용
                    children: [
                      // 하트 아이콘
                      const Icon(
                        // 모양
                        Icons.favorite_rounded,
                        // 크기
                        size: 14,
                        // 빨강
                        color: AppColors.danger,
                      ),
                      // 간격
                      const SizedBox(width: 4),
                      // 신청 수
                      Text(
                        // '신청 n명'
                        '신청 ${_likedIds.length}명',
                        // 글자 모양
                        style: const TextStyle(
                          // 크기 13
                          fontSize: 13,
                          // 굵게
                          fontWeight: FontWeight.w700,
                          // 빨강
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      // 본문 스크롤 목록
      body: ListView(
        // 여백
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        // 내용
        children: [
          // 화면 제목
          Text(
            // 'AI 추천 룸메이트 TOP n'
            'AI 추천 룸메이트 TOP ${list.length}',
            // 화면 제목 글자 모양
            style: const TextStyle(
              // 크기 22
              fontSize: 22,
              // 아주 굵게
              fontWeight: FontWeight.w800,
              // 기본 글자색
              color: AppColors.text,
            ),
          ),
          // 간격
          const SizedBox(height: 4),
          // 안내
          const Text(
            // 글자
            '카드를 누르면 자세히 볼 수 있어요.',
            // 크기 14, 회색
            style: TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          // 간격
          const SizedBox(height: 14),
          // 추천이 없으면
          if (list.isEmpty)
            // 안내 카드
            const WhitePanel(
              // 글자
              child: Text(
                // 문구
                '조건이 맞는 후보가 없어요.',
                // 크기 15, 회색
                style: TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ),
          // 추천마다
          for (int i = 0; i < list.length; i++) ...[
            // 순위 카드
            _RankCard(
              // 순위 (1부터)
              rank: i + 1,
              // 추천 항목
              item: list[i],
              // 신청했는지
              isLiked: _likedIds.contains(list[i].profile.studentId),
              // 하트를 누르면
              onToggleLike: () => _toggleLike(
                // 학번
                list[i].profile.studentId,
                // 닉네임
                list[i].profile.displayName,
              ),
              // 카드를 누르면 상세
              onTap: () => _openDetail(list[i], i + 1),
            ),
            // 간격
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  // 카드를 누르면 상세 시트를 연다 (신청 상태는 이 화면이 관리)
  void _openDetail(AiRecommendation item, int rank) {
    // 후보 학번
    final id = item.profile.studentId;
    // 상세 시트 열기
    showRecommendationDetail(
      // 화면
      context,
      // 추천 항목
      item: item,
      // 순위
      rank: rank,
      // 내 프로필
      me: widget.me,
      // 내 체류 표시
      myStayLabel: widget.response.myStayLabel,
      // 신청했는지 묻는 함수 (시트 안에서 바뀌어도 최신 값)
      isLiked: () => _likedIds.contains(id),
      // 시트 안 하트 버튼
      onToggleLike: () => _toggleLike(id, item.profile.displayName),
    );
  }
}

/// 추천 순위 한 줄 카드: 점수 게이지 · 이름 · 한 줄 이유 · 생활 요약 · 신청 버튼.
/// 다섯 명이 한 화면에 들어오도록 작게 만들고, 자세한 내용은 눌러서 보는 상세 화면에 둔다.
class _RankCard extends StatelessWidget {
  // 순위
  final int rank;
  // 추천 항목
  final AiRecommendation item;
  // 신청했는지
  final bool isLiked;
  // 하트 누름
  final VoidCallback onToggleLike;
  // 카드 누름
  final VoidCallback onTap;

  // 생성자
  const _RankCard({
    // 순위
    required this.rank,
    // 항목
    required this.item,
    // 신청 여부
    required this.isLiked,
    // 하트 처리
    required this.onToggleLike,
    // 카드 처리
    required this.onTap,
  });

  // 카드를 그린다
  @override
  Widget build(BuildContext context) {
    // 후보 프로필
    final p = item.profile;
    // 1위인지 (파란 테두리)
    final top = rank == 1;

    // 누름 효과를 위한 Material
    return Material(
      // 흰 배경
      color: Colors.white,
      // 카드 모양
      shape: RoundedRectangleBorder(
        // 둥근 모서리
        borderRadius: BorderRadius.circular(18),
        // 테두리
        side: BorderSide(
          // 1위는 파랑, 아니면 연한 회색
          color: top ? AppColors.blue : AppColors.border,
          // 1위는 조금 두껍게
          width: top ? 1.5 : 1,
        ),
      ),
      // 물결이 밖으로 안 나가게
      clipBehavior: Clip.antiAlias,
      // 누를 수 있는 영역
      child: InkWell(
        // 누르면 상세
        onTap: onTap,
        // 안쪽 여백
        child: Padding(
          // 여백 값
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          // 가로 배치
          child: Row(
            // 내용
            children: [
              // 원형 점수 게이지
              ScoreRing(score: item.totalScore),
              // 간격
              const SizedBox(width: 12),
              // 가운데 글자 영역
              Expanded(
                // 세로 배치
                child: Column(
                  // 왼쪽 정렬
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 내용
                  children: [
                    // 순위 배지 + 이름
                    Row(
                      // 내용
                      children: [
                        // 순위 배지
                        RankBadge(rank: rank),
                        // 간격
                        const SizedBox(width: 6),
                        // 이름 (좁으면 줄어듦)
                        Flexible(
                          // 닉네임
                          child: Text(
                            // 글자
                            p.displayName,
                            // 한 줄
                            maxLines: 1,
                            // 넘치면 ...
                            overflow: TextOverflow.ellipsis,
                            // 글자 모양
                            style: const TextStyle(
                              // 크기 16
                              fontSize: 16,
                              // 아주 굵게
                              fontWeight: FontWeight.w800,
                              // 기본 글자색
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    // 간격
                    const SizedBox(height: 4),
                    // 추천 이유 한 줄
                    Text(
                      // 이유
                      item.reason,
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 13
                        fontSize: 13,
                        // 기본 글자색
                        color: AppColors.text,
                      ),
                    ),
                    // 간격
                    const SizedBox(height: 2),
                    // 생활 요약 한 줄
                    Text(
                      // 요약 글자
                      profileSummary(p),
                      // 한 줄
                      maxLines: 1,
                      // 넘치면 ...
                      overflow: TextOverflow.ellipsis,
                      // 글자 모양
                      style: const TextStyle(
                        // 크기 12
                        fontSize: 12,
                        // 회색
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              // 하트 버튼
              IconButton(
                // 길게 누르면 나오는 설명
                tooltip: isLiked ? '신청 취소' : '룸메 신청',
                // 누르면 신청/취소
                onPressed: onToggleLike,
                // 하트 아이콘
                icon: Icon(
                  // 신청했으면 꽉 찬 하트, 아니면 빈 하트
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  // 신청했으면 빨강, 아니면 회색
                  color: isLiked ? AppColors.danger : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
