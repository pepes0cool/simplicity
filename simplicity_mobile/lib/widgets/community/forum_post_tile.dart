import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/community.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';

class ForumPostTile extends StatelessWidget {
  final ForumPostItem post;
  final VoidCallback onTap;
  final VoidCallback? onLikeTap;
  final VoidCallback? onDislikeTap;
  final bool reactionBusy;

  const ForumPostTile({
    super.key,
    required this.post,
    required this.onTap,
    this.onLikeTap,
    this.onDislikeTap,
    this.reactionBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.xl),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title.isEmpty ? 'Untitled Post' : post.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                if (post.content.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    post.content.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _ReactionButton(
                      icon: Icons.thumb_up_alt_outlined,
                      count: post.likeCount,
                      selected: post.userReaction == CommunityReaction.like,
                      onTap: reactionBusy ? null : onLikeTap,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _ReactionButton(
                      icon: Icons.thumb_down_alt_outlined,
                      count: post.dislikeCount,
                      selected: post.userReaction == CommunityReaction.dislike,
                      onTap: reactionBusy ? null : onDislikeTap,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _metaLabel(
                          authorName: post.authorName,
                          createdAt: post.createdAt,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.mode_comment_outlined,
                      color: AppColors.primary,
                      size: 16,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      '${post.commentCount}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReactionButton extends StatelessWidget {
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  const _ReactionButton({
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = selected ? AppColors.primary : Colors.white70;
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.12)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '$count',
                style: AppTextStyles.caption.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _metaLabel({String? authorName, DateTime? createdAt}) {
  final author = (authorName ?? '').trim();
  final timeText = _relativeTime(createdAt);
  if (author.isEmpty && timeText.isEmpty) return 'Community';
  if (author.isEmpty) return timeText;
  if (timeText.isEmpty) return author;
  return '$author • $timeText';
}

String _relativeTime(DateTime? dateTime) {
  if (dateTime == null) return '';
  final diff = DateTime.now().difference(dateTime.toLocal());
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) {
    final minutes = diff.inMinutes;
    return minutes == 1 ? '1m ago' : '${minutes}m ago';
  }
  if (diff.inHours < 24) {
    final hours = diff.inHours;
    return hours == 1 ? '1h ago' : '${hours}h ago';
  }
  if (diff.inDays < 7) {
    final days = diff.inDays;
    return days == 1 ? 'Yesterday' : '${days}d ago';
  }
  final month = dateTime.month.toString().padLeft(2, '0');
  final day = dateTime.day.toString().padLeft(2, '0');
  return '$month/$day/${dateTime.year}';
}
