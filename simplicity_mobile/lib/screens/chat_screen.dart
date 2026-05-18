import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/chat.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/app_state_widgets.dart';
import 'package:simplicity_mobile/services/push_notification_service.dart';
import 'package:simplicity_mobile/services/notification_center_service.dart';

class ChatScreen extends StatefulWidget {
  static final ValueNotifier<int?> activeConversationId = ValueNotifier<int?>(
    null,
  );
  static final ValueNotifier<int> conversationChangeTick = ValueNotifier<int>(
    0,
  );

  final int otherUserId;
  final String otherUserName;
  final String? otherUserProfilePicture;
  final String? otherUserRole;
  // Pass a known conversation id to skip the getOrCreate call.
  final int? conversationId;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserProfilePicture,
    this.otherUserRole,
    this.conversationId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _pageSize = 30;
  static const _pollInterval = Duration(seconds: 2);

  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _pollTimer;
  StreamSubscription<PushOpenRequest>? _foregroundPushSubscription;

  int? _conversationId;
  int? _currentUserId;
  bool _initializing = true;
  String? _initError;

  List<ChatMessage> _messages = const [];
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;

  bool _sending = false;
  bool _showNewMessagesPill = false;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    if (_conversationId != null) {
      ChatScreen.activeConversationId.value = _conversationId;
    }
    _foregroundPushSubscription = PushNotificationService
        .instance
        .foregroundOpenRequests
        .listen(_handleForegroundPushRequest);
    _initialize();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _foregroundPushSubscription?.cancel();
    if (ChatScreen.activeConversationId.value == _conversationId) {
      ChatScreen.activeConversationId.value = null;
    }
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    setState(() {
      _initializing = true;
      _initError = null;
    });

    try {
      // Resolve current user id once (cheap; cached inside ApiService).
      final profile = await ApiService.fetchUserProfile();
      if (!mounted) return;
      _currentUserId = profile?.id;

      // Ensure we have a conversation.
      if (_conversationId == null) {
        final conv = await ApiService.getOrCreateDirectConversation(
          widget.otherUserId,
        );
        if (!mounted) return;
        _conversationId = conv.id;
      }
      ChatScreen.activeConversationId.value = _conversationId;

      await _loadMessages(reset: true);
      if (!mounted) return;

      // Mark read on open, best-effort.
      final convId = _conversationId;
      if (convId != null) {
        unawaited(
          ApiService.markConversationRead(convId).then(
            (_) => NotificationCenterService.instance.refreshUnreadCount(),
          ),
        );
      }

      _startPolling();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _initError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _initError = 'Unable to open this chat right now.';
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollNewMessages());
  }

  void _handleForegroundPushRequest(PushOpenRequest request) {
    final convId = _conversationId;
    final entity = request.entity;
    if (convId == null || entity == null) return;

    final type = entity.type.toLowerCase();
    final isChatEntity =
        type == 'chat_conversation' ||
        type == 'conversation' ||
        type == 'chat' ||
        type == 'message';
    if (isChatEntity && entity.id == convId) {
      unawaited(_pollNewMessages());
    }
  }

  Future<void> _pollNewMessages() async {
    final convId = _conversationId;
    if (convId == null || !mounted) return;
    try {
      final fresh = await ApiService.listChatMessages(
        convId,
        page: 1,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      // Merge: keep older messages already loaded, prepend any new ones.
      final existingIds = _messages.map((m) => m.id).toSet();
      final incoming = fresh.reversed
          .where((m) => !existingIds.contains(m.id))
          .toList();
      if (incoming.isNotEmpty) {
        final isNearBottom =
            !_scrollController.hasClients || _scrollController.offset < 120;
        final hasOtherUserMessages = incoming.any(
          (message) => message.senderId != _currentUserId,
        );

        setState(() {
          _messages = [...incoming, ..._messages];
          if (!isNearBottom && hasOtherUserMessages) {
            _showNewMessagesPill = true;
          }
        });
        if (isNearBottom && _scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
        ChatScreen.conversationChangeTick.value++;
        unawaited(
          ApiService.markConversationRead(convId).then(
            (_) => NotificationCenterService.instance.refreshUnreadCount(),
          ),
        );
      }
    } catch (_) {
      // Polling errors are silent.
    }
  }

  Future<void> _loadMessages({bool reset = false}) async {
    final convId = _conversationId;
    if (convId == null) return;
    if (reset) {
      // Show cached messages instantly while fresh data fetches in background.
      final cached = ApiService.cachedChatMessages(convId);
      if (cached != null) {
        final sorted = List<ChatMessage>.from(cached)
          ..sort((a, b) {
            final ta = a.createdAt ?? DateTime(0);
            final tb = b.createdAt ?? DateTime(0);
            return tb.compareTo(ta);
          });
        setState(() {
          _initializing = false;
          _messages = sorted;
          _page = 1;
          _hasMore = true;
        });
      } else {
        setState(() {
          _page = 1;
          _hasMore = true;
          _messages = const [];
        });
      }
    }

    if (!reset && (_loadingMore || !_hasMore)) return;

    if (!reset) {
      setState(() => _loadingMore = true);
    }

    try {
      final batch = await ApiService.listChatMessages(
        convId,
        page: _page,
        pageSize: _pageSize,
      );
      if (!mounted) return;

      // Backend returns newest-first or oldest-first — normalise to
      // newest-first so ListView.builder (reversed) shows newest at bottom.
      final sorted = List<ChatMessage>.from(batch)
        ..sort((a, b) {
          final ta = a.createdAt ?? DateTime(0);
          final tb = b.createdAt ?? DateTime(0);
          return tb.compareTo(ta); // newest first
        });

      setState(() {
        _initializing = false;
        _loadingMore = false;
        if (reset) {
          _messages = sorted;
        } else {
          _messages = [..._messages, ...sorted];
        }
        _hasMore = batch.length >= _pageSize;
        if (!reset) _page++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _loadingMore = false;
      });
    }
  }

  void _onScroll() {
    if (_scrollController.hasClients && _scrollController.offset < 80) {
      if (_showNewMessagesPill) {
        setState(() => _showNewMessagesPill = false);
      }
    }

    // Load more when reaching the top (old messages in reversed list).
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_loadingMore && _hasMore) {
        _loadMessages();
      }
    }
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final convId = _conversationId;
    if (convId == null) return;

    // Optimistic placeholder.
    final optimistic = ChatMessage(
      id: -DateTime.now().millisecondsSinceEpoch,
      conversationId: convId,
      senderId: _currentUserId ?? -1,
      text: text,
      createdAt: DateTime.now(),
      isRead: false,
    );

    _textController.clear();
    setState(() {
      _sending = true;
      _messages = [optimistic, ..._messages];
    });

    // Scroll to bottom.
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }

    try {
      final sent = await ApiService.sendChatMessage(convId, text);
      if (!mounted) return;
      // Replace optimistic with real message.
      setState(() {
        _sending = false;
        _showNewMessagesPill = false;
        _messages = _messages
            .map((m) => m.id == optimistic.id ? sent : m)
            .toList(growable: false);
      });
      ChatScreen.conversationChangeTick.value++;
    } on ApiException catch (e) {
      if (!mounted) return;
      // Remove optimistic on failure.
      setState(() {
        _sending = false;
        _messages = _messages
            .where((m) => m.id != optimistic.id)
            .toList(growable: false);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _messages = _messages
            .where((m) => m.id != optimistic.id)
            .toList(growable: false);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to send message.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _buildBody()),
                if (_showNewMessagesPill)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: AppSpacing.sm,
                    child: Center(
                      child: _NewMessagesPill(onTap: _scrollToBottom),
                    ),
                  ),
              ],
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        color: Colors.white,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          ClipOval(
            child: AppNetworkImage(
              imageUrl: widget.otherUserProfilePicture,
              width: 34,
              height: 34,
              fallback: Container(
                width: 34,
                height: 34,
                color: AppColors.inputBackground,
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 18,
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
                  widget.otherUserName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyStrong.copyWith(fontSize: 15),
                ),
                if (widget.otherUserRole != null &&
                    widget.otherUserRole!.isNotEmpty)
                  Text(
                    widget.otherUserRole!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_initializing) {
      return const AppLoadingState(label: 'Opening chat...');
    }

    if (_initError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: AppStateCard(
            icon: Icons.wifi_off_rounded,
            title: 'Unable to open chat',
            message: _initError!,
            actionLabel: 'Retry',
            onAction: _initialize,
            isError: true,
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: AppStateCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No messages yet',
            message: 'Start the conversation with a quick hello.',
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      itemCount: _messages.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          );
        }
        final msg = _messages[index];
        final isMine =
            msg.senderId == _currentUserId ||
            (msg.id < 0); // optimistic messages
        final prevMsg = index + 1 < _messages.length
            ? _messages[index + 1]
            : null;
        final showDateSep = _shouldShowDateSeparator(msg, prevMsg);
        return Column(
          children: [
            if (showDateSep) _DateSeparator(date: msg.createdAt),
            _MessageBubble(message: msg, isMine: isMine),
          ],
        );
      },
    );
  }

  void _scrollToBottom() {
    setState(() => _showNewMessagesPill = false);
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildInputBar() {
    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Container(
        color: AppColors.surface,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: AppTextStyles.body,
                decoration: InputDecoration(
                  hintText: 'Message…',
                  hintStyle: AppTextStyles.body.copyWith(
                    color: AppColors.textHint,
                  ),
                  filled: true,
                  fillColor: AppColors.inputBackground,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.s10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xxl),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xxl),
                    borderSide: const BorderSide(
                      color: AppColors.border,
                      width: 0.8,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xxl),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1,
                    ),
                  ),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            _SendButton(sending: _sending, onTap: _send),
          ],
        ),
      ),
    );
  }

  bool _shouldShowDateSeparator(ChatMessage msg, ChatMessage? prev) {
    if (prev == null) return true;
    final a = msg.createdAt;
    final b = prev.createdAt;
    if (a == null || b == null) return false;
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }
}

class _NewMessagesPill extends StatelessWidget {
  final VoidCallback onTap;

  const _NewMessagesPill({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            'New messages ↓',
            style: AppTextStyles.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    final isOptimistic = message.id < 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.s10,
              ),
              decoration: BoxDecoration(
                color: isMine
                    ? AppColors.primary.withValues(alpha: 0.9)
                    : AppColors.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(AppRadii.xl),
                  topRight: const Radius.circular(AppRadii.xl),
                  bottomLeft: Radius.circular(
                    isMine ? AppRadii.xl : AppRadii.xs,
                  ),
                  bottomRight: Radius.circular(
                    isMine ? AppRadii.xs : AppRadii.xl,
                  ),
                ),
                border: isMine
                    ? null
                    : Border.all(
                        color: AppColors.border.withValues(alpha: 0.6),
                      ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    message.text,
                    style: AppTextStyles.body.copyWith(
                      color: isMine ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(message.createdAt),
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 10,
                          color: isMine ? Colors.white60 : AppColors.textMuted,
                        ),
                      ),
                      if (isMine) ...[
                        const SizedBox(width: 4),
                        Icon(
                          isOptimistic
                              ? Icons.schedule_rounded
                              : Icons.done_rounded,
                          size: 12,
                          color: Colors.white60,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _DateSeparator extends StatelessWidget {
  final DateTime? date;

  const _DateSeparator({required this.date});

  @override
  Widget build(BuildContext context) {
    if (date == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          const Expanded(
            child: Divider(color: AppColors.border, thickness: 0.5),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              _formatDate(date!),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          const Expanded(
            child: Divider(color: AppColors.border, thickness: 0.5),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime d) {
    final now = DateTime.now();
    final local = d.toLocal();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'Today';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day) {
      return 'Yesterday';
    }
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}${local.year != now.year ? ', ${local.year}' : ''}';
  }
}

class _SendButton extends StatelessWidget {
  final bool sending;
  final VoidCallback onTap;

  const _SendButton({required this.sending, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: sending ? null : onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF3366), AppColors.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: sending
              ? const Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                )
              : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
