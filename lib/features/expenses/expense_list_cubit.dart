// Paged expenses for a month, with an optional category filter.
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../data/api.dart';
import '../../data/models.dart';

class ExpenseListState {
  const ExpenseListState({
    required this.month,
    this.category,
    this.items = const [],
    this.page = 0,
    this.hasMore = true,
    this.loading = false,
    this.error,
  });

  final DateTime month;
  final String? category;
  final List<Expense> items;
  final int page;
  final bool hasMore, loading;
  final String? error;
}

class ExpenseListCubit extends Cubit<ExpenseListState> {
  ExpenseListCubit(this.api, {DateTime? month})
      : super(ExpenseListState(month: month ?? DateTime(DateTime.now().year, DateTime.now().month)));

  final Api api;
  int _generation = 0;

  Future<void> refresh() => _load(1);

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    await _load(state.page + 1);
  }

  Future<void> setFilter({required DateTime month, String? category}) {
    emit(ExpenseListState(month: month, category: category));
    return refresh();
  }

  Future<void> _load(int page) async {
    final gen = ++_generation;
    final s = state;
    emit(_copy(s, loading: true));
    try {
      final p = await api.expenses(month: s.month, category: s.category, page: page);
      if (isClosed || gen != _generation) return;
      emit(ExpenseListState(
        month: s.month,
        category: s.category,
        items: page == 1 ? p.items : [...state.items, ...p.items],
        page: p.page,
        hasMore: p.hasMore,
      ));
    } on ApiException catch (e) {
      if (isClosed || gen != _generation) return;
      emit(_copy(state, loading: false, error: e.message));
    }
  }

  ExpenseListState _copy(ExpenseListState s, {required bool loading, String? error}) => ExpenseListState(
        month: s.month,
        category: s.category,
        items: s.items,
        page: s.page,
        hasMore: s.hasMore,
        loading: loading,
        error: error,
      );
}
