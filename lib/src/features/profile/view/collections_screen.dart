import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wanandroid_flutter/src/core/ui/app_scaffold.dart';
import 'package:wanandroid_flutter/src/core/ui/app_top_bar.dart';
import 'package:wanandroid_flutter/src/core/ui/article_card.dart';
import 'package:wanandroid_flutter/src/core/ui/network_list_page.dart';
import 'package:wanandroid_flutter/src/core/ui/swipe_reveal_action_item.dart';
import 'package:wanandroid_flutter/src/features/profile/view_model/collections_view_model.dart';
import 'package:wanandroid_flutter/src/model/collection.dart';

/// 我的收藏（UI-09）：统一文章卡片 + 左滑红色取消收藏；未登录引导登录。
class CollectionsScreen extends ConsumerStatefulWidget {
  const CollectionsScreen({
    required this.onBack,
    required this.onLoginTap,
    required this.onArticleTap,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onLoginTap;
  final void Function(String url, String title, int? articleId) onArticleTap;

  @override
  ConsumerState<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends ConsumerState<CollectionsScreen>
    with SwipeRevealListState<CollectionsScreen> {
  String _rowKey(int generation, CollectionItem item) =>
      '$generation/${item.target.key}';

  Future<void> _remove(CollectionItem item, String rowKey) async {
    final bool removed = await ref
        .read(collectionsViewModelProvider.notifier)
        .remove(item);
    if (!mounted) return;
    if (removed) {
      if (isRevealed(rowKey)) closeRevealed();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('取消收藏失败，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final CollectionsUiState state = ref.watch(collectionsViewModelProvider);
    return AppScaffold(
      topBar: AppTopBar(
        title: '我的收藏',
        onBack: () {
          closeRevealed();
          widget.onBack();
        },
      ),
      body: _body(state),
    );
  }

  Widget _body(CollectionsUiState state) {
    final generation = state.generation;
    if (generation == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: <Widget>[
            const Text('请登录后查看收藏'),
            FilledButton(onPressed: widget.onLoginTap, child: const Text('登录')),
          ],
        ),
      );
    }
    final model = ref.read(collectionsViewModelProvider.notifier);
    return NotificationListener<ScrollNotification>(
      onNotification: closeOnScroll,
      child: NetworkListPage<CollectionItem>(
        key: ValueKey<int>(generation),
        state: state.page,
        emptyLabel: '还没有收藏，阅读文章时可以添加收藏',
        onRefresh: model.refresh,
        onRetryInitial: model.retryInitial,
        onRetryRefresh: model.retryRefresh,
        onLoadMore: model.loadMore,
        onRetryLoadMore: model.retryAppend,
        onContinue: model.continueAfterPause,
        itemBuilder: (context, item, index) {
          final rowKey = _rowKey(generation, item);
          final busy = state.busyKeys.contains(item.target.key);
          return SwipeRevealActionItem(
            key: ValueKey<String>(rowKey),
            revealed: isRevealed(rowKey),
            onReveal: () => reveal(rowKey),
            onClose: closeRevealed,
            actionTooltip: '取消收藏',
            actionIcon: Icons.star_border,
            onAction: busy ? null : () => _remove(item, rowKey),
            child: ArticleCard(
              article: item.article,
              padding: EdgeInsets.zero,
              onTap: () {
                if (isRevealed(rowKey)) {
                  closeRevealed();
                  return;
                }
                if (busy) return;
                widget.onArticleTap(
                  item.article.url,
                  item.article.title,
                  item.target.articleId,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
