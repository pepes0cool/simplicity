import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/community.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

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
    final author = _displayAuthor(post.authorName);
    final timeText = _relativeTime(post.createdAt);
    final hasImages = post.images.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1C1E22), Color(0xFF15171A)],
            ),
            borderRadius: BorderRadius.circular(AppRadii.xl),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.72)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        _authorInitial(author),
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (timeText.isNotEmpty)
                            Text(
                              timeText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (hasImages)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_library_outlined,
                              size: 12,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Text(
                              '${post.images.length}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  post.title.isEmpty ? 'Untitled Post' : post.title,
                  maxLines: hasImages ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                if (hasImages) ...[
                  const SizedBox(height: AppSpacing.xs),
                  _PostImagePreview(url: post.images.first),
                ],
                if (post.content.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    post.content.trim(),
                    maxLines: hasImages ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: Colors.white.withValues(alpha: 0.76),
                      height: 1.4,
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
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: AppColors.border.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.mode_comment_outlined,
                            color: AppColors.primary,
                            size: 14,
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
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.white60,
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

class _PostImagePreview extends StatelessWidget {
  final String url;

  const _PostImagePreview({required this.url});

  @override
  Widget build(BuildContext context) {
    return AppNetworkImage(
      imageUrl: url,
      width: double.infinity,
      height: 148,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      fallback: Container(
        height: 148,
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
        ),
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.white54,
            size: 20,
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

String _displayAuthor(String? value) {
  final author = (value ?? '').trim();
  if (author.isNotEmpty) return author;
  return 'Community user';
}

String _authorInitial(String author) {
  final clean = author.trim();
  if (clean.isEmpty) return 'C';
  return clean.substring(0, 1).toUpperCase();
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
