import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/core/month.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/data/slip_reader.dart';
import 'package:expensetracker/features/expenses/expense_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

class FakeApi extends Api {
  FakeApi() : super(ApiClient(baseUrl: 'https://gw.test'));
  final created = <ExpenseInput>[];
  final deleted = <String>[];
  ApiException? error;
  final warnings = [BudgetWarning.fromJson({'category': 'FOOD', 'percentUsed': 92, 'exceeded': false})];

  @override
  Future<(Expense, List<BudgetWarning>)> createExpense(ExpenseInput input) async {
    if (error != null) throw error!;
    created.add(input);
    return (expense, warnings);
  }

  @override
  Future<void> deleteExpense(String id) async => deleted.add(id);
}

class FakeSlipReader extends SlipReader {
  FakeSlipReader() : super(FakeApi());

  @override
  Future<SlipDraft?> scan(ImageSource source) async => SlipDraft(
      amountMinor: 1250000, categoryId: 'c2', method: PaymentMethod.ayaPay, date: DateTime(2026, 10, 20), note: 'Grab');
}

final expense = Expense.fromJson({
  'id': 'e1',
  'amount': '5000.00',
  'categoryId': 'c1',
  'category': 'FOOD',
  'paymentMethod': 'KBZ_PAY',
  'description': 'Lunch',
  'spentAt': '2026-10-16',
});

final categories = [
  Category.fromJson({'id': 'c1', 'name': 'FOOD', 'userId': null}),
  Category.fromJson({'id': 'c2', 'name': 'TRANSPORT', 'userId': null}),
];

const amountError = 'Enter an amount greater than 0 (max 2 decimals)';

/// Opens the sheet from a button; returns a getter for what it popped with.
Future<List<BudgetWarning>? Function()> openSheet(WidgetTester tester, FakeApi api,
    {Expense? existing, SlipReader? slipReader}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  List<BudgetWarning>? result;
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await showExpenseSheet(context,
              api: api, categories: categories, existing: existing, slipReader: slipReader),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => result;
}

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty amount → validation, no api call', (tester) async {
    final api = FakeApi();
    await openSheet(tester, api);
    await tester.tap(find.text('FOOD'));
    await save(tester);
    expect(find.text(amountError), findsOneWidget);
    expect(api.created, isEmpty);
  });

  testWidgets('5000.555 → validation', (tester) async {
    final api = FakeApi();
    await openSheet(tester, api);
    await tester.enterText(find.byKey(const Key('amount')), '5000.555');
    await tester.tap(find.text('FOOD'));
    await save(tester);
    expect(find.text(amountError), findsOneWidget);
    expect(api.created, isEmpty);
  });

  testWidgets('no category picked → Pick a category', (tester) async {
    final api = FakeApi();
    await openSheet(tester, api);
    await tester.enterText(find.byKey(const Key('amount')), '5000');
    await save(tester);
    expect(find.text('Pick a category'), findsOneWidget);
    expect(api.created, isEmpty);
  });

  testWidgets('valid save', (tester) async {
    final api = FakeApi();
    final result = await openSheet(tester, api);
    await tester.enterText(find.byKey(const Key('amount')), '5,000');
    await tester.tap(find.text('FOOD'));
    await save(tester);
    final input = api.created.single;
    expect(input.amountMinor, 500000);
    expect(input.categoryId, 'c1');
    expect(input.method, PaymentMethod.cash);
    expect(dateKey(input.spentAt), dateKey(DateTime.now()));
    expect(result(), same(api.warnings));
    expect(find.text('New expense'), findsNothing);
  });

  testWidgets('api error shown inline, sheet stays open', (tester) async {
    final api = FakeApi()..error = const ApiException(400, 'Amount too large');
    final result = await openSheet(tester, api);
    await tester.enterText(find.byKey(const Key('amount')), '5000');
    await tester.tap(find.text('FOOD'));
    await save(tester);
    expect(find.text('Amount too large'), findsOneWidget);
    expect(find.text('New expense'), findsOneWidget);
    expect(result(), isNull);
  });

  testWidgets('scan slip fills the form, then saves', (tester) async {
    final api = FakeApi();
    await openSheet(tester, api, slipReader: FakeSlipReader());
    await tester.tap(find.text('From gallery'));
    await tester.pumpAndSettle();
    expect(find.text('12,500'), findsOneWidget);
    expect(find.text('Grab'), findsOneWidget);
    await save(tester);
    final input = api.created.single;
    expect(input.amountMinor, 1250000);
    expect(input.categoryId, 'c2');
    expect(input.method, PaymentMethod.ayaPay);
    expect(dateKey(input.spentAt), '2026-10-20');
    expect(input.description, 'Grab');
  });

  testWidgets('no slip reader → no scan buttons', (tester) async {
    await openSheet(tester, FakeApi());
    expect(find.text('Scan slip'), findsNothing);
  });

  testWidgets('edit → delete confirmed → deleteExpense called, result is empty list', (tester) async {
    final api = FakeApi();
    final result = await openSheet(tester, api, existing: expense);
    expect(find.text('Edit expense'), findsOneWidget);
    expect(find.text('5,000'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete expense'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this expense?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(api.deleted, ['e1']);
    expect(result(), isEmpty);
  });
}
