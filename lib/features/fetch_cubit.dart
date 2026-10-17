// Month-scoped load: data, loading, error.
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/api_client.dart';

class FetchState<T> {
  const FetchState({required this.month, this.data, this.loading = false, this.error});

  final DateTime month;
  final T? data;
  final bool loading;
  final String? error;
}

class FetchCubit<T> extends Cubit<FetchState<T>> {
  FetchCubit(this._fetch, {DateTime? month}) : super(FetchState(month: month ?? _thisMonth()));

  final Future<T> Function(DateTime month) _fetch;

  static DateTime _thisMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  /// Reloads the current month, keeping the old data on screen while it loads or if it fails.
  Future<void> load() async {
    if (isClosed) return;
    final month = state.month;
    emit(FetchState(month: month, data: state.data, loading: true));
    try {
      final data = await _fetch(month);
      if (!isClosed && state.month == month) emit(FetchState(month: month, data: data));
    } catch (e) {
      if (!isClosed && state.month == month) emit(FetchState(month: month, data: state.data, error: errorText(e)));
    }
  }

  Future<void> setMonth(DateTime month) {
    emit(FetchState(month: month));
    return load();
  }
}
