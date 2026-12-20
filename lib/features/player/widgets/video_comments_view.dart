import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/comment.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/features/auth/login_page.dart';
import 'package:iwara_flow/features/player/video_comments_controller.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/iwara_avatar.dart';
import 'package:iwara_flow/features/shared/widgets/linkified_text.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// 仿 Bilibili 风格的评论区列表组件：支持分页、楼中楼预览、发表/回复/编辑/删除及链接识别。
class VideoCommentsView extends StatefulWidget {
  const VideoCommentsView({
    super.key,
    required this.videoAuthorId,
    required this.videoWebUrl,
    required this.mediaHeaders,
    required this.onOpenBrowserVerify,
    required this.onOpenSettings,
    this.onUserTap,
  });

  final String videoAuthorId;
  final String videoWebUrl;
  final Map<String, String> mediaHeaders;
  final VoidCallback onOpenBrowserVerify;
  final VoidCallback onOpenSettings;
  final ValueChanged<IwaraUser>? onUserTap;

  @override
  State<VideoCommentsView> createState() => _VideoCommentsViewState();
}

class _VideoCommentsViewState extends State<VideoCommentsView>
    with AutomaticKeepAliveClientMixin<VideoCommentsView> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  CommentItem? _replyTarget;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (maxScroll - current < 320) {
      context.read<VideoCommentsController>().loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  AuthService? _tryWatchAuth(BuildContext context) {
    try {
      return context.watch<AuthService?>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copyComment(String body) async {
    if (body.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: body.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制评论内容')),
    );
  }

  void _startReply(CommentItem target, AuthService? auth) {
    if (auth == null || !auth.isLoggedIn) {
      openLogin(context);
      return;
    }
    setState(() {
      _replyTarget = target;
      final isNested =
          target.parentId != null && target.parentId!.isNotEmpty;
      final name = target.user?.displayName ?? '';
      if (isNested &&
          name.isNotEmpty &&
          !_inputController.text.startsWith('@$name ')) {
        _inputController.text = '@$name ${_inputController.text}';
        _inputController.selection = TextSelection.collapsed(
          offset: _inputController.text.length,
        );
      }
    });
    _inputFocusNode.requestFocus();
  }

  Future<void> _submitComment(
    VideoCommentsController controller,
    AuthService? auth, {
    bool rulesAgreement = true,
  }) async {
    final text = _inputController.text;
    final ok = await controller.submitComment(
      body: text,
      replyTo: _replyTarget,
      currentUser: auth?.currentUser,
      rulesAgreement: rulesAgreement,
    );
    if (!mounted) return;
    if (ok) {
      _inputController.clear();
      setState(() => _replyTarget = null);
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('评论已发布')),
      );
      return;
    }

    if (controller.needsRulesAgreement && !rulesAgreement) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('确认社区评论规范'),
          content: const Text('Iwara 要求首次发表评论时确认遵守社区规范，确认同意并重新发送吗？'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('同意并发送'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted) {
        await _submitComment(controller, auth, rulesAgreement: true);
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(controller.submitError ?? '评论发送失败')),
    );
  }

  Future<void> _editCommentDialog(
    VideoCommentsController controller,
    CommentItem comment,
  ) async {
    final nextText = await showDialog<String>(
      context: context,
      builder: (_) => _EditCommentDialog(initialText: comment.displayBody),
    );
    if (nextText == null || !mounted) return;
    final ok = await controller.editComment(comment, nextText);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? '评论已更新' : (controller.submitError ?? '编辑失败')),
      ),
    );
  }

  Future<void> _deleteCommentDialog(
    VideoCommentsController controller,
    CommentItem comment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除评论'),
        content: const Text('确定删除这条评论吗？此操作无法撤销。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await controller.deleteComment(comment);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? '评论已删除' : (controller.submitError ?? '删除失败')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = context.watch<VideoCommentsController>();
    final auth = _tryWatchAuth(context);
    final theme = Theme.of(context);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
          child: Row(
            children: <Widget>[
              Text(
                '全部评论 (${controller.totalCount})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: '刷新评论',
                visualDensity: VisualDensity.compact,
                onPressed: controller.isLoading ? null : controller.loadInitial,
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
            ],
          ),
        ),
        Divider(
          height: 1,
          thickness: 0.6,
          color: theme.colorScheme.outline.withValues(alpha: 0.45),
        ),
        Expanded(
          child: _buildBody(context, controller, auth, theme),
        ),
        _buildComposer(context, controller, auth, theme),
      ],
    );
  }

  Widget _buildComposer(
    BuildContext context,
    VideoCommentsController controller,
    AuthService? auth,
    ThemeData theme,
  ) {
    final loggedIn = auth?.isLoggedIn == true;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.4),
            width: 0.6,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: !loggedIn
              ? Row(
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.055,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '登录后即可发表评论与回复',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () => openLogin(context),
                      child: const Text('去登录'),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (_replyTarget != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 3, 4, 3),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  '回复 @${_replyTarget!.user?.displayName ?? '用户'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    setState(() => _replyTarget = null),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const ValueKey<String>(
                              'comment_composer_field',
                            ),
                            controller: _inputController,
                            focusNode: _inputFocusNode,
                            minLines: 1,
                            maxLines: 3,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) =>
                                _submitComment(controller, auth),
                            decoration: InputDecoration(
                              hintText: _replyTarget == null
                                  ? '发一条友善的评论…'
                                  : '回复评论…',
                              filled: true,
                              isDense: true,
                              fillColor: theme.colorScheme.onSurface.withValues(
                                alpha: 0.055,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const ValueKey<String>('comment_send_button'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                          onPressed: controller.isSubmitting
                              ? null
                              : () => _submitComment(controller, auth),
                          child: controller.isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('发送'),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    VideoCommentsController controller,
    AuthService? auth,
    ThemeData theme,
  ) {
    if (controller.isLoading && controller.comments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage != null && controller.comments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          const SizedBox(height: 16),
          CloudflareRecoveryCard(
            isCloudflare: controller.isCloudflareError,
            message: controller.errorMessage!,
            onRetry: controller.loadInitial,
            onOpenBrowserVerify: widget.onOpenBrowserVerify,
            onOpenSettings: widget.onOpenSettings,
          ),
        ],
      );
    }

    if (controller.comments.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.loadInitial,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            const SizedBox(height: 80),
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                '暂无评论',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: OutlinedButton.icon(
                onPressed: () => _openUrl(widget.videoWebUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('前往原站查看'),
              ),
            ),
          ],
        ),
      );
    }

    final currentUserId = auth?.currentUser?.id ?? '';

    return RefreshIndicator(
      onRefresh: controller.loadInitial,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 18),
        itemCount: controller.comments.length + 1,
        separatorBuilder: (_, index) {
          if (index >= controller.comments.length - 1) {
            return const SizedBox.shrink();
          }
          return Divider(
            height: 1,
            thickness: 0.6,
            indent: 60,
            endIndent: 12,
            color: theme.colorScheme.outline.withValues(alpha: 0.4),
          );
        },
        itemBuilder: (context, index) {
          if (index == controller.comments.length) {
            return _buildFooter(controller, theme);
          }
          final comment = controller.comments[index];
          final repliesState = controller.repliesFor(comment.id);
          final isMine =
              currentUserId.isNotEmpty && comment.user?.id == currentUserId;
          return _CommentItemTile(
            comment: comment,
            currentUserId: currentUserId,
            isMine: isMine,
            videoAuthorId: widget.videoAuthorId,
            mediaHeaders: widget.mediaHeaders,
            repliesState: repliesState,
            onCopy: () => _copyComment(comment.displayBody),
            onReply: (target) => _startReply(target, auth),
            onEdit: (target) => _editCommentDialog(controller, target),
            onDelete: (target) => _deleteCommentDialog(controller, target),
            onUserTap: widget.onUserTap,
            onToggleReplies: () => controller.toggleReplies(comment),
            onLoadMoreReplies: () => controller.loadMoreReplies(comment.id),
            onRetryReplies: () => controller.retryReplies(comment.id),
          );
        },
      ),
    );
  }

  Widget _buildFooter(VideoCommentsController controller, ThemeData theme) {
    if (controller.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (controller.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Text(
                controller.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
            TextButton(
              onPressed: controller.loadMore,
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    if (!controller.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: Text(
            '— 已显示全部评论 —',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}

class _CommentItemTile extends StatelessWidget {
  const _CommentItemTile({
    required this.comment,
    required this.currentUserId,
    required this.isMine,
    required this.videoAuthorId,
    required this.mediaHeaders,
    required this.repliesState,
    required this.onCopy,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    this.onUserTap,
    required this.onToggleReplies,
    required this.onLoadMoreReplies,
    required this.onRetryReplies,
  });

  final CommentItem comment;
  final String currentUserId;
  final bool isMine;
  final String videoAuthorId;
  final Map<String, String> mediaHeaders;
  final CommentRepliesState? repliesState;
  final VoidCallback onCopy;
  final ValueChanged<CommentItem> onReply;
  final ValueChanged<CommentItem> onEdit;
  final ValueChanged<CommentItem> onDelete;
  final ValueChanged<IwaraUser>? onUserTap;
  final VoidCallback onToggleReplies;
  final VoidCallback onLoadMoreReplies;
  final VoidCallback onRetryReplies;

  bool _canOpenUser(IwaraUser? user) =>
      onUserTap != null && user != null && user.id.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUploader =
        videoAuthorId.isNotEmpty && comment.user?.id == videoAuthorId;
    final bodyText = comment.displayBody;
    final canOpenCommenter = _canOpenUser(comment.user);

    final avatar = IwaraAvatar(
      user: comment.user,
      headers: mediaHeaders,
      radius: 18,
    );
    final authorName = Text(
      comment.user?.displayName.isNotEmpty == true
          ? comment.user!.displayName
          : '匿名用户',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: isUploader
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (canOpenCommenter)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onUserTap!(comment.user!),
              child: avatar,
            )
          else
            avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: canOpenCommenter
                          ? InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => onUserTap!(comment.user!),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 1,
                                ),
                                child: authorName,
                              ),
                            )
                          : authorName,
                    ),
                    if (isUploader) ...<Widget>[
                      const SizedBox(width: 6),
                      const _UploaderBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                LinkifiedSelectableText(
                  text: bodyText.isEmpty ? '(无文字内容)' : bodyText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14.5,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: <Widget>[
                    if (comment.createdAt != null)
                      Text(
                        FormatUtils.formatRelativeDate(comment.createdAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    if (comment.isEdited) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        '已编辑',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const Spacer(),
                    _MiniTextAction(
                      label: '回复',
                      onTap: () => onReply(comment),
                    ),
                    if (isMine) ...<Widget>[
                      const SizedBox(width: 8),
                      _MiniTextAction(
                        label: '编辑',
                        onTap: () => onEdit(comment),
                      ),
                      const SizedBox(width: 8),
                      _MiniTextAction(
                        label: '删除',
                        color: theme.colorScheme.error,
                        onTap: () => onDelete(comment),
                      ),
                    ],
                    if (bodyText.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onCopy,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (comment.hasReplies ||
                    (repliesState?.items.isNotEmpty ?? false)) ...<Widget>[
                  const SizedBox(height: 8),
                  _RepliesBox(
                    totalReplies: comment.numReplies,
                    currentUserId: currentUserId,
                    videoAuthorId: videoAuthorId,
                    mediaHeaders: mediaHeaders,
                    state: repliesState,
                    onUserTap: onUserTap,
                    onReply: onReply,
                    onEdit: onEdit,
                    onDelete: onDelete,
                    onToggle: onToggleReplies,
                    onLoadMore: onLoadMoreReplies,
                    onRetry: onRetryReplies,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTextAction extends StatelessWidget {
  const _MiniTextAction({
    required this.label,
    required this.onTap,
    this.color,
  });

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: color ?? theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _RepliesBox extends StatelessWidget {
  const _RepliesBox({
    required this.totalReplies,
    required this.currentUserId,
    required this.videoAuthorId,
    required this.mediaHeaders,
    required this.state,
    this.onUserTap,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
    required this.onLoadMore,
    required this.onRetry,
  });

  final int totalReplies;
  final String currentUserId;
  final String videoAuthorId;
  final Map<String, String> mediaHeaders;
  final CommentRepliesState? state;
  final ValueChanged<IwaraUser>? onUserTap;
  final ValueChanged<CommentItem> onReply;
  final ValueChanged<CommentItem> onEdit;
  final ValueChanged<CommentItem> onDelete;
  final VoidCallback onToggle;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  bool _canOpenUser(IwaraUser? user) =>
      onUserTap != null && user != null && user.id.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expanded = state?.isExpanded ?? false;
    final displayTotal =
        (state != null && state!.totalCount > totalReplies)
        ? state!.totalCount
        : totalReplies;
    final previews = state != null && state!.items.isNotEmpty
        ? state!.items
              .take(VideoCommentsController.previewReplyLimit)
              .toList(growable: false)
        : const <CommentItem>[];
    final hasExtraReplies =
        state != null && (displayTotal > previews.length || state!.hasMore);

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.72,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (!expanded)
              if (previews.isNotEmpty)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onToggle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (var i = 0; i < previews.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 5),
                        _InlineReplyPreviewRow(
                          reply: previews[i],
                          videoAuthorId: videoAuthorId,
                        ),
                      ],
                      if (hasExtraReplies) ...<Widget>[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '共 $displayTotal 条回复',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: theme.colorScheme.secondary,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                )
              else if (state != null && state!.isLoading)
                Text(
                  '共 $displayTotal 条回复 · 加载中...',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onToggle,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '共 $displayTotal 条回复',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: theme.colorScheme.secondary,
                      ),
                    ],
                  ),
                )
            else ...<Widget>[
              if (state!.items.isNotEmpty)
                ...state!.items.map((reply) {
                  final replyIsUp =
                      videoAuthorId.isNotEmpty &&
                      reply.user?.id == videoAuthorId;
                  final replyIsMine =
                      currentUserId.isNotEmpty &&
                      reply.user?.id == currentUserId;
                  final canOpenReplier = _canOpenUser(reply.user);
                  final replyAvatar = IwaraAvatar(
                    user: reply.user,
                    headers: mediaHeaders,
                    radius: 11,
                  );
                  final replyAuthorText = Text(
                    reply.user?.displayName.isNotEmpty == true
                        ? reply.user!.displayName
                        : '匿名用户',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: replyIsUp
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (canOpenReplier)
                          InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => onUserTap!(reply.user!),
                            child: replyAvatar,
                          )
                        else
                          replyAvatar,
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  if (canOpenReplier)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => onUserTap!(reply.user!),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                          vertical: 1,
                                        ),
                                        child: replyAuthorText,
                                      ),
                                    )
                                  else
                                    replyAuthorText,
                                  if (replyIsUp) const _UploaderBadge(),
                                  if (reply.createdAt != null)
                                    Text(
                                      FormatUtils.formatRelativeDate(
                                        reply.createdAt,
                                      ),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                            fontSize: 10,
                                          ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              LinkifiedSelectableText(
                                text: reply.displayBody.isEmpty
                                    ? '(无文字内容)'
                                    : reply.displayBody,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.42,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  _MiniTextAction(
                                    label: '回复',
                                    onTap: () => onReply(reply),
                                  ),
                                  if (replyIsMine) ...[
                                    const SizedBox(width: 6),
                                    _MiniTextAction(
                                      label: '编辑',
                                      onTap: () => onEdit(reply),
                                    ),
                                    const SizedBox(width: 6),
                                    _MiniTextAction(
                                      label: '删除',
                                      color: theme.colorScheme.error,
                                      onTap: () => onDelete(reply),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              if (state!.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              if (state!.errorMessage != null)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        state!.errorMessage!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(onPressed: onRetry, child: const Text('重试')),
                  ],
                ),
              if (!state!.isLoading &&
                  state!.errorMessage == null &&
                  state!.hasLoaded &&
                  state!.items.isEmpty)
                Text(
                  '暂无可显示的回复',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              Row(
                children: <Widget>[
                  if (state!.hasMore && !state!.isLoading)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: onLoadMore,
                      child: const Text('加载更多回复'),
                    ),
                  const Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: onToggle,
                    child: const Text('收起回复'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InlineReplyPreviewRow extends StatelessWidget {
  const _InlineReplyPreviewRow({
    required this.reply,
    required this.videoAuthorId,
  });

  final CommentItem reply;
  final String videoAuthorId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authorName = reply.user?.displayName.isNotEmpty == true
        ? reply.user!.displayName
        : '匿名用户';
    final isUploader =
        videoAuthorId.isNotEmpty && reply.user?.id == videoAuthorId;
    final body = reply.displayBody.isEmpty ? '(无文字内容)' : reply.displayBody;

    return Text.rich(
      TextSpan(
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12.5,
          height: 1.38,
        ),
        children: <InlineSpan>[
          TextSpan(
            text: authorName,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isUploader
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.78),
            ),
          ),
          if (isUploader)
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(left: 4, right: 2),
                child: _UploaderBadge(),
              ),
            ),
          TextSpan(
            text: '：$body',
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _UploaderBadge extends StatelessWidget {
  const _UploaderBadge();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'UP主',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _EditCommentDialog extends StatefulWidget {
  const _EditCommentDialog({required this.initialText});

  final String initialText;

  @override
  State<_EditCommentDialog> createState() => _EditCommentDialogState();
}

class _EditCommentDialogState extends State<_EditCommentDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑评论'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        decoration: const InputDecoration(hintText: '输入新的评论内容'),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}
