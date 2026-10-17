import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/data/models.dart';
import 'package:expensetracker/features/auth/session_store.dart';

Expense fakeExpense(String id, {String category = 'FOOD'}) => Expense.fromJson({
      'id': id,
      'amount': '1000.00',
      'categoryId': 'id-$category',
      'category': category,
      'paymentMethod': 'CASH',
      'spentAt': '2026-10-17',
    });

Category fakeCategory(String name, {bool custom = false}) =>
    Category.fromJson({'id': 'id-$name', 'name': name, 'userId': custom ? 'u1' : null});

final emptyReport = MonthlyReport.fromJson({
  'totalIncome': '0.00',
  'totalExpense': '0.00',
  'net': '0.00',
  'expenseCount': 0,
  'byCategory': [],
  'byPaymentMethod': [],
  'byDay': [],
});

/// In-memory Api for widget tests that build whole screens.
class FakeShellApi extends Api {
  FakeShellApi() : super(ApiClient(baseUrl: 'https://gw.test'));

  List<Category> categoryList = [fakeCategory('FOOD')];
  List<Expense> expenseList = [];

  /// Simulated network latency for expenses().
  Duration expensesDelay = Duration.zero;

  /// Thrown by the next categories() call, then cleared.
  Object? categoriesError;
  int categoriesCalls = 0;
  final deleted = <String>[];

  @override
  Future<List<Category>> categories() async {
    categoriesCalls++;
    final e = categoriesError;
    categoriesError = null;
    if (e != null) throw e;
    return categoryList;
  }

  @override
  Future<List<BudgetStatus>> budgetStatus(DateTime month) async => [];

  @override
  Future<List<Budget>> budgets() async => [];

  @override
  Future<MonthlyReport> monthlyReport(DateTime month) async => emptyReport;

  @override
  Future<ExpensePage> expenses({required DateTime month, String? category, int page = 1}) async {
    if (expensesDelay > Duration.zero) await Future<void>.delayed(expensesDelay);
    return ExpensePage(items: expenseList, page: 1, totalPages: 1);
  }

  @override
  Future<void> deleteExpense(String id) async {
    deleted.add(id);
    expenseList = expenseList.where((e) => e.id != id).toList();
  }

  @override
  Future<Category> createCategory(String name, {String? description}) async =>
      fakeCategory(name, custom: true);
}

class MemoryStore extends SessionStore {
  MemoryStore([this.saved]);
  ({String token, String email})? saved;
  Object? readError;

  @override
  Future<({String token, String email})?> read() async {
    if (readError != null) throw readError!;
    return saved;
  }

  @override
  Future<void> save(String token, String email) async => saved = (token: token, email: email);

  @override
  Future<void> clear() async => saved = null;
}
