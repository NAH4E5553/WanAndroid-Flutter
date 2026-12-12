import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanandroid_flutter/src/core/paging/paging_state.dart';
import 'package:wanandroid_flutter/src/core/result/data_result.dart';
import 'package:wanandroid_flutter/src/core/theme/wan_theme.dart';
import 'package:wanandroid_flutter/src/core/ui/network_list_page.dart';

void main() {
  testWidgets('short pages re-evaluate the cursor without a scroll gesture', (
    WidgetTester tester,
  ) async {
    int calls = 0;
    const PagedState<String> first = PagedState<String>(
      items: ['one'],
      nextPage: 1,
      datasetGeneration: 1,
    );
    await _pump(tester, first, onLoadMore: () => calls++, enabled: false);
    expect(calls, 0);
    await _pump(tester, first, onLoadMore: () => calls++);
    expect(calls, 1);
    await _pump(
      tester,
      first.copyWith(datasetGeneration: 2),
      onLoadMore: () => calls++,
    );
    expect(calls, 2);
    await _pump(
      tester,
      first.copyWith(clearNextPage: true),
      onLoadMore: () => calls++,
    );
    await tester.drag(find.text('one'), const Offset(0, -100));
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('empty forward pages retain retry and manual continuation', (
    WidgetTester tester,
  ) async {
    int retries = 0;
    int continuations = 0;
    await _pump(
      tester,
      const PagedState<String>(
        nextPage: 1,
        append: LoadFailure(DataError.network),
      ),
      onRetry: () => retries++,
    );
    expect(find.text('加载失败，点击重试'), findsOneWidget);
    await tester.tap(find.text('加载失败，点击重试'));
    expect(retries, 1);
    await _pump(
      tester,
      const PagedState<String>(nextPage: 3, autoLoadPaused: true),
      onContinue: () => continuations++,
    );
    await tester.tap(find.text('继续加载'));
    expect(continuations, 1);
  });

  testWidgets('renders initial loading, failure and empty states', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const PagedState<String>(initial: LoadLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await _pump(
      tester,
      const PagedState<String>(initial: LoadFailure(DataError.invalidResponse)),
    );
    expect(find.text('数据格式异常，请稍后重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await _pump(tester, const PagedState<String>());
    expect(find.text('固定空态'), findsOneWidget);
  });

  testWidgets('renders items and bounded paging footer states', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const PagedState<String>(
        items: <String>['one'],
        nextPage: 2,
        append: LoadFailure(DataError.network),
      ),
    );
    expect(find.text('one'), findsOneWidget);
    expect(find.text('加载失败，点击重试'), findsOneWidget);

    await _pump(
      tester,
      const PagedState<String>(
        items: <String>['one'],
        nextPage: 2,
        autoLoadPaused: true,
      ),
    );
    expect(find.text('继续加载'), findsOneWidget);

    await _pump(tester, const PagedState<String>(items: <String>['one']));
    expect(find.text('已经到底了'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  PagedState<String> state, {
  VoidCallback? onLoadMore,
  VoidCallback? onRetry,
  VoidCallback? onContinue,
  bool enabled = true,
}) => tester.pumpWidget(
  MaterialApp(
    theme: wanTheme(brightness: Brightness.light),
    home: Scaffold(
      body: NetworkListPage<String>(
        state: state,
        emptyLabel: '固定空态',
        onRefresh: () async {},
        onRetryInitial: () {},
        pagingEnabled: enabled,
        onLoadMore: onLoadMore ?? () {},
        onRetryLoadMore: onRetry ?? () {},
        onContinue: onContinue ?? () {},
        itemBuilder: (BuildContext context, String item, int index) =>
            Text(item),
      ),
    ),
  ),
);
