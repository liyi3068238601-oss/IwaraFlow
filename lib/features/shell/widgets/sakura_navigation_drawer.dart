import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/auth/account_profile_sheet.dart';
import 'package:iwara_flow/features/auth/login_page.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/shared/widgets/iwara_avatar.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:provider/provider.dart';

/// 参考 B 站个人中心布局的樱粉毛玻璃侧边栏：大用户栏 + 三列数据快捷栏 + 默认折叠的视频/图片分区。
class SakuraNavigationDrawer extends StatefulWidget {
  const SakuraNavigationDrawer({
    super.key,
    required this.onOpenSettings,
    required this.onOpenTag,
    this.onSelectVideoCategory,
    this.onSelectImageCategory,
  });

  final VoidCallback onOpenSettings;
  final void Function(String tagId) onOpenTag;
  final ValueChanged<IwaraCategory>? onSelectVideoCategory;
  final ValueChanged<IwaraCategory>? onSelectImageCategory;

  @override
  State<SakuraNavigationDrawer> createState() => _SakuraNavigationDrawerState();
}

class _SakuraNavigationDrawerState extends State<SakuraNavigationDrawer> {
  bool _videoExpanded = false;
  bool _imageExpanded = false;

  Widget _section({required bool video}) {
    final open = video ? _videoExpanded : _imageExpanded;
    final select = video
        ? widget.onSelectVideoCategory
        : widget.onSelectImageCategory;
    return Column(
      children: [
        ListTile(
          leading: Icon(
            video ? Icons.movie_outlined : Icons.photo_library_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(
            video ? '视频' : '图片',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          trailing: AnimatedRotation(
            turns: open ? 0.5 : 0,
            duration: const Duration(milliseconds: 180),
            child: const Icon(Icons.expand_more),
          ),
          onTap: () => setState(() {
            if (video) {
              _videoExpanded = !open;
            } else {
              _imageExpanded = !open;
            }
          }),
        ),
        if (open)
          for (final category in IwaraConstants.sidebarCategories)
            ListTile(
              key: ValueKey('${video ? 'video' : 'image'}_${category.tagId}'),
              dense: true,
              contentPadding: const EdgeInsets.only(left: 56, right: 20),
              title: Text(category.label),
              onTap: select == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      select(category);
                    },
            ),
      ],
    );
  }

  UserLibraryService? _tryWatchLibrary(BuildContext context) {
    try {
      return context.watch<UserLibraryService?>();
    } catch (_) {
      return null;
    }
  }

  AuthService? _tryWatchAuth(BuildContext context) {
    try {
      return context.watch<AuthService?>();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = _tryWatchLibrary(context);
    final auth = _tryWatchAuth(context);
    final profile = auth?.currentProfile;
    final historyCount = library?.history.length ?? 0;
    final favoritesCount = library?.favorites.length ?? 0;
    final followsCount = math.max(
      library?.followedAuthors.length ?? 0,
      profile?.followingCount ?? 0,
    );

    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      width: 288,
      child: SakuraGlassSurface(
        blur: 22,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _DrawerUserHeader(
                auth: auth,
                onTagSelected: widget.onOpenTag,
              ),
              _DrawerStatsBar(
                followsCount: followsCount,
                favoritesCount: favoritesCount,
                historyCount: historyCount,
                onTapFollows: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  pushFollowedAuthorsPage(
                    navigator.context,
                    onTagSelected: widget.onOpenTag,
                  );
                },
                onTapFavorites: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  pushFavoritesPage(
                    navigator.context,
                    onTagSelected: widget.onOpenTag,
                  );
                },
                onTapHistory: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  pushWatchHistoryPage(
                    navigator.context,
                    onTagSelected: widget.onOpenTag,
                  );
                },
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 16,
                endIndent: 16,
                color: theme.colorScheme.outline.withValues(alpha: 0.45),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    _section(video: true),
                    _section(video: false),
                  ],
                ),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 16,
                endIndent: 16,
                color: theme.colorScheme.outline.withValues(alpha: 0.45),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _DrawerEntryTile(
                  icon: Icons.shield_outlined,
                  title: '设置与隐私',
                  onTap: () {
                    Navigator.of(context).pop();
                    widget.onOpenSettings();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerUserHeader extends StatelessWidget {
  const _DrawerUserHeader({
    required this.auth,
    required this.onTagSelected,
  });

  final AuthService? auth;
  final void Function(String tagId) onTagSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = auth?.currentUser;
    final profile = auth?.currentProfile;
    final bio = profile?.body.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
      child: Material(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey<String>('drawer_user_header'),
          onTap: auth == null
              ? null
              : () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  if (user == null) {
                    openLogin(navigator.context);
                  } else {
                    showAccountProfileSheet(
                      navigator.context,
                      onTagSelected: onTagSelected,
                    );
                  }
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Row(
              children: <Widget>[
                IwaraAvatar(
                  user: user,
                  radius: 30,
                  borderColor: theme.colorScheme.surface.withValues(alpha: 0.9),
                  borderWidth: 2,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              user == null
                                  ? '登录 Iwara'
                                  : (user.displayName.isNotEmpty
                                        ? user.displayName
                                        : user.username),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (user != null) ...<Widget>[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (user == null)
                        Text(
                          '同步头像、关注与评论互动',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      else ...<Widget>[
                        Row(
                          children: <Widget>[
                            if (user.username.isNotEmpty)
                              Flexible(
                                child: Text(
                                  '@${user.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.16,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '已登录',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          bio.isNotEmpty ? bio : '编辑资料与同步头像 ›',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: bio.isNotEmpty
                                ? theme.colorScheme.onSurfaceVariant
                                : theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (user == null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerStatsBar extends StatelessWidget {
  const _DrawerStatsBar({
    required this.followsCount,
    required this.favoritesCount,
    required this.historyCount,
    required this.onTapFollows,
    required this.onTapFavorites,
    required this.onTapHistory,
  });

  final int followsCount;
  final int favoritesCount;
  final int historyCount;
  final VoidCallback onTapFollows;
  final VoidCallback onTapFavorites;
  final VoidCallback onTapHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(int count, String label, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$count',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Row(
        children: <Widget>[
          cell(followsCount, '关注的 UP', onTapFollows),
          Container(
            width: 0.7,
            height: 22,
            color: theme.colorScheme.outline.withValues(alpha: 0.35),
          ),
          cell(favoritesCount, '收藏夹', onTapFavorites),
          Container(
            width: 0.7,
            height: 22,
            color: theme.colorScheme.outline.withValues(alpha: 0.35),
          ),
          cell(historyCount, '历史记录', onTapHistory),
        ],
      ),
    );
  }
}

class _DrawerEntryTile extends StatelessWidget {
  const _DrawerEntryTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(
          title,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}
