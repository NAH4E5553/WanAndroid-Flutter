import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wanandroid_flutter/src/core/paging/paging_controller.dart';
import 'package:wanandroid_flutter/src/core/paging/paging_state.dart';
import 'package:wanandroid_flutter/src/core/providers.dart';
import 'package:wanandroid_flutter/src/core/result/data_result.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/collection_repository.dart';
import 'package:wanandroid_flutter/src/model/collection.dart';

final NotifierProvider<CollectionsViewModel, CollectionsUiState>
collectionsViewModelProvider =
    NotifierProvider.autoDispose<CollectionsViewModel, CollectionsUiState>(
      CollectionsViewModel.new,
    );

class CollectionsUiState {
  const CollectionsUiState({
    this.page = const PagedState<CollectionItem>(),
    this.generation,
    this.busyKeys = const <String>{},
  });

  final PagedState<CollectionItem> page;
  final int? generation;
  final Set<String> busyKeys;

  List<CollectionItem> get items => page.items;
}

class CollectionsViewModel extends Notifier<CollectionsUiState> {
  late final CollectionRepository _repository;
  PagingController<CollectionItem, int>? _paging;
  StreamSubscription<PagingSnapshot<CollectionItem, int>>? _subscription;

  @override
  CollectionsUiState build() {
    _repository = ref.read(collectionRepositoryProvider);
    _repository.addListener(_onCollectionChanged);
    ref.onDispose(() {
      _repository.removeListener(_onCollectionChanged);
      _disposePaging();
    });
    return _startPaging(_repository.current);
  }

  void _disposePaging() {
    unawaited(_subscription?.cancel());
    unawaited(_paging?.dispose());
    _subscription = null;
    _paging = null;
  }

  CollectionsUiState _startPaging(CollectionSnapshot snapshot) {
    final int? generation = snapshot.generation;
    if (generation == null) return const CollectionsUiState();
    final paging = PagingController<CollectionItem, int>(
      initialPage: 0,
      initialContext: generation,
      keyOf: (item) => item.target.recordId!,
      requestPage: (account, page, cancellation) =>
          _repository.page(account, page),
    );
    _paging = paging;
    _subscription = paging.changes.listen((_) => _onCollectionChanged());
    unawaited(Future<void>.microtask(paging.startInitialLoad));
    return CollectionsUiState(
      generation: generation,
      page: const PagedState<CollectionItem>(initial: LoadLoading()),
      busyKeys: _busyKeys(snapshot),
    );
  }

  Future<void> refresh() => _paging?.refresh() ?? Future<void>.value();
  Future<void> retryInitial() =>
      _paging?.retryInitial() ?? Future<void>.value();
  Future<void> retryRefresh() =>
      _paging?.retryRefresh() ?? Future<void>.value();
  Future<void> loadMore() => _paging?.loadMore() ?? Future<void>.value();
  Future<void> retryAppend() => _paging?.retryAppend() ?? Future<void>.value();
  Future<void> continueAfterPause() =>
      _paging?.continueAfterPause() ?? Future<void>.value();

  Future<bool> remove(CollectionItem item) async {
    final int? generation = _repository.current.generation;
    if (generation == null || !state.items.contains(item)) return false;
    final DataResult<void> result = await _repository.setCollected(
      generation,
      item.target,
      false,
    );
    if (!ref.mounted || generation != state.generation) return false;
    if (result is DataSuccess<void>) {
      _paging?.removeWhere((current) => current.target == item.target);
      return true;
    }
    return false;
  }

  void _onCollectionChanged() {
    final CollectionSnapshot snapshot = _repository.current;
    final paging = _paging;
    if (snapshot.generation != paging?.state.context) {
      _disposePaging();
      state = _startPaging(snapshot);
      return;
    }
    if (paging == null) return;
    // 跨页取消只由仓储判定。每次追加、重试和仓储通知都应用当前快照。
    final page = paging.state.page;
    state = CollectionsUiState(
      generation: snapshot.generation,
      page: page.copyWith(
        items: List<CollectionItem>.unmodifiable(
          page.items.where(
            (item) => snapshot.status(item.target).collected != false,
          ),
        ),
      ),
      busyKeys: _busyKeys(snapshot),
    );
  }

  Set<String> _busyKeys(CollectionSnapshot snapshot) =>
      Set<String>.unmodifiable(
        snapshot.statuses.entries
            .where(
              (MapEntry<String, CollectionStatus> entry) => entry.value.busy,
            )
            .map((MapEntry<String, CollectionStatus> entry) => entry.key),
      );
}
