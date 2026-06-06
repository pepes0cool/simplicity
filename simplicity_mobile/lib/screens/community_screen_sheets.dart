part of 'community_screen.dart';

class _CreatePostSheet extends StatefulWidget {
  final String forumName;
  final Future<ForumPostItem?> Function(
    String title,
    String content,
    List<String> images,
  )
  onSubmit;

  const _CreatePostSheet({required this.forumName, required this.onSubmit});

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  List<XFile> _selectedImages = const [];
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_submitting) return;
    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _selectedImages = [..._selectedImages, ...picked];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to open image picker right now.';
      });
    }
  }

  void _removeSelectedImage(XFile file) {
    if (_submitting) return;
    setState(() {
      _selectedImages = _selectedImages
          .where((item) => item.path != file.path)
          .toList(growable: false);
    });
  }

  Future<List<String>> _uploadPostImages() async {
    if (_selectedImages.isEmpty) return const [];

    final uploaded = <String>[];
    for (var i = 0; i < _selectedImages.length; i++) {
      final image = _selectedImages[i];
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) continue;

      final fallbackName =
          'community_post_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
      final filename = image.name.trim().isEmpty ? fallbackName : image.name;
      final fileType = ApiService.guessImageMimeType(filename);
      final upload = await ApiService.requestUploadUrl(
        filename: filename,
        fileType: fileType,
        uploadType: 'community_post',
      );
      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        fileType: fileType,
      );
      uploaded.add(upload.publicUrl);
    }
    return uploaded.toList(growable: false);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    if (title.isEmpty || content.isEmpty) {
      setState(() {
        _errorMessage = 'Title and content are required.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final imageUrls = await _uploadPostImages();
      await widget.onSubmit(title, content, imageUrls);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Unable to create post right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.sheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xxxl),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'New Post',
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Forum: ${widget.forumName}',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: AppSpacing.md),
            _InputField(
              controller: _titleController,
              hintText: 'Title',
              minLines: 1,
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.sm),
            _InputField(
              controller: _contentController,
              hintText: 'Write your post...',
              minLines: 4,
              maxLines: 7,
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _submitting ? null : _pickImages,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: Colors.white70,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(
                  _selectedImages.isEmpty
                      ? 'Attach images'
                      : '${_selectedImages.length} image(s) selected',
                ),
              ),
            ),
            if (_selectedImages.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _selectedImages
                    .map(
                      (file) => Container(
                        constraints: const BoxConstraints(maxWidth: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                          border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.image_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Flexible(
                              child: Text(
                                file.name,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            GestureDetector(
                              onTap: () => _removeSelectedImage(file),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _errorMessage!,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _submitting ? null : _submit,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Create post',
                        style: TextStyle(
                          fontFamily: 'Barlow',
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

class _PostCommentsSheet extends StatefulWidget {
  final ForumPostItem post;
  final ValueChanged<int>? onAuthorTap;

  const _PostCommentsSheet({required this.post, this.onAuthorTap});

  @override
  State<_PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends State<_PostCommentsSheet> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _commentController = TextEditingController();
  List<XFile> _selectedImages = const [];

  bool _loading = true;
  bool _loadingMore = false;
  bool _creating = false;
  bool _didCreateComment = false;
  String? _errorMessage;
  List<ForumCommentItem> _comments = const [];
  int _page = 1;
  bool _hasMore = true;
  final Set<int> _reactingCommentIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadComments(reset: true, showLoading: true);
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _pickCommentImages() async {
    if (_creating) return;
    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _selectedImages = [..._selectedImages, ...picked];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to open image picker right now.';
      });
    }
  }

  void _removeSelectedImage(XFile file) {
    if (_creating) return;
    setState(() {
      _selectedImages = _selectedImages
          .where((item) => item.path != file.path)
          .toList(growable: false);
    });
  }

  Future<List<String>> _uploadCommentImages() async {
    if (_selectedImages.isEmpty) return const [];
    final uploaded = <String>[];
    for (var i = 0; i < _selectedImages.length; i++) {
      final image = _selectedImages[i];
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) continue;
      final fallbackName =
          'community_comment_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
      final filename = image.name.trim().isEmpty ? fallbackName : image.name;
      final fileType = ApiService.guessImageMimeType(filename);
      final upload = await ApiService.requestUploadUrl(
        filename: filename,
        fileType: fileType,
        uploadType: 'community_comment',
      );
      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        fileType: fileType,
      );
      uploaded.add(upload.publicUrl);
    }
    return uploaded.toList(growable: false);
  }

  Future<void> _loadComments({
    required bool reset,
    bool showLoading = false,
  }) async {
    if (reset) {
      setState(() {
        _page = 1;
        _hasMore = true;
        _errorMessage = null;
        if (showLoading) {
          _loading = true;
        }
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() {
        _loadingMore = true;
      });
    }

    final page = reset ? 1 : (_page + 1);
    try {
      final commentsPage = await ApiService.listPostComments(
        postId: widget.post.id,
        page: page,
        pageSize: 20,
      );
      final comments = commentsPage.items;
      if (!mounted) return;
      setState(() {
        if (reset) {
          _comments = comments;
        } else {
          _comments = [..._comments, ...comments];
        }
        _page = commentsPage.page;
        _hasMore = commentsPage.hasNext;
        _loading = false;
        _loadingMore = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = 'Unable to load comments right now.';
      });
    }
  }

  Future<void> _sendComment() async {
    if (_creating) return;
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    setState(() {
      _creating = true;
      _errorMessage = null;
    });
    try {
      final imageUrls = await _uploadCommentImages();
      final comment = await ApiService.createPostComment(
        postId: widget.post.id,
        content: content,
        images: imageUrls,
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _creating = false;
        _didCreateComment = true;
        _selectedImages = const [];
        if (comment != null) {
          _comments = [comment, ..._comments];
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _errorMessage = 'Unable to post your comment right now.';
      });
    }
  }

  Future<void> _toggleCommentReaction(
    ForumCommentItem comment,
    CommunityReaction reaction,
  ) async {
    if (_reactingCommentIds.contains(comment.id)) return;
    setState(() => _reactingCommentIds.add(comment.id));
    try {
      final state = comment.userReaction == reaction
          ? await ApiService.unreactComment(comment.id)
          : await ApiService.reactComment(
              commentId: comment.id,
              reaction: reaction,
            );
      if (!mounted) return;
      setState(() {
        _comments = _comments
            .map(
              (item) => item.id == comment.id
                  ? item.copyWith(
                      likeCount: state.likeCount,
                      dislikeCount: state.dislikeCount,
                      userReaction: state.userReaction,
                      clearUserReaction: state.userReaction == null,
                    )
                  : item,
            )
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to update reaction right now.';
      });
    } finally {
      if (mounted) {
        setState(() => _reactingCommentIds.remove(comment.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_didCreateComment);
      },
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.sheetBackground,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xxxl),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm + bottomInset,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.post.title.isEmpty
                          ? 'Post comments'
                          : widget.post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sectionTitle.copyWith(fontSize: 17),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_didCreateComment),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              if (widget.post.content.trim().isNotEmpty) ...[
                Text(
                  widget.post.content.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Expanded(child: _buildCommentList()),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    _errorMessage!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _creating ? null : _pickCommentImages,
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: Colors.white70,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                    ),
                  ),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _selectedImages.isEmpty
                        ? 'Attach images'
                        : '${_selectedImages.length} image(s) selected',
                  ),
                ),
              ),
              if (_selectedImages.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: _selectedImages
                      .map(
                        (file) => Container(
                          constraints: const BoxConstraints(maxWidth: 220),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.image_outlined,
                                size: 14,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              Flexible(
                                child: Text(
                                  file.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              GestureDetector(
                                onTap: () => _removeSelectedImage(file),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _InputField(
                      controller: _commentController,
                      hintText: 'Write a comment...',
                      minLines: 1,
                      maxLines: 3,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  TextButton(
                    onPressed: _creating ? null : _sendComment,
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(76, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                    ),
                    child: _creating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Send',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommentList() {
    if (_loading && _comments.isEmpty) {
      return const AppLoadingState(label: 'Loading comments...');
    }

    if (_errorMessage != null && _comments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: AppStateCard(
          icon: Icons.wifi_off_rounded,
          title: 'Unable to load comments',
          message: _errorMessage!,
          actionLabel: 'Retry',
          onAction: () => _loadComments(reset: true, showLoading: true),
          isError: true,
          crossAxisAlignment: CrossAxisAlignment.center,
        ),
      );
    }

    if (_comments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: AppStateCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No comments yet',
            message: 'Be the first to share your thoughts on this post.',
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      itemCount: _comments.length + 1,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        if (index == _comments.length) {
          if (_loadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            );
          }
          if (_hasMore) {
            return Center(
              child: TextButton(
                onPressed: () => _loadComments(reset: false),
                child: const Text('Load more'),
              ),
            );
          }
          return const SizedBox(height: AppSpacing.xs);
        }

        final comment = _comments[index];
        final commentAuthor = comment.authorName?.trim().isNotEmpty == true
            ? comment.authorName!.trim()
            : 'Community user';
        final officialLabel = _officialAuthorLabel(comment);
        final isAuthorTappable =
            comment.userId > 0 && widget.onAuthorTap != null;
        return Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: isAuthorTappable
                    ? () => widget.onAuthorTap?.call(comment.userId)
                    : null,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      _CommentAuthorAvatar(
                        author: commentAuthor,
                        imageUrl: comment.authorProfilePictureUrl,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                commentAuthor,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (officialLabel != null) ...[
                              const SizedBox(width: AppSpacing.xxs),
                              _OfficialAuthorBadge(
                                label: officialLabel,
                                badgeStyle: comment.officialBadgeStyle,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isAuthorTappable) const SizedBox(height: AppSpacing.xxs),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                comment.content.trim(),
                style: AppTextStyles.body.copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                  height: 1.3,
                ),
              ),
              if (comment.images.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                _CommentImageGrid(urls: comment.images),
              ],
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: [
                  _CommentReactionButton(
                    icon: Icons.thumb_up_alt_outlined,
                    count: comment.likeCount,
                    selected: comment.userReaction == CommunityReaction.like,
                    enabled: !_reactingCommentIds.contains(comment.id),
                    onTap: () =>
                        _toggleCommentReaction(comment, CommunityReaction.like),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _CommentReactionButton(
                    icon: Icons.thumb_down_alt_outlined,
                    count: comment.dislikeCount,
                    selected: comment.userReaction == CommunityReaction.dislike,
                    enabled: !_reactingCommentIds.contains(comment.id),
                    onTap: () => _toggleCommentReaction(
                      comment,
                      CommunityReaction.dislike,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

String? _officialAuthorLabel(ForumCommentItem comment) {
  if (!comment.isOfficialAccount) return null;
  final trimmed = comment.officialLabel?.trim();
  if (trimmed == null || trimmed.isEmpty) return 'Official';
  return trimmed;
}

class _CommentAuthorAvatar extends StatelessWidget {
  final String author;
  final String? imageUrl;

  const _CommentAuthorAvatar({required this.author, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: AppNetworkImage(
          imageUrl: url,
          width: 32,
          height: 32,
          fallback: _CommentInitialAvatar(author: author),
        ),
      );
    }
    return _CommentInitialAvatar(author: author);
  }
}

class _CommentInitialAvatar extends StatelessWidget {
  final String author;

  const _CommentInitialAvatar({required this.author});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF2A2D33),
      ),
      alignment: Alignment.center,
      child: Text(
        _authorInitial(author),
        style: AppTextStyles.caption.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String _authorInitial(String author) {
  final trimmed = author.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}

class _OfficialAuthorBadge extends StatelessWidget {
  final String label;
  final String? badgeStyle;

  const _OfficialAuthorBadge({required this.label, required this.badgeStyle});

  @override
  Widget build(BuildContext context) {
    final colors = _officialAuthorBadgeColors(badgeStyle);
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
        style: AppTextStyles.caption.copyWith(
          color: colors.$3,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

(Color, Color, Color) _officialAuthorBadgeColors(String? badgeStyle) {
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

class _CommentImageGrid extends StatelessWidget {
  final List<String> urls;

  const _CommentImageGrid({required this.urls});

  @override
  Widget build(BuildContext context) {
    final visible = urls.take(4).toList(growable: false);
    final extraCount = urls.length - visible.length;
    final crossAxisCount = visible.length == 1 ? 1 : 2;
    final height = visible.length == 1 ? 136.0 : 176.0;

    return SizedBox(
      height: height,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: visible.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: visible.length == 1 ? 16 / 9 : 1.45,
        ),
        itemBuilder: (context, index) => Stack(
          fit: StackFit.expand,
          children: [
            AppNetworkImage(
              imageUrl: visible[index],
              width: double.infinity,
              height: double.infinity,
              borderRadius: BorderRadius.circular(AppRadii.md),
              fallback: _CommentImageFallback(compact: visible.length > 1),
            ),
            if (index == visible.length - 1 && extraCount > 0)
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.48),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount',
                  style: AppTextStyles.bodyStrong.copyWith(
                    color: Colors.white,
                    fontSize: 20,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CommentImageFallback extends StatelessWidget {
  final bool compact;

  const _CommentImageFallback({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.white54,
          size: compact ? 16 : 18,
        ),
      ),
    );
  }
}

class _CommentReactionButton extends StatelessWidget {
  final IconData icon;
  final int count;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _CommentReactionButton({
    required this.icon,
    required this.count,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : Colors.white70;
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '$count',
                style: AppTextStyles.caption.copyWith(
                  color: color,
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

class _CompactPublicProfileSheet extends StatefulWidget {
  final int userId;
  final VoidCallback onViewFullProfile;

  const _CompactPublicProfileSheet({
    required this.userId,
    required this.onViewFullProfile,
  });

  @override
  State<_CompactPublicProfileSheet> createState() =>
      _CompactPublicProfileSheetState();
}

class _CompactPublicProfileSheetState extends State<_CompactPublicProfileSheet> {
  PublicUserProfile? _profile;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await ApiService.fetchPublicUserProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          e,
          fallback: 'Unable to load this profile right now.',
        );
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.sheetBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxxl)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: SafeArea(
        top: false,
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryAccent,
                  ),
                ),
              )
            : _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: _loadProfile,
                    child: const Text('Retry'),
                  ),
                ],
              )
            : _buildContent(_profile!),
      ),
    );
  }

  Widget _buildContent(PublicUserProfile profile) {
    final displayName = profile.displayName.trim().isEmpty
        ? 'Community user'
        : profile.displayName.trim();
    final goalsText = profile.goals.isEmpty
        ? 'No goals shared yet.'
        : profile.goals.join(', ');
    final forumText = profile.forum == null
        ? null
        : '${profile.forum!.postCount} posts • ${profile.forum!.commentCount} comments';
    final workoutText = profile.workoutStats == null
        ? null
        : '${profile.workoutStats!.totalSessions} workout sessions';
    final avatarUrl = ApiService.resolveWorkoutImageUrl(profile.avatarUrl);
    final connectionText = profile.connectionStatus
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            ClipOval(
              child: AppNetworkImage(
                imageUrl: avatarUrl,
                width: 56,
                height: 56,
                fallback: Container(
                  width: 56,
                  height: 56,
                  color: AppColors.inputBackground,
                  child: const Icon(
                    Icons.person_outline_rounded,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
                  ),
                  if (profile.role.isNotEmpty)
                    Text(
                      profile.role,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Goals', style: AppTextStyles.bodyStrong),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          goalsText,
          style: AppTextStyles.body.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Connection: $connectionText',
          style: AppTextStyles.body.copyWith(color: Colors.white70),
        ),
        if (forumText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Forum: $forumText',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
        ],
        if (workoutText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Workout: $workoutText',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onViewFullProfile();
          },
          child: const Text('View full profile'),
        ),
      ],
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final int minLines;
  final int maxLines;

  const _InputField({
    required this.controller,
    required this.hintText,
    required this.minLines,
    required this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      style: AppTextStyles.body.copyWith(color: Colors.white),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: AppTextStyles.body.copyWith(color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),
    );
  }
}
