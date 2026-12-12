import 'package:flutter/material.dart';
import 'package:wanandroid_flutter/src/core/paging/paging_state.dart';
import 'package:wanandroid_flutter/src/core/result/data_result.dart';
import 'package:wanandroid_flutter/src/core/theme/wan_theme.dart';

class NetworkListPage<T> extends StatefulWidget {
  const NetworkListPage({
    required this.state,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onRetryInitial,
    required this.onLoadMore,
    required this.onRetryLoadMore,
    required this.onContinue,
    this.emptyLabel = '暂无内容',
    this.scrollKey,
    this.headers = const <Widget>[],
    this.pagingEnabled = true,
    this.onRetryRefresh,
    super.key,
  });

  final PagedState<T> state;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final RefreshCallback onRefresh;
  final VoidCallback onRetryInitial;
  final VoidCallback onLoadMore;
  final VoidCallback onRetryLoadMore;
  final VoidCallback onContinue;
  final String emptyLabel;
  final Key? scrollKey;
  final List<Widget> headers;
  final bool pagingEnabled;
  final VoidCallback? onRetryRefresh;

  @override
  State<NetworkListPage<T>> createState() => _NetworkListPageState<T>();
}

class _NetworkListPageState<T> extends State<NetworkListPage<T>> {
  late final ScrollController _scroll = ScrollController()
    ..addListener(_checkForMore);
  bool _visible = false;

  void _checkForMore() {
    if (!mounted ||
        !_visible ||
        !widget.pagingEnabled ||
        !widget.state.canAutoLoadMore ||
        !_scroll.hasClients) {
      return;
    }
    final ScrollPosition position = _scroll.position;
    if (position.hasContentDimensions && position.extentAfter < 480) {
      widget.onLoadMore();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PagedState<T> state = widget.state;
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    // 换页、刷新或分类重新可见时，即使滚动位置没变也要按新布局检查。
    if (_visible && widget.pagingEnabled && state.canAutoLoadMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForMore());
    }
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: CustomScrollView(
        controller: _scroll,
        key: widget.scrollKey,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          for (final header in widget.headers)
            SliverToBoxAdapter(child: header),
          if (state.isInitialLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.initialError != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _NetworkError(
                error: state.initialError!,
                onRetry: widget.onRetryInitial,
              ),
            )
          else ...[
            if (state.refreshError != null)
              SliverToBoxAdapter(
                child: Center(
                  child: TextButton(
                    onPressed: widget.onRetryRefresh ?? widget.onRefresh,
                    child: const Text('刷新失败，点击重试'),
                  ),
                ),
              ),
            if (state.items.isEmpty && !state.canLoadMore)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(widget.emptyLabel)),
              )
            else ...[
              SliverList.builder(
                itemCount: state.items.length,
                itemBuilder: (context, index) =>
                    widget.itemBuilder(context, state.items[index], index),
              ),
              SliverToBoxAdapter(
                child: _LoadMoreFooter(
                  state: state,
                  onRetry: widget.onRetryLoadMore,
                  onContinue: widget.onContinue,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _NetworkError extends StatelessWidget {
  const _NetworkError({required this.error, required this.onRetry});

  final DataError error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(context.spacing.section),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: context.spacing.medium,
        children: <Widget>[
          Text(_errorLabel(error), textAlign: TextAlign.center),
          FilledButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    ),
  );
}

class _LoadMoreFooter<T> extends StatelessWidget {
  const _LoadMoreFooter({
    required this.state,
    required this.onRetry,
    required this.onContinue,
  });

  final PagedState<T> state;
  final VoidCallback onRetry;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.loadMoreError != null) {
      return Center(
        child: TextButton(onPressed: onRetry, child: const Text('加载失败，点击重试')),
      );
    }
    if (state.autoLoadPaused) {
      return Center(
        child: TextButton(onPressed: onContinue, child: const Text('继续加载')),
      );
    }
    if (!state.canLoadMore) {
      return Padding(
        padding: EdgeInsets.all(context.spacing.section),
        child: const Center(child: Text('已经到底了')),
      );
    }
    return const SizedBox(height: 48);
  }
}

String _errorLabel(DataError error) => switch (error) {
  DataError.network => '网络连接失败，请稍后重试',
  DataError.service => '服务暂时不可用，请稍后重试',
  DataError.sessionExpired => '登录状态已失效',
  DataError.sessionChanged => '账号状态已变化，请重试',
  DataError.invalidResponse => '数据格式异常，请稍后重试',
  DataError.storage => '本地数据读取失败',
};
