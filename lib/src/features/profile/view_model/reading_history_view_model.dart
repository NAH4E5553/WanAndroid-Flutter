import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wanandroid_flutter/src/core/reader/reading_history_provider.dart';
import 'package:wanandroid_flutter/src/data/repository/contract/reading_history_repository.dart';
import 'package:wanandroid_flutter/src/model/reading_history_entry.dart';

final NotifierProvider<ReadingHistoryViewModel, ReadingHistoryUiState>
readingHistoryViewModelProvider =
    NotifierProvider.autoDispose<
      ReadingHistoryViewModel,
      ReadingHistoryUiState
    >(ReadingHistoryViewModel.new);

enum HistoryReadFailure { reload, append }

class ReadingHistoryUiState {
  const ReadingHistoryUiState({
    this.entries = const <ReadingHistoryEntry>[],
    this.loading = true,
    this.hasMore = true,
    this.error,
  });

  final List<ReadingHistoryEntry> entries;
  final bool loading;
  final bool hasMore;
  final HistoryReadFailure? error;

  ReadingHistoryUiState copyWith({
    List<ReadingHistoryEntry>? entries,
    bool? loading,
    bool? hasMore,
    HistoryReadFailure? error,
    bool clearError = false,
  }) => ReadingHistoryUiState(
    entries: entries ?? this.entries,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    error: clearError ? null : error ?? this.error,
  );
}

class ReadingHistoryViewModel extends Notifier<ReadingHistoryUiState> {
  static const int _pageSize = 20;
  late final ReadingHistoryRepository _repository;
  StreamSubscription<int>? _subscription;
  int _loadEpoch = 0;
  bool _active = true;

  @override
  ReadingHistoryUiState build() {
    _active = true;
    _repository = ref.read(readingHistoryRepositoryProvider);
    ref.onDispose(() {
      _active = false;
      _loadEpoch++;
      unawaited(_subscription?.cancel());
    });
    unawaited(Future<void>.microtask(_start));
    return const ReadingHistoryUiState();
  }

  Future<void> _start() async {
    if (!_active) return;
    _subscription = _repository.changes.listen((_) => unawaited(reload()));
    await reload();
  }

  Future<void> reload() async {
    if (!_active) return;
    _loadEpoch++;
    await _load(reset: true);
  }

  Future<void> loadMore() =>
      state.error == HistoryReadFailure.reload ? reload() : _load();

  Future<bool> delete(String url) async {
    try {
      await _repository.delete(url);
      return _active;
    } on Object {
      return false;
    }
  }

  Future<bool> clear() async {
    try {
      await _repository.clear();
      return _active;
    } on Object {
      return false;
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (!_active || (!reset && (state.loading || !state.hasMore))) return;
    final int epoch = _loadEpoch;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final int loaded = state.entries.length;
      final entries = <ReadingHistoryEntry>[if (!reset) ...state.entries];
      // 变更后的偏移量可能已移动。读完原先可见的范围再一次性替换。
      bool hasMore;
      do {
        final rows = await _repository.page(
          offset: entries.length,
          limit: _pageSize,
        );
        if (!_active || epoch != _loadEpoch) return;
        entries.addAll(rows);
        hasMore = rows.length == _pageSize;
      } while (hasMore && entries.length < loaded);
      state = state.copyWith(
        entries: List<ReadingHistoryEntry>.unmodifiable(entries),
        hasMore: hasMore,
        loading: false,
        clearError: true,
      );
    } on Object {
      if (!_active || epoch != _loadEpoch) return;
      state = state.copyWith(
        loading: false,
        error: reset ? HistoryReadFailure.reload : HistoryReadFailure.append,
      );
    }
  }
}
