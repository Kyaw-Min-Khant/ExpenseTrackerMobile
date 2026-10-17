import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/features/fetch_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('load success → data set, loading false', () async {
    final cubit = FetchCubit<int>((_) async => 7, month: DateTime(2026, 10));
    await cubit.load();
    expect(cubit.state.data, 7);
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('load failure → error message, previous data kept', () async {
    var fail = false;
    final cubit = FetchCubit<int>((_) async => fail ? throw const ApiException(null, 'offline') : 7);
    await cubit.load();
    fail = true;
    await cubit.load();
    expect(cubit.state.data, 7);
    expect(cubit.state.error, 'offline');
    expect(cubit.state.loading, isFalse);
  });

  test('setMonth passes month to fetch and reloads', () async {
    final seen = <DateTime>[];
    final cubit = FetchCubit<int>((m) async {
      seen.add(m);
      return m.month;
    }, month: DateTime(2026, 10));
    await cubit.setMonth(DateTime(2026, 9));
    expect(seen, [DateTime(2026, 9)]);
    expect(cubit.state.month, DateTime(2026, 9));
    expect(cubit.state.data, 9);
  });
}
