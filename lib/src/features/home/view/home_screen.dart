import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wanandroid_flutter/src/core/theme/wan_theme.dart';
import 'package:wanandroid_flutter/src/core/ui/article_card.dart';
import 'package:wanandroid_flutter/src/core/ui/network_list_page.dart';
import 'package:wanandroid_flutter/src/core/ui/search_icon.dart';
import 'package:wanandroid_flutter/src/features/home/component/daily_question_card.dart';
import 'package:wanandroid_flutter/src/features/home/state/home_ui_state.dart';
import 'package:wanandroid_flutter/src/features/home/view_model/home_view_model.dart';
import 'package:wanandroid_flutter/src/model/article.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    required this.onArticleTap,
    required this.onSearchTap,
    required this.onViewAllQuestions,
    super.key,
  });

  final ValueChanged<Article> onArticleTap;
  final VoidCallback onSearchTap;
  final VoidCallback onViewAllQuestions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HomeUiState state = ref.watch(homeViewModelProvider);
    final HomeViewModel viewModel = ref.read(homeViewModelProvider.notifier);
    viewModel.reportStartupFrame(state);
    return NetworkListPage<Article>(
      state: state.articles,
      scrollKey: const PageStorageKey<String>('home-scroll'),
      emptyLabel: '暂无文章',
      pagingEnabled: state.visible,
      onRefresh: viewModel.refresh,
      onRetryInitial: viewModel.retryInitial,
      onRetryRefresh: viewModel.retryRefresh,
      onLoadMore: viewModel.loadMore,
      onRetryLoadMore: viewModel.retryLoadMore,
      onContinue: viewModel.continueAfterPause,
      headers: [
        _SearchEntry(onTap: onSearchTap),
        _DailyQuestionSection(
          state: state.questions,
          onArticleTap: onArticleTap,
          onViewAll: onViewAllQuestions,
          onRetry: viewModel.retryQuestions,
          visible: state.visible,
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.spacing.page,
            context.spacing.small,
            context.spacing.page,
            context.spacing.medium,
          ),
          child: Text('最新博文', style: Theme.of(context).textTheme.headlineSmall),
        ),
      ],
      itemBuilder: (context, article, index) => ArticleCard(
        key: ValueKey<int>(article.id),
        article: article,
        onTap: () => onArticleTap(article),
      ),
    );
  }
}

class _SearchEntry extends StatelessWidget {
  const _SearchEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: context.spacing.page,
      vertical: context.spacing.small,
    ),
    child: Semantics(
      button: true,
      label: '搜索文章、技术与知识',
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.spacing.page),
              child: Row(
                spacing: context.spacing.medium,
                children: <Widget>[
                  const AppSearchIcon(),
                  Expanded(
                    child: Text(
                      '搜索文章、技术与知识',
                      style: Theme.of(context).textTheme.bodyLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DailyQuestionSection extends StatefulWidget {
  const _DailyQuestionSection({
    required this.state,
    required this.onArticleTap,
    required this.onViewAll,
    required this.onRetry,
    required this.visible,
  });

  final QuestionUiState state;
  final ValueChanged<Article> onArticleTap;
  final VoidCallback onViewAll;
  final VoidCallback onRetry;
  final bool visible;

  @override
  State<_DailyQuestionSection> createState() => _DailyQuestionSectionState();
}

class _DailyQuestionSectionState extends State<_DailyQuestionSection> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _position = 0;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _DailyQuestionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible ||
        oldWidget.state.items.length != widget.state.items.length) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (!widget.visible || widget.state.items.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_controller.hasClients) return;
      final int next = (_position + 1) % widget.state.items.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 320),
        curve: Curves.fastOutSlowIn,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double textScaleGrowth =
        (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 1).toDouble();
    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.section),
      child: Column(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.spacing.page),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '每日一问',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                TextButton(
                  onPressed: widget.onViewAll,
                  child: const Text('查看更多'),
                ),
              ],
            ),
          ),
          if (widget.state.items.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.spacing.page),
              child: SizedBox(
                height: 156 + (72 * textScaleGrowth),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: widget.state.items.length,
                  onPageChanged: (int value) {
                    setState(() => _position = value);
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final Article question = widget.state.items[index];
                    return DailyQuestionCard(
                      question: question,
                      position: index,
                      count: widget.state.items.length,
                      onTap: () => widget.onArticleTap(question),
                    );
                  },
                ),
              ),
            )
          else if (widget.state.loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )
          else if (widget.state.error == null)
            const Padding(padding: EdgeInsets.all(16), child: Text('暂无每日一问')),
          if (widget.state.error != null)
            TextButton(
              onPressed: widget.onRetry,
              child: const Text('每日一问加载失败，点击重试'),
            ),
        ],
      ),
    );
  }
}
