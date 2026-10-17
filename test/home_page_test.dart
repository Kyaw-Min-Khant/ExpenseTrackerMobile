import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/core/palette.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/fetch_cubit.dart';
import 'package:expensetracker/features/home/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

BudgetStatus status({String? category, required int limit, required int spent, bool exceeded = false}) =>
    BudgetStatus.fromJson({
      'budgetId': category ?? 'overall',
      'categoryId': category == null ? null : 'id-$category',
      'category': category,
      'limit': '$limit.00',
      'spent': '$spent.00',
      'remaining': '${limit - spent}.00',
      'percentUsed': spent * 100 / limit,
      'exceeded': exceeded || spent > limit,
    });

Future<void> pumpHome(
  WidgetTester tester,
  Future<List<BudgetStatus>> Function(DateTime) fetch, {
  DateTime? month,
  DateTime? now,
}) async {
  final cubit = FetchCubit<List<BudgetStatus>>(fetch, month: month ?? DateTime(2026, 10));
  await cubit.load();
  await tester.pumpWidget(MaterialApp(
    home: BlocProvider.value(
      value: cubit,
      child: HomePage(
        onManageBudgets: () {},
        onCategoryTap: (_, _) {},
        now: () => now ?? DateTime(2026, 10, 17),
      ),
    ),
  ));
}

void main() {
  testWidgets('allowance', (tester) async {
    await pumpHome(tester, (_) async => [status(limit: 1000000, spent: 680000)]);
    expect(find.text('21,333 MMK / day', findRichText: true), findsOneWidget);
    expect(find.text('for the next 15 days'), findsOneWidget);
    expect(find.text('320,000 MMK left · 68% used'), findsOneWidget);
  });

  testWidgets('last day → for today', (tester) async {
    await pumpHome(tester, (_) async => [status(limit: 1000000, spent: 680000)], now: DateTime(2026, 10, 31));
    expect(find.text('for today'), findsOneWidget);
  });

  testWidgets('over budget', (tester) async {
    await pumpHome(tester, (_) async => [status(limit: 1000000, spent: 1005000)]);
    expect(find.text('Over budget by'), findsOneWidget);
    expect(find.text('5,000 MMK', findRichText: true), findsOneWidget);
  });

  testWidgets('no overall budget', (tester) async {
    await pumpHome(tester, (_) async => [status(category: 'FOOD', limit: 300000, spent: 30000)]);
    expect(find.text('Set a monthly budget to see your daily allowance'), findsOneWidget);
    expect(find.text('Set budget'), findsOneWidget);
    expect(find.text('FOOD'), findsOneWidget);
  });

  testWidgets('80% banner', (tester) async {
    await pumpHome(tester, (_) async => [
          status(limit: 1000000, spent: 680000),
          status(category: 'FOOD', limit: 300000, spent: 276000),
        ]);
    expect(find.text('FOOD is at 92% of budget'), findsOneWidget);
  });

  testWidgets('past month', (tester) async {
    await pumpHome(tester, (_) async => [status(limit: 1000000, spent: 680000)], month: DateTime(2026, 9));
    expect(find.textContaining('Spent'), findsOneWidget);
    expect(find.textContaining('/ day', findRichText: true), findsNothing);
  });

  testWidgets('empty', (tester) async {
    await pumpHome(tester, (_) async => []);
    expect(find.text('Create your first budget'), findsOneWidget);
  });

  testWidgets('error + retry', (tester) async {
    var calls = 0;
    await pumpHome(tester, (_) async {
      calls++;
      throw const ApiException(null, "Can't reach server. Check your connection and try again.");
    });
    expect(find.text("Can't reach server. Check your connection and try again."), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('next month disabled on current month', (tester) async {
    await pumpHome(tester, (_) async => [status(limit: 1000000, spent: 680000)]);
    final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
    expect(next.onPressed, isNull);
  });

  test('budgetColors thresholds', () {
    expect(budgetColors(79.9, false).text, Palette.ok);
    expect(budgetColors(80, false).text, Palette.warn);
    expect(budgetColors(100, false).text, Palette.over);
    expect(budgetColors(50, true).text, Palette.over);
  });
}
