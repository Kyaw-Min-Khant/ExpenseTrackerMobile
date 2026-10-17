// Regression tests for the final-review findings (Important #1–#7).
import 'dart:io';

import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/auth/auth_cubit.dart';
import 'package:expensetracker/features/expenses/expense_list_cubit.dart';
import 'package:expensetracker/features/expenses/transactions_page.dart';
import 'package:expensetracker/features/fetch_cubit.dart';
import 'package:expensetracker/features/more/categories_page.dart';
import 'package:expensetracker/features/shell.dart';
import 'package:expensetracker/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fakes.dart';

const generic = 'Something went wrong. Try again.';

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> pumpTransactions(WidgetTester tester, FakeShellApi api, {String? category}) async {
  phone(tester);
  final list = ExpenseListCubit(api, month: DateTime(2026, 10));
  if (category != null) {
    await list.setFilter(month: DateTime(2026, 10), category: category);
  } else {
    await list.refresh();
  }
  final cats = FetchCubit<List<Category>>((_) => api.categories());
  await cats.load();
  await tester.pumpWidget(RepositoryProvider<Api>.value(
    value: api,
    child: MultiBlocProvider(
      providers: [BlocProvider.value(value: list), BlocProvider.value(value: cats)],
      child: MaterialApp(home: Scaffold(body: TransactionsPage(onEdit: (_) {}, onChanged: () {}))),
    ),
  ));
}

void main() {
  group('#1 non-ApiException errors', () {
    test('FetchCubit shows a generic error instead of spinning', () async {
      final cubit = FetchCubit<int>((_) async => throw const FormatException('bad json'));
      await cubit.load();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.error, generic);
    });

    test('ExpenseListCubit stops loading on a non-ApiException', () async {
      final cubit = ExpenseListCubit(_ThrowingListApi(), month: DateTime(2026, 10));
      await cubit.refresh();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.error, generic);
    });

    test('AuthCubit.start falls back to loggedOut when storage throws', () async {
      final cubit = AuthCubit(FakeShellApi(), MemoryStore()..readError = Exception('keystore'));
      await cubit.start();
      expect(cubit.state.status, AuthStatus.loggedOut);
    });

    test('ApiClient maps a TLS handshake failure to the network message', () async {
      final c = ApiClient(
        baseUrl: 'https://gw.test',
        client: MockClient((_) async => throw const HandshakeException('bad cert')),
      );
      await expectLater(
        c.get('/x'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', startsWith("Can't reach server"))),
      );
    });
  });

  group('#2 categories recover after a failed first load', () {
    testWidgets('add-expense sheet reloads categories when they failed at startup', (tester) async {
      phone(tester);
      final api = FakeShellApi()..categoriesError = const ApiException(null, 'offline');
      await tester.pumpWidget(RepositoryProvider<Api>.value(
        value: api,
        child: const MaterialApp(home: Shell(email: 'a@b.c')),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add expense'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'FOOD'), findsOneWidget);
    });

    testWidgets('CategoriesPage offers Retry when loading failed', (tester) async {
      final api = FakeShellApi()..categoriesError = const ApiException(null, 'offline');
      final cats = FetchCubit<List<Category>>((_) => api.categories());
      await cats.load();
      await tester.pumpWidget(RepositoryProvider<Api>.value(
        value: api,
        child: BlocProvider.value(value: cats, child: MaterialApp(home: CategoriesPage(onChanged: () {}))),
      ));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(api.categoriesCalls, 2);
      expect(find.text('FOOD'), findsOneWidget);
    });
  });

  group('#3 category changes reach other screens', () {
    testWidgets('CategoriesPage calls onChanged after adding a category', (tester) async {
      final api = FakeShellApi();
      final cats = FetchCubit<List<Category>>((_) => api.categories());
      await cats.load();
      var changed = 0;
      await tester.pumpWidget(RepositoryProvider<Api>.value(
        value: api,
        child: BlocProvider.value(value: cats, child: MaterialApp(home: CategoriesPage(onChanged: () => changed++))),
      ));
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'PETS');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(changed, 1);
    });

    testWidgets('Transactions filter shows the active category even if it is no longer listed', (tester) async {
      await pumpTransactions(tester, FakeShellApi(), category: 'PETS');
      expect(find.text('PETS'), findsOneWidget);
    });
  });

  test('#4 an emptied note is sent so the server clears it', () {
    final input = ExpenseInput(
      amountMinor: 100,
      categoryId: 'c1',
      method: PaymentMethod.cash,
      spentAt: DateTime(2026, 10, 17),
      description: '  ',
    );
    expect(input.toJson()['description'], '');
    final noNote = ExpenseInput(amountMinor: 100, categoryId: 'c1', method: PaymentMethod.cash, spentAt: DateTime(2026, 10, 17));
    expect(noNote.toJson().containsKey('description'), isFalse);
  });

  testWidgets('#5 swipe-to-delete removes the row without a Dismissible error', (tester) async {
    final api = FakeShellApi()..expenseList = [fakeExpense('e1'), fakeExpense('e2')];
    await pumpTransactions(tester, api);
    api.expensesDelay = const Duration(seconds: 1);
    await tester.drag(find.byKey(const ValueKey('e1')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(api.deleted, ['e1']);
    expect(find.byKey(const ValueKey('e1')), findsNothing);
  });

  group('#6 logout closes pushed routes', () {
    testWidgets('a forced logout while on Budgets returns to Login', (tester) async {
      phone(tester);
      final api = FakeShellApi();
      final auth = AuthCubit(api, MemoryStore((token: 't', email: 'a@b.c')));
      await auth.start();
      await tester.pumpWidget(App(api: api, auth: auth));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Budgets'));
      await tester.pumpAndSettle();
      expect(find.text('Budgets repeat every month. Tap one to change its amount.'), findsOneWidget);
      await auth.logout();
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Budgets repeat every month. Tap one to change its amount.'), findsNothing);
    });

    test('FetchCubit.load after close does nothing', () async {
      final cubit = FetchCubit<int>((_) async => 1);
      await cubit.close();
      await expectLater(cubit.load(), completes);
    });
  });

  test('#7 loadMore does not retry by itself after an error', () async {
    final api = _CountingListApi();
    final cubit = ExpenseListCubit(api, month: DateTime(2026, 10));
    await cubit.refresh();
    api.fail = true;
    await cubit.loadMore();
    final calls = api.calls;
    await cubit.loadMore();
    await cubit.loadMore();
    expect(api.calls, calls);
    api.fail = false;
    await cubit.refresh();
    expect(cubit.state.error, isNull);
  });
}

class _ThrowingListApi extends FakeShellApi {
  @override
  Future<ExpensePage> expenses({required DateTime month, String? category, int page = 1}) async =>
      throw TypeError();
}

class _CountingListApi extends FakeShellApi {
  int calls = 0;
  bool fail = false;

  @override
  Future<ExpensePage> expenses({required DateTime month, String? category, int page = 1}) async {
    calls++;
    if (fail) throw const ApiException(null, 'offline');
    return ExpensePage(items: [fakeExpense('p$page')], page: page, totalPages: 5);
  }
}
