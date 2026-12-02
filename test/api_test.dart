import 'dart:convert';
import 'dart:typed_data';

import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final requests = <http.Request>[];

Api apiReturning(Object body, {int status = 200}) {
  requests.clear();
  return Api(ApiClient(
    baseUrl: 'https://gw.test',
    client: MockClient((r) async {
      requests.add(r);
      return http.Response(jsonEncode(body), status);
    }),
  ));
}

const expenseJson = {
  'id': 'e1',
  'amount': '5000.00',
  'currency': 'MMK',
  'categoryId': 'c1',
  'category': 'FOOD',
  'paymentMethod': 'CASH',
  'description': null,
  'spentAt': '2026-10-17',
  'recurringId': null,
};

final input = ExpenseInput(
  amountMinor: 500000,
  categoryId: 'c1',
  method: PaymentMethod.cash,
  spentAt: DateTime(2026, 10, 17),
);

void main() {
  test('expenses() query', () async {
    final api = apiReturning({
      'success': true,
      'data': [expenseJson],
      'pagination': {'page': 2, 'limit': 20, 'total': 42, 'totalPages': 3},
    });
    final page = await api.expenses(month: DateTime(2026, 10), category: 'FOOD', page: 2);
    expect(requests.single.url.path, '/v1/api/expenses');
    expect(requests.single.url.queryParameters, {
      'startDate': '2026-10-01',
      'endDate': '2026-10-31',
      'category': 'FOOD',
      'page': '2',
      'limit': '20',
    });
    expect(page.items.single.amountMinor, 500000);
    expect(page.totalPages, 3);
    expect(page.hasMore, isTrue);
  });

  test('createExpense parses budgetWarnings', () async {
    final api = apiReturning({
      'success': true,
      'data': expenseJson,
      'budgetWarnings': [
        {'budgetId': 'b1', 'category': 'FOOD', 'limit': '300000.00', 'spent': '276000.00', 'percentUsed': 92, 'exceeded': false},
      ],
    }, status: 201);
    final (_, warnings) = await api.createExpense(input);
    expect(requests.single.method, 'POST');
    expect(warnings.single.message, 'FOOD budget 92% used');
  });

  test('createExpense without budgetWarnings → empty list', () async {
    final api = apiReturning({'success': true, 'data': expenseJson}, status: 201);
    final (expense, warnings) = await api.createExpense(input);
    expect(expense.id, 'e1');
    expect(warnings, isEmpty);
  });

  test('createBudget overall omits categoryId, amount as string', () async {
    final api = apiReturning({'success': true, 'data': {}}, status: 201);
    await api.createBudget(amountMinor: 30000000);
    expect(requests.single.url.path, '/v1/api/expenses/budgets');
    expect(jsonDecode(requests.single.body), {'amount': '300000.00', 'currency': 'MMK'});
  });

  test('login reads data.token and data.user.email', () async {
    final api = apiReturning({
      'success': true,
      'data': {'token': 'jwt1', 'user': {'email': 'a@b.c'}},
    });
    final s = await api.login('a@b.c', 'pw');
    expect(requests.single.url.path, '/v1/api/auth/login');
    expect(jsonDecode(requests.single.body), {'email': 'a@b.c', 'password': 'pw'});
    expect(s.token, 'jwt1');
    expect(s.email, 'a@b.c');
  });

  test('login falls back to top-level token; email null when absent', () async {
    final api = apiReturning({'success': true, 'token': 'jwt2'});
    final s = await api.login('a@b.c', 'pw');
    expect(s.token, 'jwt2');
    expect(s.email, isNull);
  });

  test('budgetStatus reads data.budgets with month=2026-10', () async {
    final api = apiReturning({
      'success': true,
      'data': {
        'month': '2026-10',
        'budgets': [
          {'budgetId': 'b1', 'categoryId': null, 'category': null, 'limit': '1000000.00', 'spent': '680000.00',
            'remaining': '320000.00', 'percentUsed': 68, 'exceeded': false},
        ],
      },
    });
    final list = await api.budgetStatus(DateTime(2026, 10, 17));
    expect(requests.single.url.path, '/v1/api/expenses/budgets/status');
    expect(requests.single.url.queryParameters, {'month': '2026-10'});
    expect(list.single.isOverall, isTrue);
  });

  test('scanSlip posts base64 image, nulls stay null', () async {
    final api = apiReturning({
      'success': true,
      'data': {'amount': '12500.00', 'categoryId': 'c1', 'category': 'FOOD', 'paymentMethod': 'KBZ_PAY',
        'spentAt': '2026-10-20', 'description': 'Lunch at Feel'},
    });
    final d = await api.scanSlip(Uint8List.fromList([1, 2, 3]));
    expect(requests.single.method, 'POST');
    expect(requests.single.url.path, '/v1/api/expenses/scan');
    expect(jsonDecode(requests.single.body), {'image': base64Encode([1, 2, 3])});
    expect([d.amountMinor, d.categoryId, d.method, d.date, d.note],
        [1250000, 'c1', PaymentMethod.kbzPay, DateTime(2026, 10, 20), 'Lunch at Feel']);

    final empty = await apiReturning({
      'success': true,
      'data': {'amount': null, 'categoryId': null, 'category': null, 'paymentMethod': null, 'spentAt': null,
        'description': null},
    }).scanSlip(Uint8List(0));
    expect([empty.amountMinor, empty.categoryId, empty.method, empty.date, empty.note], everyElement(isNull));
  });
}
