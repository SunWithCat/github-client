import 'package:flutter/material.dart';
import 'package:flutter_octicons/flutter_octicons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ghclient/common/utils/app_log.dart';
import 'package:ghclient/common/utils/toast_utils.dart';
import 'package:ghclient/common/widgets/empty_state.dart';
import 'package:ghclient/common/widgets/expressive_loading_indicator.dart';
import 'package:ghclient/common/widgets/repo_item.dart';
import 'package:ghclient/common/widgets/safe_scaffold.dart';
import 'package:ghclient/core/providers.dart';
import 'package:ghclient/models/repo.dart';
import 'package:ghclient/utils/debouncer.dart';

class ReposPage extends ConsumerStatefulWidget {
  const ReposPage({super.key});

  @override
  ConsumerState<ReposPage> createState() => _ReposPageState();
}

class _ReposPageState extends ConsumerState<ReposPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = false;
  bool _loadFailed = false;
  String _searchQuery = '';

  final Debouncer _debouncer = Debouncer(milliseconds: 300);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _onScroll() {
    if (!_loadFailed &&
        _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _debouncer.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_isLoading || !ref.read(profileProvider).reposHasMore) return;
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      await ref.read(profileProvider.notifier).loadMoreRepos();
    } catch (e, s) {
      AppLog.e('加载更多仓库失败', e, s);
      _loadFailed = true;
      if (mounted) {
        ToastUtils.show(
          context,
          message: '加载更多失败，请稍后重试',
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_loadFailed) {
      setState(() {
        _loadFailed = false;
      });
    }
    try {
      await ref.read(profileProvider.notifier).refreshData();
    } catch (e, s) {
      AppLog.e('刷新仓库失败', e, s);
      if (mounted) {
        ToastUtils.show(context, message: '刷新失败，请稍后重试', type: ToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repos = ref.watch(profileProvider.select((state) => state.repos));
    final keyword = _searchQuery.toLowerCase();
    final filteredRepos = keyword.isEmpty
        ? repos
        : repos.where((repo) {
            return repo.name.toLowerCase().contains(keyword);
          }).toList();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return SafeScaffold(
      appBar: AppBar(
        title: const Text('我的仓库'),
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        foregroundColor: colorScheme.onSurface,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SearchBar(
              controller: _searchController,
              hintText: '搜索你的仓库...',
              leading: Icon(Icons.search, color: colorScheme.onSurfaceVariant),
              trailing: [
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    tooltip: '清空',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                      });
                    },
                    icon: const Icon(Icons.clear),
                  ),
              ],
              onChanged: (_) {
                _debouncer.run(() {
                  if (!mounted) return;
                  setState(() {
                    _searchQuery = _searchController.text;
                  });
                });
              },
            ),
          ),
          Expanded(child: _buildBody(repos, filteredRepos)),
        ],
      ),
    );
  }

  Widget _buildBody(List<Repo> repos, List<Repo> filteredRepos) {
    if (repos.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 80),
            EmptyState(
              icon: OctIcons.repo_16,
              title: '还没有仓库',
              message: '下拉刷新，或去 GitHub 创建一个新仓库',
            ),
          ],
        ),
      );
    }
    if (_searchQuery.isNotEmpty && filteredRepos.isEmpty) {
      return const EmptyState(
        icon: OctIcons.search_16,
        title: '没有找到匹配的仓库',
        message: '试试其他关键词',
      );
    }
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        cacheExtent: 500,
        itemCount: filteredRepos.length + (_isLoading || _loadFailed ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == filteredRepos.length) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: _loadFailed
                    ? TextButton(onPressed: _loadMore, child: const Text('重试'))
                    : const ExpressiveLoadingIndicator(size: 28),
              ),
            );
          }
          return RepoItem(
            repo: filteredRepos[index],
            showVisibilityBadge: true,
          );
        },
      ),
    );
  }
}
