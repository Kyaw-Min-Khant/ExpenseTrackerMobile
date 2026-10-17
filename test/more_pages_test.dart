import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/fetch_cubit.dart';
import 'package:expensetracker/features/more/budgets_page.dart';
import 'package:expensetracker/features/more/categories_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

Budget budget(String? category, int amount) => Budget.fromJson({
      'id': 'b-${category ?? 'overall'}',
      'categoryId': category == null ? null : 'id-$category',
      'category': category,
      'amount': '$amount.00',
    });

Category category(String name, {bool custom = false}) =>
    Category.fromJson({'id': 'id-$name', 'name': name, 'userId': custom ? 'u1' : null});

class FakeApi extends Api {
  FakeApi(this.list) : super(ApiClient(baseUrl: 'https://gw.test'));
  final List<Budget> list;
  final created = <({String? categoryId, int amountMinor})>[];
  ApiException? error;

  @override
  Future<List<Budget>> budgets() async => list;

  @override
  Future<void> createBudget({String? categoryId, required int amountMinor}) async {
    if (error != null) throw error!;
    created.add((categoryId: categoryId, amountMinor: amountMinor));
  }
}

Future<void> pumpPage(WidgetTester tester, Api api, Widget page, List<Category> categories) async {
  final cubit = FetchCubit<List<Category>>((_) async => categories);
  await cubit.load();
  await tester.pumpWidget(RepositoryProvider<Api>.value(
    value: api,
    child: BlocProvider.value(value: cubit, child: MaterialApp(home: page)),
  ));
  await tester.pumpAndSettle();
}

Future<void> addOverall(WidgetTester tester) async {
  await tester.tap(find.text('Add budget'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('budgetAmount')), '300,000');
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  final cats = [category('FOOD'), category('TRANSPORT')];

  testWidgets('budgets: overall pinned first as "Overall monthly"', (tester) async {
    await pumpPage(tester, FakeApi([budget('FOOD', 300000), budget(null, 1000000)]), BudgetsPage(onChanged: () {}), cats);
    expect(tester.getTopLeft(find.text('Overall monthly')).dy, lessThan(tester.getTopLeft(find.text('FOOD')).dy));
  });

  testWidgets('budgets: create overall → createBudget(categoryId: null, amountMinor: 30000000)', (tester) async {
    final api = FakeApi([budget('FOOD', 300000)]);
    var changed = 0;
    await pumpPage(tester, api, BudgetsPage(onChanged: () => changed++), cats);
    await addOverall(tester);
    expect(api.created, [(categoryId: null, amountMinor: 30000000)]);
    expect(changed, 1);
  });

  testWidgets('budgets: 409 message shown in dialog', (tester) async {
    final api = FakeApi([])..error = const ApiException(409, 'A budget already exists for this category');
    await pumpPage(tester, api, BudgetsPage(onChanged: () {}), cats);
    await addOverall(tester);
    expect(find.text('A budget already exists for this category'), findsOneWidget);
    expect(find.text('New budget'), findsOneWidget);
  });

  testWidgets('categories: default row has lock icon and no delete button', (tester) async {
    await pumpPage(tester, FakeApi([]), const CategoriesPage(), [category('FOOD'), category('PETS', custom: true)]);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.byTooltip('Delete PETS'), findsOneWidget);
    expect(find.byTooltip('Delete FOOD'), findsNothing);
  });
}
