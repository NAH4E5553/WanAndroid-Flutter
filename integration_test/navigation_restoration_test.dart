import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wanandroid_flutter/src/app/app.dart';
import 'package:wanandroid_flutter/src/app/router/app_shell.dart';
import 'package:wanandroid_flutter/src/app/router/branch_restoration_controller.dart';
import 'package:wanandroid_flutter/src/core/cancellation/request_cancellation.dart';
import 'package:wanandroid_flutter/src/core/providers.dart';
import 'package:wanandroid_flutter/src/core/result/data_result.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/article_repository.dart';
import 'package:wanandroid_flutter/src/features/home/view_model/home_dependencies.dart';
import 'package:wanandroid_flutter/src/features/topics/view_model/topics_dependencies.dart';
import 'package:wanandroid_flutter/src/model/article.dart';
import 'package:wanandroid_flutter/src/model/page_result.dart';

import '../test/support/fake_avatar_dependencies.dart';
import '../test/support/fake_session_repositories.dart';
import '../test/support/fixed_topic_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerNavigationRestorationTests();
}

void registerNavigationRestorationTests() {
  testWidgets('restores the inactive home detail stack and active branch', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          avatarRepositoryProvider.overrideWithValue(FakeAvatarRepository()),
          collectionRepositoryProvider.overrideWithValue(
            FakeCollectionRepository(),
          ),
          articleRepositoryProvider.overrideWithValue(
            _NavigationArticleRepository(),
          ),
          topicRepositoryProvider.overrideWithValue(
            const FixedTopicRepository(),
          ),
        ],
        child: const WanAndroidApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('用固定 Fake 数据建立第一个 Flutter 垂直切片'));
    await tester.pumpAndSettle();
    expect(find.text('链接无效或不受支持'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // Seed an inactive branch while the reader owns the screen. Its bottom
    // navigation is intentionally hidden, but restoration must retain its stack.
    final branch = BranchRestorationScope.of(
      tester.element(find.byType(AppShell)),
    );
    branch.selectBranch(1);
    tester
        .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
        .goBranch(1);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('开发语言'), findsOneWidget);
    expect(find.text('专题文章 11'), findsOneWidget);

    await tester.tap(find.text('专题文章 11'));
    await tester.pumpAndSettle();
    expect(find.text('链接无效或不受支持'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('专题文章 11'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(
      find.text('开发语言'),
      findsOneWidget,
      reason: 'Visible texts after restore: ${_visibleTexts(tester)}',
    );
    expect(find.text('专题文章 11'), findsOneWidget);

    await tester.tap(find.text('首页'));
    await tester.pumpAndSettle();
    expect(find.text('链接无效或不受支持'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}

class _NavigationArticleRepository implements ArticleRepository {
  @override
  Future<DataResult<PageResult<Article>>> articles(
    int page,
    RequestCancellation cancellation,
  ) async => DataSuccess<PageResult<Article>>(
    PageResult<Article>(items: const <Article>[_article], nextPage: null),
  );

  @override
  Future<DataResult<List<Article>>> questions(
    RequestCancellation cancellation,
  ) async => const DataSuccess<List<Article>>(<Article>[_question]);

  @override
  Future<DataResult<PageResult<Article>>> questionPage(
    int page,
    RequestCancellation cancellation,
  ) async => DataSuccess<PageResult<Article>>(
    PageResult<Article>(items: const <Article>[_question], nextPage: null),
  );

  @override
  Future<DataResult<PageResult<Article>>> search(
    int page,
    String keyword,
    RequestCancellation cancellation,
  ) async => DataSuccess<PageResult<Article>>(
    const PageResult<Article>(items: <Article>[], nextPage: null),
  );
}

const Article _article = Article(
  id: 101,
  title: '用固定 Fake 数据建立第一个 Flutter 垂直切片',
  url: '',
  author: '作者',
  shareUser: '',
  superChapterName: '开发实践',
  chapter: 'Flutter',
  publishedAt: '2026-09-18',
  collected: false,
);

const Article _question = Article(
  id: 201,
  title: 'Flutter 中如何保持页面状态？',
  url: 'https://fixture.invalid/q',
  author: '作者',
  shareUser: '',
  superChapterName: '每日一问',
  chapter: 'Flutter',
  publishedAt: '2026-09-18',
  collected: false,
);

List<String> _visibleTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text widget) => widget.data)
    .whereType<String>()
    .toList(growable: false);
