import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanandroid_flutter/src/core/reader/reading_history_provider.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/reading_history_repository.dart';
import 'package:wanandroid_flutter/src/features/profile/view_model/reading_history_view_model.dart';
import 'package:wanandroid_flutter/src/model/reading_history_entry.dart';

void main() {
  test('deletion on a later history page keeps the loaded range', () async {
    final repository = _HistoryFixture();
    addTearDown(repository.dispose);
    repository._entries.addAll([
      for (int i = 1; i <= 24; i++)
        ReadingHistoryEntry(
          url: 'https://example.test/$i',
          title: '标题 $i',
          lastReadAt: DateTime.utc(2026, 9, 26),
          articleId: i,
        ),
    ]);
    final container = ProviderContainer(
      overrides: [
        readingHistoryRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      readingHistoryViewModelProvider,
      (_, _) {},
    );
    final model = container.read(readingHistoryViewModelProvider.notifier);
    await pumpEventQueue();
    repository.failRead = true;
    await model.loadMore();
    expect(subscription.read().entries, hasLength(20));
    repository.failRead = false;
    await model.loadMore();
    expect(repository.offsets, [0, 20, 20]);
    expect(subscription.read().entries, hasLength(25));
    await model.delete('https://example.test/21');
    await pumpEventQueue();
    expect(subscription.read().entries, hasLength(24));
    expect(subscription.read().entries.last.title, '标题 24');
    expect(subscription.read().hasMore, isFalse);
  });

  test(
    'retry after failed clear reload replaces stale rows from offset zero',
    () async {
      final repository = _HistoryFixture();
      addTearDown(repository.dispose);
      final container = ProviderContainer(
        overrides: [
          readingHistoryRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        readingHistoryViewModelProvider,
        (_, _) {},
      );
      final model = container.read(readingHistoryViewModelProvider.notifier);
      await pumpEventQueue();
      repository.failRead = true;
      await model.clear();
      await pumpEventQueue();
      expect(subscription.read().entries, hasLength(1));
      expect(subscription.read().error, isNotNull);
      repository.failRead = false;
      await model.loadMore();
      expect(repository.offsets, [0, 0, 0]);
      expect(subscription.read().entries, isEmpty);
    },
  );

  test(
    'reading history view model owns load, delete and stream refresh',
    () async {
      final _HistoryFixture repository = _HistoryFixture();
      addTearDown(repository.dispose);
      final ProviderContainer container = ProviderContainer(
        overrides: [
          readingHistoryRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<ReadingHistoryUiState> subscription = container
          .listen(
            readingHistoryViewModelProvider,
            (_, _) {},
            fireImmediately: true,
          );
      addTearDown(subscription.close);

      await pumpEventQueue();
      expect(subscription.read().entries.single.title, '固定历史');

      final bool deleted = await container
          .read(readingHistoryViewModelProvider.notifier)
          .delete('https://example.test/history');
      expect(deleted, isTrue);
      await pumpEventQueue();
      expect(subscription.read().entries, isEmpty);
    },
  );
}

final class _HistoryFixture implements ReadingHistoryRepository {
  bool failRead = false;
  final offsets = <int>[];
  final StreamController<int> _changes = StreamController<int>.broadcast();
  final List<ReadingHistoryEntry> _entries = <ReadingHistoryEntry>[
    ReadingHistoryEntry(
      url: 'https://example.test/history',
      title: '固定历史',
      lastReadAt: DateTime.utc(2026, 9, 26),
      articleId: 1,
    ),
  ];

  @override
  Stream<int> get changes => _changes.stream;

  @override
  Future<void> clear() async {
    _entries.clear();
    _changes.add(0);
  }

  @override
  Future<void> delete(String url) async {
    _entries.removeWhere((ReadingHistoryEntry entry) => entry.url == url);
    _changes.add(_entries.length);
  }

  @override
  Future<List<ReadingHistoryEntry>> page({
    int offset = 0,
    int limit = 20,
  }) async {
    offsets.add(offset);
    if (failRead) throw StateError('fixture read failed');
    return _entries.skip(offset).take(limit).toList(growable: false);
  }

  @override
  Future<void> record({
    required String url,
    required String title,
    int? articleId,
  }) async {}

  Future<void> dispose() => _changes.close();
}
