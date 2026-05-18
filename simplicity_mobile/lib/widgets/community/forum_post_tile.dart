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
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLikeTap;
  final VoidCallback? onDislikeTap;
  final bool reactionBusy;

  const ForumPostTile({
    super.key,
    required this.post,
    required this.onTap,
    this.onAuthorTap,
    this.onLikeTap,
    this.onDislikeTap,
    this.reactionBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    final author = _displayAuthor(post.authorName);
    final officialLabel = _officialLabel(
      isOfficialAccount: post.isOfficialAccount,
      officialLabel: post.officialLabel,
    );
    final timeText = _relativeTime(post.createdAt);
    final hasImages = post.images.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.xxl),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF202329), Color(0xFF14161A)],
            ),
            borderRadius: BorderRadius.circular(AppRadii.xxl),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.72)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: onAuthorTap,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              _AuthorAvatar(
                                author: author,
                                imageUrl: post.authorProfilePictureUrl,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            author,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodyStrong
                                                .copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.92),
                                                  fontSize: 14,
                                                ),
                                          ),
                                        ),
                                        if (officialLabel != null) ...[
                                          const SizedBox(width: AppSpacing.xxs),
                                          _OfficialBadge(
                                            label: officialLabel,
                                            badgeStyle: post.officialBadgeStyle,
                                          ),
                                        ],
                                      ],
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
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (hasImages) _PhotoCountPill(count: post.images.length),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  post.title.isEmpty ? 'Untitled Post' : post.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    height: 1.2,
                  ),
                ),
                if (post.content.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    post.content.trim(),
                    maxLines: hasImages ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                      height: 1.38,
                    ),
                  ),
                ],
                if (hasImages) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _PostImageGrid(postId: post.id, urls: post.images),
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
                    _CommentPill(count: post.commentCount),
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

class _AuthorAvatar extends StatelessWidget {
  final String author;
  final String? imageUrl;

  const _AuthorAvatar({required this.author, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: AppNetworkImage(
          imageUrl: url,
          width: 38,
          height: 38,
          fallback: _InitialAvatar(author: author),
        ),
      );
    }
    return _InitialAvatar(author: author);
  }
}

class _InitialAvatar extends StatelessWidget {
  final String author;

  const _InitialAvatar({required this.author});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.16),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
      ),
      child: Text(
        _authorInitial(author),
        style: AppTextStyles.caption.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _PhotoCountPill extends StatelessWidget {
  final int count;

  const _PhotoCountPill({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.55)),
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
            '$count',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentPill extends StatelessWidget {
  final int count;

  const _CommentPill({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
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
            '$count',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfficialBadge extends StatelessWidget {
  final String label;
  final String? badgeStyle;

  const _OfficialBadge({required this.label, required this.badgeStyle});

  @override
  Widget build(BuildContext context) {
    final colors = _officialBadgeColors(badgeStyle);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: colors.$2),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.caption.copyWith(
          color: colors.$3,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _PostImageGrid extends StatelessWidget {
  final int postId;
  final List<String> urls;

  const _PostImageGrid({required this.postId, required this.urls});

  @override
  Widget build(BuildContext context) {
    final visible = urls.take(4).toList(growable: false);
    final extraCount = urls.length - visible.length;
    final crossAxisCount = visible.length == 1 ? 1 : 2;
    final height = visible.length == 1 ? 206.0 : 216.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: SizedBox(
        height: height,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: visible.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: AppSpacing.xxs,
            crossAxisSpacing: AppSpacing.xxs,
            childAspectRatio: visible.length == 1 ? 16 / 9 : 1.32,
          ),
          itemBuilder: (context, index) => GestureDetector(
            onTap: () => _openImagePreview(context, postId, urls, index),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: _imageHeroTag(postId, index),
                  child: AppNetworkImage(
                    imageUrl: visible[index],
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: BorderRadius.zero,
                    fallback: _ImageFallback(compact: visible.length > 1),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.16),
                        ],
                      ),
                    ),
                  ),
                ),
                if (index == visible.length - 1 && extraCount > 0)
                  Container(
                    color: Colors.black.withValues(alpha: 0.52),
                    alignment: Alignment.center,
                    child: Text(
                      '+$extraCount',
                      style: AppTextStyles.bodyStrong.copyWith(
                        color: Colors.white,
                        fontSize: 24,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImagePreviewScreen extends StatefulWidget {
  final int postId;
  final List<String> urls;
  final int initialIndex;

  const _ImagePreviewScreen({
    required this.postId,
    required this.urls,
    required this.initialIndex,
  });

  @override
  State<_ImagePreviewScreen> createState() => _ImagePreviewScreenState();
}

class _ImagePreviewScreenState extends State<_ImagePreviewScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.urls.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                return Center(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Hero(
                      tag: _imageHeroTag(widget.postId, index),
                      child: AppNetworkImage(
                        imageUrl: widget.urls[index],
                        width: double.infinity,
                        height: double.infinity,
                        fallback: const _ImageFallback(),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: AppSpacing.sm,
              left: AppSpacing.sm,
              child: IconButton.filled(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            if (widget.urls.length > 1)
              Positioned(
                top: AppSpacing.md,
                right: AppSpacing.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    '${_currentIndex + 1}/${widget.urls.length}',
                    style: AppTextStyles.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  final bool compact;

  const _ImageFallback({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel,
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.white54,
          size: compact ? 18 : 22,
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
          : AppColors.surface.withValues(alpha: 0.34),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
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

void _openImagePreview(
  BuildContext context,
  int postId,
  List<String> urls,
  int initialIndex,
) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      barrierColor: Colors.black,
      pageBuilder: (context, animation, secondaryAnimation) =>
          _ImagePreviewScreen(
            postId: postId,
            urls: urls,
            initialIndex: initialIndex,
          ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

String _imageHeroTag(int postId, int index) =>
    'forum-post-$postId-image-$index';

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

String? _officialLabel({
  required bool isOfficialAccount,
  required String? officialLabel,
}) {
  if (!isOfficialAccount) return null;
  final trimmed = officialLabel?.trim();
  if (trimmed == null || trimmed.isEmpty) return 'Official';
  return trimmed;
}

(Color, Color, Color) _officialBadgeColors(String? badgeStyle) {
  switch (badgeStyle?.trim().toLowerCase()) {
    case 'nutrition':
      return (
        const Color(0x2217C964),
        const Color(0x6632D583),
        const Color(0xFFA7F3D0),
      );
    case 'featured':
      return (
        const Color(0x22F5A524),
        const Color(0x66F5A524),
        const Color(0xFFF8D58B),
      );
    default:
      return (
        AppColors.primary.withValues(alpha: 0.16),
        AppColors.primary.withValues(alpha: 0.55),
        AppColors.primary,
      );
  }
}

String _relativeTime(DateTime? dateTime) {
  if (dateTime == null) return '';
  final local = dateTime.toLocal();
  final diff = DateTime.now().difference(local);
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
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$month/$day/${local.year}';
}
