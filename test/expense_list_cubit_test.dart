import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/expenses/expense_list_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

Expense expense(String id) => Expense.fromJson({
      'id': id,
      'amount': '1000.00',
      'categoryId': 'c1',
      'category': 'FOOD',
      'paymentMethod': 'CASH',
      'spentAt': '2026-10-17',
    });

class FakeApi extends Api {
  FakeApi() : super(ApiClient(baseUrl: 'https://gw.test'));
  final calls = <({DateTime month, String? category, int page})>[];
  int totalPages = 3;
  ApiException? error;

  @override
  Future<ExpensePage> expenses({required DateTime month, String? category, int page = 1}) async {
    calls.add((month: month, category: category, page: page));
    await Future<void>.delayed(Duration.zero);
    if (error != null) throw error!;
    return ExpensePage(items: [expense('p$page-a'), expense('p$page-b')], page: page, totalPages: totalPages);
  }
}

void main() {
  final oct = DateTime(2026, 10);

  test('refresh loads page 1, hasMore when totalPages 3', () async {
    final api = FakeApi();
    final cubit = ExpenseListCubit(api, month: oct);
    await cubit.refresh();
    expect(cubit.state.items.map((e) => e.id), ['p1-a', 'p1-b']);
    expect(cubit.state.page, 1);
    expect(cubit.state.hasMore, isTrue);
    expect(cubit.state.loading, isFalse);
  });

  test('loadMore appends page 2', () async {
    final cubit = ExpenseListCubit(FakeApi(), month: oct);
    await cubit.refresh();
    await cubit.loadMore();
    expect(cubit.state.items.map((e) => e.id), ['p1-a', 'p1-b', 'p2-a', 'p2-b']);
    expect(cubit.state.page, 2);
  });

  test('two concurrent loadMore → api called once for page 2, no duplicates', () async {
    final api = FakeApi();
    final cubit = ExpenseListCubit(api, month: oct);
    await cubit.refresh();
    await Future.wait([cubit.loadMore(), cubit.loadMore()]);
    expect(api.calls.where((c) => c.page == 2), hasLength(1));
    expect(cubit.state.items, hasLength(4));
  });

  test('loadMore when !hasMore → no call', () async {
    final api = FakeApi()..totalPages = 1;
    final cubit = ExpenseListCubit(api, month: oct);
    await cubit.refresh();
    await cubit.loadMore();
    expect(api.calls, hasLength(1));
  });

  test('setFilter passes category FOOD and month, resets items', () async {
    final api = FakeApi();
    final cubit = ExpenseListCubit(api, month: oct);
    await cubit.refresh();
    await cubit.loadMore();
    await cubit.setFilter(month: DateTime(2026, 9), category: 'FOOD');
    expect(api.calls.last, (month: DateTime(2026, 9), category: 'FOOD', page: 1));
    expect(cubit.state.items, hasLength(2));
    expect(cubit.state.category, 'FOOD');
  });

  test('error keeps items and sets error', () async {
    final api = FakeApi();
    final cubit = ExpenseListCubit(api, month: oct);
    await cubit.refresh();
    api.error = const ApiException(null, 'offline');
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(2));
    expect(cubit.state.error, 'offline');
    expect(cubit.state.loading, isFalse);
  });
}
