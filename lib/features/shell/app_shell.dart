import 'package:iwara_flow/features/update/update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/features/images/image_gallery_page.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/features/discover/discover_page.dart';
import 'package:iwara_flow/features/downloads/downloads_page.dart';
import 'package:iwara_flow/features/rankings/rankings_page.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/search/search_page.dart';
import 'package:iwara_flow/features/settings/settings_page.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_page_route.dart';
import 'package:iwara_flow/features/shell/widgets/sakura_navigation_drawer.dart';
import 'package:provider/provider.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.enableAutoUpdateCheck = false});
  final bool enableAutoUpdateCheck;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  @override
  void initState() {
    super.initState();
    if (widget.enableAutoUpdateCheck) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkStartupUpdate(context);
      });
    }
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0;

  void _jumpToSearch() {
    setState(() => _currentIndex = 1);
  }

  void _jumpToSearchWithTag(String tagId) {
    setState(() => _currentIndex = 1);
    context.read<IwaraSearchController>().openTagExclusively(tagId);
  }

  void _jumpToSettings() {
    Navigator.of(
      context,
    ).push(SakuraPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final activeDownloads = context.select<DownloadManager, int>(
      (m) => m.runningOrQueuedCount,
    );

    return SakuraAmbientBackground(
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.transparent,
        extendBody: true,
        drawer: SakuraNavigationDrawer(
          onOpenSettings: _jumpToSettings,
          onOpenTag: _jumpToSearchWithTag,
          onSelectVideoCategory: (category) {
            setState(() => _currentIndex = 0);
            context.read<DiscoverController>().selectCategory(category);
          },
          onSelectImageCategory: (category) => Navigator.of(context).push(
            SakuraPageRoute<void>(
              builder: (_) => ImageGalleryPage(
                initialCategory: category,
                onJumpToSearchTag: _jumpToSearchWithTag,
                onJumpToSettings: _jumpToSettings,
              ),
            ),
          ),
        ),
        body: _AnimatedTabStack(
          index: _currentIndex,
          children: <Widget>[
            DiscoverPage(
              onJumpToSearch: _jumpToSearch,
              onJumpToSearchTag: _jumpToSearchWithTag,
              onJumpToSettings: _jumpToSettings,
              onOpenDrawer: _openDrawer,
            ),
            SearchPage(onJumpToSettings: _jumpToSettings),
            const DownloadsPage(),
            RankingsPage(
              isActive: _currentIndex == 3,
              onJumpToSearchTag: _jumpToSearchWithTag,
              onJumpToSettings: _jumpToSettings,
              onOpenDrawer: _openDrawer,
            ),
          ],
        ),
        bottomNavigationBar: SakuraGradientBlurBar.bottom(
          fadeTail: 20,
          child: NavigationBar(
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            backgroundColor: Colors.transparent,
            indicatorColor: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.18),
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: <NavigationDestination>[
              const NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore_rounded),
                label: '发现',
              ),
              const NavigationDestination(
                icon: Icon(Icons.search_rounded),
                selectedIcon: Icon(Icons.manage_search_rounded),
                label: '搜索',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: activeDownloads > 0,
                  label: Text('$activeDownloads'),
                  child: const Icon(Icons.download_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: activeDownloads > 0,
                  label: Text('$activeDownloads'),
                  child: const Icon(Icons.download_rounded),
                ),
                label: '下载',
              ),
              const NavigationDestination(
                icon: Icon(Icons.leaderboard_outlined),
                selectedIcon: Icon(Icons.leaderboard_rounded),
                label: '榜单',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 保持全部 Tab 状态的同时为底栏切换提供顺滑的淡入微滑过渡动画；动画结束后立即将非活动页设为 Offstage。
class _AnimatedTabStack extends StatefulWidget {
  const _AnimatedTabStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<_AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _currentIndex = 0;
  int? _previousIndex;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.index;
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _previousIndex = null);
          }
        });
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != _currentIndex) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _currentIndex = widget.index;
        _previousIndex = null;
        _controller.value = 1;
        return;
      }
      _direction = widget.index > _currentIndex ? 1 : -1;
      _previousIndex = _currentIndex;
      _currentIndex = widget.index;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final isAnimating = _previousIndex != null && _controller.isAnimating;

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            for (var i = 0; i < widget.children.length; i++)
              _buildSlot(i, isAnimating, t),
          ],
        );
      },
    );
  }

  Widget _buildSlot(int i, bool isAnimating, double t) {
    final isCurrent = i == _currentIndex;
    final isPrevious = isAnimating && i == _previousIndex;
    final offstage = !isCurrent && !isPrevious;

    Widget child = widget.children[i];
    if (isAnimating && isCurrent) {
      child = FractionalTranslation(
        translation: Offset(_direction * 0.03 * (1 - t), 0),
        child: Opacity(opacity: t, child: child),
      );
    } else if (isPrevious) {
      child = IgnorePointer(
        child: FractionalTranslation(
          translation: Offset(-_direction * 0.03 * t, 0),
          child: Opacity(opacity: 1 - t, child: child),
        ),
      );
    }

    return TickerMode(
      enabled: isCurrent,
      child: Offstage(offstage: offstage, child: child),
    );
  }
}
