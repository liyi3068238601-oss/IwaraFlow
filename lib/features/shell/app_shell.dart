import 'package:flutter/material.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/features/discover/discover_page.dart';
import 'package:iwara_flow/features/downloads/downloads_page.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/search/search_page.dart';
import 'package:iwara_flow/features/settings/settings_page.dart';
import 'package:provider/provider.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;

  void _jumpToSearch() {
    setState(() => _currentIndex = 1);
  }

  void _jumpToSearchWithTag(String tagId) {
    setState(() => _currentIndex = 1);
    context.read<IwaraSearchController>().addTagFilter(tagId);
  }

  void _jumpToSettings() {
    setState(() => _currentIndex = 3);
  }

  @override
  Widget build(BuildContext context) {
    final activeDownloads =
        context.select<DownloadManager, int>((m) => m.runningOrQueuedCount);

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: <Widget>[
          DiscoverPage(
            onJumpToSearch: _jumpToSearch,
            onJumpToSearchTag: _jumpToSearchWithTag,
            onJumpToSettings: _jumpToSettings,
          ),
          SearchPage(
            onJumpToSettings: _jumpToSettings,
          ),
          const DownloadsPage(),
          const SettingsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
