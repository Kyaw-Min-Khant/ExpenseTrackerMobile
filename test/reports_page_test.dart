import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/fetch_cubit.dart';
import 'package:expensetracker/features/reports/reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

MonthlyReport report({int count = 32}) => MonthlyReport.fromJson({
      'month': '2026-10',
      'totalIncome': '1200000.00',
      'totalExpense': count == 0 ? '0.00' : '680000.00',
      'net': count == 0 ? '1200000.00' : '520000.00',
      'expenseCount': count,
      'byCategory': [
        if (count > 0) {'categoryId': 'c1', 'category': 'FOOD', 'total': '276000.00', 'count': 14},
      ],
      'byPaymentMethod': [
        if (count > 0) {'paymentMethod': 'KBZ_PAY', 'total': '352000.00', 'count': 12},
      ],
      'byDay': [
        if (count > 0) {'date': '2026-10-16', 'total': '245500.00'},
      ],
    });

Future<void> pumpReports(WidgetTester tester, MonthlyReport r) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final cubit = FetchCubit<MonthlyReport>((_) async => r, month: DateTime(2026, 10));
  await cubit.load();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: BlocProvider.value(value: cubit, child: const ReportsPage())),
  ));
}

void main() {
  testWidgets('renders totals and breakdown rows', (tester) async {
    await pumpReports(tester, report());
    expect(find.text('1,200,000 MMK'), findsOneWidget);
    expect(find.text('680,000 MMK'), findsOneWidget);
    expect(find.text('+520,000 MMK'), findsOneWidget);
    expect(find.text('FOOD'), findsOneWidget);
    // The payment section sits below the donut and day chart, so scroll to it.
    await tester.scrollUntilVisible(find.text('KBZPay'), 200);
    expect(find.text('KBZPay'), findsOneWidget);
    expect(find.text('276,000 MMK · 14 items'), findsOneWidget);
  });

  testWidgets('empty month → No expenses this month', (tester) async {
    await pumpReports(tester, report(count: 0));
    expect(find.text('No expenses this month'), findsOneWidget);
  });
}
