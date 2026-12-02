import 'package:flutter/material.dart';

import 'package:dorm_mate/screens/student/recommendation_detail_sheet.dart';
import 'package:dorm_mate/screens/student/request_actions.dart';
import 'package:dorm_mate/services/ai_matching_service.dart';
import 'package:dorm_mate/services/error_messages.dart';
import 'package:dorm_mate/services/user_storage_service.dart';
import 'package:dorm_mate/ui/clean_ui.dart';
import 'package:dorm_mate/models/student_models.dart';

class ResultScreen extends StatefulWidget {
  final AiMatchResponse response;

  /// 내 프로필 (상세 비교의 '나' 쪽)
  final RegisteredUserProfile me;

  const ResultScreen({super.key, required this.response, required this.me});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Set<String> _likedIds = {}; // 내가 신청한 상대 학번

  @override
  void initState() {
    super.initState();
    _loadLikes();
  }

  Future<void> _loadLikes() async {
    try {
      final liked = await UserStorageService.getLikedRoommates();
      if (!mounted) return;
      setState(() => _likedIds = liked);
    } catch (e) {
      // 신청 표시(하트)만 못 불러온 것이라 화면은 그대로 두고 안내만 한다
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('신청 내역을 불러오지 못했어요. ${friendlyError(e)}')),
      );
    }
  }

  Future<void> _toggleLike(String candidateId, String candidateName) async {
    final wasLiked = _likedIds.contains(candidateId);
    final Set<String>? updated;
    try {
      updated = await toggleRoommateRequest(
        context,
        targetId: candidateId,
        targetName: candidateName,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      return;
    }
    if (!mounted || updated == null) return;
    setState(() => _likedIds = updated!);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: wasLiked ? AppColors.text : AppColors.blue,
          content: Row(
            children: [
              Icon(
                wasLiked ? Icons.heart_broken_rounded : Icons.favorite_rounded,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  wasLiked
                      ? '$candidateName님에게 보낸 룸메이트 신청을 취소했어요.'
                      : '$candidateName님에게 룸메이트 신청을 보냈어요!',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.response.recommendations;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: const Text(
          '추천 결과',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        actions: [
          if (_likedIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.dangerLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        size: 14,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '신청 ${_likedIds.length}명',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'AI 추천 룸메이트 TOP ${list.length}',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '카드를 누르면 추천 이유와 상세 비교를 볼 수 있어요.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          if (UserStorageService.useSeedData) ...[
            const SizedBox(height: 10),
            const WarningBanner(
              '테스트 모드',
              fontSize: 12.5,
              padding: 12,
              radius: 12,
            ),
          ],
          const SizedBox(height: 14),
          if (list.isEmpty)
            const WhitePanel(
              child: Text(
                '같은 기숙사 동과 흡연 여부가 일치하는 후보를 찾지 못했습니다.',
                style: TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ),
          for (int i = 0; i < list.length; i++) ...[
            _RankCard(
              rank: i + 1,
              item: list[i],
              isLiked: _likedIds.contains(list[i].profile.studentId),
              onToggleLike: () => _toggleLike(
                list[i].profile.studentId,
                list[i].profile.name,
              ),
              onTap: () => _openDetail(list[i], i + 1),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  // 카드를 누르면 상세 시트를 연다 (신청 상태는 이 화면이 관리)
  void _openDetail(AiRecommendation item, int rank) {
    final id = item.profile.studentId;
    showRecommendationDetail(
      context,
      item: item,
      rank: rank,
      me: widget.me,
      myStayLabel: widget.response.myStayLabel,
      isLiked: () => _likedIds.contains(id),
      onToggleLike: () => _toggleLike(id, item.profile.name),
    );
  }
}

/// 추천 순위 한 줄 카드: 점수 게이지 · 이름 · 한 줄 이유 · 생활 요약 · 신청 버튼.
/// 다섯 명이 한 화면에 들어오도록 작게 만들고, 자세한 내용은 눌러서 보는 상세 화면에 둔다.
class _RankCard extends StatelessWidget {
  final int rank;
  final AiRecommendation item;
  final bool isLiked;
  final VoidCallback onToggleLike;
  final VoidCallback onTap;

  const _RankCard({
    required this.rank,
    required this.item,
    required this.isLiked,
    required this.onToggleLike,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = item.profile;
    final top = rank == 1;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: top ? AppColors.blue : AppColors.border,
          width: top ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              ScoreRing(score: item.totalScore),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: top ? AppColors.blue : AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$rank위',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: top ? Colors.white : AppColors.blue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profileSummary(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (p.isSample)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '샘플',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: isLiked ? '신청 취소' : '룸메 신청',
                  onPressed: onToggleLike,
                  icon: Icon(
                    isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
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
