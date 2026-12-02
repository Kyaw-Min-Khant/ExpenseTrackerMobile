// One method per v1 endpoint. Returns models or throws ApiException.

import 'dart:convert';
import 'dart:typed_data';

import '../core/api_client.dart';
import '../core/money.dart';
import '../core/month.dart';
import 'models.dart';

const _e = '/v1/api/expenses';

class Api {
  Api(this.client);

  final ApiClient client;

  /// Gateway login. Token is read from `data.token`, else top-level `token`.
  Future<({String token, String? email})> login(
    String email,
    String password,
  ) async {
    final j = await client.post('/v1/api/auth/login', {
      'email': email,
      'password': password,
    });
    final data = j['data'] is Map
        ? j['data'] as Json
        : const <String, dynamic>{};
    final user = (data['user'] ?? j['user']) as Map?;
    final token = (data['token'] ?? j['token']) as String?;
    if (token == null) {
      throw const ApiException(null, 'Login response had no token');
    }
    return (token: token, email: user?['email'] as String?);
  }

  Future<List<Category>> categories() async =>
      _list(await client.get('$_e/categories')).map(Category.fromJson).toList();

  Future<Category> createCategory(String name, {String? description}) async =>
      Category.fromJson(
        (await client.post('$_e/categories', {
              'name': name,
              'description': ?description,
            }))['data']
            as Json,
      );

  Future<void> updateCategory(String id, String name) =>
      client.put('$_e/categories/$id', {'name': name});

  Future<void> deleteCategory(String id) => client.delete('$_e/categories/$id');

  Future<ExpensePage> expenses({
    required DateTime month,
    String? category,
    int page = 1,
  }) async {
    final range = monthRange(month);
    final j = await client.get(
      _e,
      query: {
        'startDate': range.start,
        'endDate': range.end,
        'category': ?category,
        'page': '$page',
        'limit': '20',
      },
    );
    final p = j['pagination'] as Json? ?? const {};
    return ExpensePage(
      items: _list(j).map(Expense.fromJson).toList(),
      page: p['page'] as int? ?? page,
      totalPages: p['totalPages'] as int? ?? page,
    );
  }

  Future<(Expense, List<BudgetWarning>)> createExpense(
    ExpenseInput input,
  ) async => _withWarnings(await client.post(_e, input.toJson()));

  Future<(Expense, List<BudgetWarning>)> updateExpense(
    String id,
    ExpenseInput input,
  ) async => _withWarnings(await client.put('$_e/$id', input.toJson()));

  Future<void> deleteExpense(String id) => client.delete('$_e/$id');

  Future<List<Budget>> budgets() async =>
      _list(await client.get('$_e/budgets')).map(Budget.fromJson).toList();

  Future<void> createBudget({String? categoryId, required int amountMinor}) =>
      client.post('$_e/budgets', {
        'categoryId': ?categoryId,
        'amount': toApiString(amountMinor),
        'currency': 'MMK',
      });

  Future<void> updateBudget(String id, int amountMinor) => client.put(
    '$_e/budgets/$id',
    {'amount': toApiString(amountMinor), 'currency': 'MMK'},
  );

  Future<void> deleteBudget(String id) => client.delete('$_e/budgets/$id');

  Future<List<BudgetStatus>> budgetStatus(DateTime month) async {
    final j = await client.get(
      '$_e/budgets/status',
      query: {'month': monthKey(month)},
    );
    return [
      for (final b in (j['data'] as Json)['budgets'] as List)
        BudgetStatus.fromJson(b as Json),
    ];
  }

  Future<MonthlyReport> monthlyReport(DateTime month) async =>
      MonthlyReport.fromJson(
        (await client.get(
              '$_e/reports/monthly',
              query: {'month': monthKey(month)},
            ))['data']
            as Json,
      );

  /// AI reads a slip photo; nothing is saved.
  Future<SlipDraft> scanSlip(Uint8List image) async => SlipDraft.fromJson(
    (await client.post('$_e/scan', {'image': base64Encode(image)}))['data']
        as Json,
  );

  List<Json> _list(Json j) => (j['data'] as List).cast<Json>();

  (Expense, List<BudgetWarning>) _withWarnings(Json j) => (
    Expense.fromJson(j['data'] as Json),
    [
      for (final w in j['budgetWarnings'] as List? ?? const [])
        BudgetWarning.fromJson(w as Json),
    ],
  );
}
