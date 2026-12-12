import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanandroid_flutter/src/core/cancellation/request_cancellation.dart';
import 'package:wanandroid_flutter/src/core/result/data_result.dart';
import 'package:wanandroid_flutter/src/core/theme/wan_theme.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/article_repository.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/search_suggestions_repository.dart';
import 'package:wanandroid_flutter/src/features/home/navigation/home_navigation.dart';
import 'package:wanandroid_flutter/src/features/home/view_model/home_dependencies.dart';
import 'package:wanandroid_flutter/src/model/article.dart';
import 'package:wanandroid_flutter/src/model/page_result.dart';
import 'package:wanandroid_flutter/src/model/search_history.dart';

void main() {
  testWidgets(
    'the text field and request keep the same complete search prefix',
    (tester) async {
      final repository = _Articles();
      await _pump(
        tester,
        repository,
        buildSearchScreen(
          routeInstanceId: 'search-length',
          onBack: () {},
          onArticleTap: (_) {},
        ),
      );
      final field = find.byType(TextField);
      final prefix = '字' * 199;
      await tester.enterText(field, '$prefix📖页');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(repository.query, prefix);
      expect(tester.widget<TextField>(field).controller!.text, prefix);
      expect(
        tester.widget<TextField>(field).controller!.selection.extentOffset,
        prefix.length,
      );
      final fits = '${'字' * 198}📖';
      await tester.enterText(field, '$fits页');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(repository.query, fits);
      expect(tester.widget<TextField>(field).controller!.text, fits);
    },
  );

  testWidgets('search and questions remain usable on article failure', (
    tester,
  ) async {
    final repository = _Articles()..failArticles = true;
    bool opened = false;
    await _pump(
      tester,
      repository,
      buildHomeScreen(
        onSearchTap: () => opened = true,
        onViewAllQuestions: () {},
        onArticleTap: (_) {},
      ),
    );
    expect(find.text('问答内容'), findsOneWidget);
    await tester.tap(find.text('搜索文章、技术与知识'));
    expect(opened, isTrue);
    repository.failArticles = false;
    await tester.tap(find.text('重试'));
    await tester.pump();
    await tester.pump();
    expect(find.text('文章内容'), findsOneWidget);
    expect(repository.pages, [0, 0]);
    expect(repository.questionCalls, 1);
  });

  testWidgets(
    'home retry remains reachable on a narrow dark screen with large type',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _Articles()..failArticles = true;
      await _pump(tester, repository, _home(), largeDark: true);
      expect(find.text('搜索文章、技术与知识').hitTestable(), findsOneWidget);
      expect(find.text('问答内容'), findsOneWidget);
      final retry = find.text('重试');
      await tester.ensureVisible(retry);
      await tester.pump();
      expect(retry.hitTestable(), findsOneWidget);
      repository.failArticles = false;
      await tester.tap(retry);
      await tester.pump();
      await tester.pump();
      expect(find.text('文章内容'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'home retries failed resources independently, keeping both cards',
    (tester) async {
      final repository = _Articles();
      await _pump(tester, repository, _home());
      repository.failArticles = repository.failQuestions = true;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(find.text('文章内容'), findsOneWidget);
      expect(find.text('问答内容'), findsOneWidget);
      repository.failArticles = repository.failQuestions = false;
      await tester.tap(find.text('刷新失败，点击重试'));
      await tester.pump();
      expect(repository.pages, [0, 0, 0]);
      expect(repository.questionCalls, 2);
      await tester.tap(find.text('每日一问加载失败，点击重试'));
      await tester.pump();
      await tester.pump();
      expect(repository.questionCalls, 3);
      expect(find.textContaining('点击重试'), findsNothing);
    },
  );

  testWidgets('carousel navigation never requests a distant article page', (
    tester,
  ) async {
    final repository = _Articles()..longFeed = true;
    await _pump(tester, repository, _home());
    await tester.drag(find.byType(PageView), const Offset(-650, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('下一条问答'), findsOneWidget);
    expect(repository.pages, [0]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final search in [false, true]) {
    testWidgets(
      '${search ? 'search' : 'daily questions'} retries the failed refresh page',
      (tester) async {
        final repository = _Articles();
        await _pump(
          tester,
          repository,
          search
              ? buildSearchScreen(
                  routeInstanceId: 'search',
                  onBack: () {},
                  onArticleTap: (_) {},
                )
              : buildDailyQuestionsScreen(
                  routeInstanceId: 'daily',
                  onBack: () {},
                  onArticleTap: (_) {},
                ),
        );
        if (search) {
          await tester.enterText(find.byType(TextField), 'Flutter');
          await tester.testTextInput.receiveAction(TextInputAction.search);
          await tester.pump();
          await tester.pump();
        }
        repository.failArticles = true;
        await tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .onRefresh();
        await tester.pump();
        expect(find.text('文章内容'), findsOneWidget);
        expect(find.text('刷新失败，点击重试'), findsOneWidget);
        repository.failArticles = false;
        await tester.tap(find.text('刷新失败，点击重试'));
        await tester.pump();
        await tester.pump();
        expect(repository.pages, List<int>.filled(3, search ? 0 : 1));
        expect(find.text('刷新失败，点击重试'), findsNothing);
      },
    );
  }
}

Widget _home() => buildHomeScreen(
  onSearchTap: () {},
  onViewAllQuestions: () {},
  onArticleTap: (_) {},
);

Future<void> _pump(
  WidgetTester tester,
  _Articles repository,
  Widget screen, {
  bool largeDark = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        articleRepositoryProvider.overrideWithValue(repository),
        searchSuggestionsRepositoryProvider.overrideWithValue(_Suggestions()),
      ],
      child: MaterialApp(
        theme: wanTheme(
          brightness: largeDark ? Brightness.dark : Brightness.light,
        ),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(largeDark ? 2 : 1)),
            child: Scaffold(body: screen),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

class _Articles implements ArticleRepository {
  String? query;
  bool failArticles = false;
  bool failQuestions = false;
  bool longFeed = false;
  int questionCalls = 0;
  final pages = <int>[];

  @override
  Future<DataResult<PageResult<Article>>> articles(
    int page,
    RequestCancellation cancellation,
  ) async {
    pages.add(page);
    if (failArticles) return const DataFailure(DataError.network);
    return DataSuccess(
      PageResult(
        items: [
          for (int i = 0; i < (longFeed ? 20 : 1); i++) _article(i, '文章内容'),
        ],
        nextPage: longFeed && page == 0 ? 1 : null,
      ),
    );
  }

  @override
  Future<DataResult<PageResult<Article>>> questionPage(
    int page,
    RequestCancellation cancellation,
  ) => articles(page, cancellation);

  @override
  Future<DataResult<PageResult<Article>>> search(
    int page,
    String keyword,
    RequestCancellation cancellation,
  ) {
    query = keyword;
    return articles(page, cancellation);
  }

  @override
  Future<DataResult<List<Article>>> questions(
    RequestCancellation cancellation,
  ) async {
    questionCalls++;
    if (failQuestions) return const DataFailure(DataError.network);
    return DataSuccess([
      _article(25, '问答内容'),
      if (longFeed) _article(26, '下一条问答'),
    ]);
  }
}

Article _article(int id, String title) => Article(
  id: id,
  title: title,
  url: 'https://example.test/$id',
  author: '作者',
  shareUser: '',
  superChapterName: '',
  chapter: '示例',
  publishedAt: '今天',
  collected: false,
);

class _Suggestions implements SearchSuggestionsRepository {
  @override
  Future<bool> record(String keyword) async => true;

  @override
  Future<bool> clearHistory() async => true;

  @override
  Future<SearchHistory> loadHistory() async => const SearchHistory(ready: true);

  @override
  Future<DataResult<List<String>>> hotKeys(
    RequestCancellation cancellation,
  ) async => const DataSuccess([]);
}
