# Expense Tracker App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a budget-first Flutter app (Android + iOS) on the Expense Tracker API. It has login, a daily-allowance home screen, expenses CRUD/list, budgets, categories, and a monthly report.

**Architecture:** One `ApiClient` (http + Bearer + error mapping) feeds one `Api` class that returns plain models (money as `int` minor units). UI state uses Cubits: `AuthCubit`, a generic month-scoped `FetchCubit<T>`, and a paging `ExpenseListCubit`. An auth gate in `main.dart` switches between Login and a 4-tab `Shell`.

**Tech Stack:** Flutter 3.47 / Dart ^3.13, `flutter_bloc`, `http`, `flutter_secure_storage`, `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-10-16-expense-app-design.md` (screens: Part 1; architecture: Part 2). Raw API spec: `https://expense-service-8i5i.onrender.com/api-docs.json`.

## Global Constraints

- Dependencies: **only** `flutter_bloc`, `http`, `flutter_secure_storage` (added with `flutter pub add`). Tests use `flutter_test` + `package:http/testing.dart`. Nothing else.
- Money is `int` minor units everywhere (`"5000.00"` → `500000`). A double appears only in `toApiNumber` for the expense JSON `amount`. Every write sends `"currency": "MMK"`.
- Base URL is `const String.fromEnvironment('API_BASE_URL')`. Paths: login `/v1/api/auth/login`, everything else `/v1/api/expenses/...`.
- Headers: `Authorization: Bearer <token>` when a token is set; `Content-Type: application/json`.
- Response envelope: `{ success, data, message?, pagination?, budgetWarnings? }`; errors `{ success:false, error }`.
- Payment methods: `CASH`→"Cash", `KBZ_PAY`→"KBZPay", `AYA_PAY`→"AYA Pay", `ONLINE_PAYMENT`→"Online". Default `CASH`.
- Budget colours: green `< 80%`, amber `80% – <100%`, red (`colorScheme.error`) `≥ 100%` or `exceeded`.
- UI: English strings, Material 3, `ColorScheme.fromSeed(seedColor: Colors.teal)`, light + dark, `ThemeMode.system`.
- Platforms: Android + iOS only. Don't touch `web/`.
- `flutter analyze` must be clean and `flutter test` green at the end of every task.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`.

## Review Focus

1. **Amount typed as `5,000`, `5000.555`, `0`, or `abc`:** accept the first as 500000; reject the others inline and never send them. Tests: Task 1 `parseAmountInput`, Task 6 sheet validation.
2. **Render cold start or no network:** a request taking >60 s or failing at the socket shows "Can't reach server. Check your connection and try again." with Retry. No crash and no endless spinner. Tests: Task 2 timeout/ClientException, Task 5 home error state.
3. **Proxy returns an HTML 502:** the app shows "Request failed (502)" instead of throwing a `FormatException`. Test: Task 2.
4. **Last day of the month, over budget, or leap February:** the allowance reads "for today", "Over budget by X", and the date range ends on `2028-02-29`. Tests: Task 1, Task 5.
5. **Fast scrolling fires `loadMore` twice:** page 2 is fetched once and has no duplicate rows. A wrong password (401 with no session) doesn't trigger the logout callback. Tests: Task 7, Task 2/4.

---

### Task 1: Project setup, money & month helpers

**Files:**
- Modify: `pubspec.yaml` (via `flutter pub add`)
- Create: `lib/core/money.dart`, `lib/core/month.dart`
- Test: `test/money_test.dart`, `test/month_test.dart`

**Interfaces:**
- Produces (`money.dart`): `int parseMinor(String s)`, `int? parseAmountInput(String s)`, `String toApiString(int minor)`, `num toApiNumber(int minor)`, `String formatMmk(int minor)`, `int dailyAllowanceMinor(int remainingMinor, int daysLeft)`
- Produces (`month.dart`): `String monthKey(DateTime d)`, `String dateKey(DateTime d)`, `DateTime addMonths(DateTime month, int n)`, `({String start, String end}) monthRange(DateTime month)`, `int daysLeftInMonth(DateTime today)`, `String monthLabel(DateTime d)`, `String shortDate(DateTime d)`

- [ ] **Step 1: Init git and add packages**

```bash
cd /Users/kyawminkhant/Tesing/expensetracker
git init && git add -A && git commit -m "chore: flutter template"
flutter pub add flutter_bloc http flutter_secure_storage
```
Expected: `pubspec.yaml` lists the three packages; `flutter pub get` succeeds.

- [ ] **Step 2: Write failing tests**

```dart
// test/money_test.dart
test('parseMinor', () {
  expect(parseMinor('5000.00'), 500000);
  expect(parseMinor('5000'), 500000);
  expect(parseMinor('12.5'), 1250);
  expect(parseMinor('-8000.00'), -800000);
});
test('parseAmountInput', () {
  expect(parseAmountInput('5,000'), 500000);
  expect(parseAmountInput(' 12.5 '), 1250);
  expect(parseAmountInput('5000.555'), isNull);
  expect(parseAmountInput('0'), isNull);
  expect(parseAmountInput('abc'), isNull);
  expect(parseAmountInput(''), isNull);
});
test('api conversions', () {
  expect(toApiString(30000000), '300000.00');
  expect(toApiString(1250), '12.50');
  expect(toApiNumber(500000), 5000);
  expect(toApiNumber(1250), 12.5);
});
test('formatMmk', () {
  expect(formatMmk(2133300), '21,333 MMK');
  expect(formatMmk(500050), '5,000.50 MMK');
  expect(formatMmk(-800000), '-8,000 MMK');
  expect(formatMmk(0), '0 MMK');
  expect(formatMmk(100000000), '1,000,000 MMK');
});
test('dailyAllowanceMinor floors to whole MMK', () {
  expect(dailyAllowanceMinor(32000000, 15), 2133300);
  expect(dailyAllowanceMinor(50000, 1), 50000);
  expect(dailyAllowanceMinor(-100, 5), 0);
});

// test/month_test.dart
test('keys', () {
  expect(monthKey(DateTime(2026, 1, 9)), '2026-01');
  expect(dateKey(DateTime(2026, 10, 5)), '2026-10-05');
});
test('addMonths rolls over years', () {
  expect(monthKey(addMonths(DateTime(2026, 12), 1)), '2027-01');
  expect(monthKey(addMonths(DateTime(2026, 1), -1)), '2025-12');
});
test('monthRange', () {
  expect(monthRange(DateTime(2026, 10)), (start: '2026-10-01', end: '2026-10-31'));
  expect(monthRange(DateTime(2028, 2)).end, '2028-02-29');
});
test('daysLeftInMonth counts today', () {
  expect(daysLeftInMonth(DateTime(2026, 10, 17)), 15);
  expect(daysLeftInMonth(DateTime(2026, 10, 31)), 1);
  expect(daysLeftInMonth(DateTime(2026, 10, 1)), 31);
});
test('labels', () {
  expect(monthLabel(DateTime(2026, 10)), 'October 2026');
  expect(shortDate(DateTime(2026, 10, 17)), 'Sat, 17 Oct');
});
```

- [ ] **Step 3: Run** `flutter test test/money_test.dart test/month_test.dart`. Expected: FAIL (files missing).

- [ ] **Step 4: Implement both files**

`parseAmountInput`: strip `,` and whitespace, match `^\d+(\.\d{1,2})?$`, then `parseMinor`, and return `null` if `<= 0`. `formatMmk`: inserts the thousands separators by hand (no `intl`) and omits `.00`. `dailyAllowanceMinor`: `remaining <= 0 ? 0 : (remaining ~/ daysLeft) ~/ 100 * 100`. `monthRange` end = `DateTime(y, m + 1, 0)`. Month and weekday names come from const lists.

- [ ] **Step 5: Run** the same tests, then `flutter analyze`. Expected: PASS, no issues.

- [ ] **Step 6: Commit** `feat: money and month helpers`

---

### Task 2: ApiClient

**Files:**
- Create: `lib/core/api_client.dart`
- Test: `test/api_client_test.dart`

**Interfaces:**
- Produces:
```dart
class ApiException implements Exception {
  const ApiException(this.status, this.message);
  final int? status; final String message;
  @override String toString() => message;
}
class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client, this.timeout = const Duration(seconds: 60)});
  final String baseUrl; final Duration timeout;
  String? token;
  void Function()? onUnauthorized;
  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query});
  Future<Map<String, dynamic>> post(String path, [Object? body]);
  Future<Map<String, dynamic>> put(String path, [Object? body]);
  Future<Map<String, dynamic>> delete(String path);
}
```
Error copy (exact): 403 → `Server configuration error (must go through gateway)`; network/timeout → `Can't reach server. Check your connection and try again.`; 401 → API `error` or `Session expired`; other non-2xx → API `error`, else `Request failed (<status>)`.

- [ ] **Step 1: Write failing tests** (each uses `MockClient` from `package:http/testing.dart`; `base = 'https://gw.test'`)

```dart
test('GET builds url, sends Bearer, decodes body', ...)
  // query {'page':'2'} → request.url == Uri.parse('https://gw.test/v1/api/expenses?page=2')
  // headers['Authorization'] == 'Bearer t'; result == {'success': true, 'data': []}
test('no token → no Authorization header', ...)
test('POST sends JSON body with content-type', ...)   // jsonDecode(request.body) == {'a': 1}
test('400 → ApiException with API error', ...)       // status 400, message 'Amount must be positive'
test('401 with token → onUnauthorized once, throws 401', ...)
test('401 without token → onUnauthorized NOT called', ...)
test('403 → gateway message', ...)
test('502 HTML body → Request failed (502)', ...)
test('ClientException → network message, status null', ...)
test('timeout → network message', ...)  // MockClient delays 50 ms, ApiClient timeout 10 ms
```

- [ ] **Step 2: Run** `flutter test test/api_client_test.dart`. Expected: FAIL.

- [ ] **Step 3: Implement.** A private `_send(method, path, {query, body})` wraps the request in `.timeout(timeout)` and catches `TimeoutException`, `http.ClientException` and `SocketException` → network `ApiException`. JSON decode failure → `Request failed (<status>)`. An empty 2xx body returns `{}`.

- [ ] **Step 4: Run** tests + `flutter analyze`. Expected: PASS.

- [ ] **Step 5: Commit** `feat: api client with error mapping`

---

### Task 3: Models & Api

**Files:**
- Create: `lib/data/models.dart`, `lib/data/api.dart`
- Test: `test/models_test.dart`, `test/api_test.dart`

**Interfaces:**
- Consumes: Task 1 money/month helpers; Task 2 `ApiClient`, `ApiException`.
- Produces (`models.dart`):
```dart
enum PaymentMethod { cash('CASH','Cash'), kbzPay('KBZ_PAY','KBZPay'), ayaPay('AYA_PAY','AYA Pay'), online('ONLINE_PAYMENT','Online');
  const PaymentMethod(this.api, this.label); final String api, label;
  static PaymentMethod fromApi(String s); }   // unknown → cash
class Category { id, name, description?, bool isDefault /* userId == null */; Category.fromJson }
class Expense { id, int amountMinor, categoryId, category, PaymentMethod method, String? description, DateTime spentAt, String? recurringId; bool get isRecurring; Expense.fromJson }
class ExpenseInput { int amountMinor, categoryId, PaymentMethod method, DateTime spentAt, String? description; Map<String, dynamic> toJson() }
class ExpensePage { List<Expense> items; int page, totalPages; bool get hasMore => page < totalPages }
class Budget { id, String? categoryId, String? category, int amountMinor; bool get isOverall; Budget.fromJson }
class BudgetStatus { budgetId, String? categoryId, String? category, int limitMinor, spentMinor, remainingMinor, double percentUsed, bool exceeded; bool get isOverall; BudgetStatus.fromJson }
class BudgetWarning { String? category, double percentUsed, bool exceeded; String get message; BudgetWarning.fromJson }
typedef Breakdown = ({String label, int totalMinor, int count});
class MonthlyReport { int totalIncomeMinor, totalExpenseMinor, netMinor, expenseCount; List<Breakdown> byCategory, byPaymentMethod /* label = PaymentMethod.label */; List<({DateTime date, int totalMinor})> byDay; MonthlyReport.fromJson }
```
- Produces (`api.dart`), `class Api { Api(this.client); final ApiClient client; ... }`:
```dart
Future<({String token, String? email})> login(String email, String password);  // POST /v1/api/auth/login
Future<List<Category>> categories();
Future<Category> createCategory(String name, {String? description});
Future<void> updateCategory(String id, String name);
Future<void> deleteCategory(String id);
Future<ExpensePage> expenses({required DateTime month, String? category, int page = 1}); // limit 20
Future<(Expense, List<BudgetWarning>)> createExpense(ExpenseInput input);
Future<(Expense, List<BudgetWarning>)> updateExpense(String id, ExpenseInput input);
Future<void> deleteExpense(String id);
Future<List<Budget>> budgets();
Future<void> createBudget({String? categoryId, required int amountMinor});
Future<void> updateBudget(String id, int amountMinor);
Future<void> deleteBudget(String id);
Future<List<BudgetStatus>> budgetStatus(DateTime month);   // ?month=YYYY-MM → data.budgets
Future<MonthlyReport> monthlyReport(DateTime month);       // ?month=YYYY-MM
```

- [ ] **Step 1: Write failing tests**

```dart
// models_test.dart
test('Expense.fromJson', ...)   // spec example: amount '5000.00' → 500000, CASH → cash, spentAt DateTime(2026,10,1), recurringId null → !isRecurring
test('ExpenseInput.toJson', () {
  expect(ExpenseInput(amountMinor: 500000, categoryId: 'c1', method: PaymentMethod.kbzPay,
      spentAt: DateTime(2026, 10, 17), description: '').toJson(),
    {'amount': 5000, 'currency': 'MMK', 'categoryId': 'c1', 'paymentMethod': 'KBZ_PAY', 'spentAt': '2026-10-17'});
});   // empty/null description omitted
test('BudgetWarning.message', () {
  // {category:'FOOD', percentUsed:85.5, exceeded:false} → 'FOOD budget 86% used'
  // {category:null, percentUsed:104.2, exceeded:true}   → 'Monthly budget exceeded (104%)'
});
test('ExpensePage.hasMore', ...) // page 1 / totalPages 3 → true; 3/3 → false; 1/0 → false
test('MonthlyReport.fromJson', ...) // byPaymentMethod KBZ_PAY → label 'KBZPay'; totals parsed to minor

// api_test.dart (MockClient-backed ApiClient)
test('expenses() query', ...)  // month Oct 2026, category 'FOOD', page 2 →
  // startDate=2026-10-01, endDate=2026-10-31, category=FOOD, page=2, limit=20; parses pagination.totalPages
test('createExpense parses budgetWarnings; missing → empty list', ...)
test('createBudget overall omits categoryId, amount as string', ...) // body == {'amount':'300000.00','currency':'MMK'}
test('login reads data.token, falls back to top-level token; email from data.user.email else null', ...)
test('budgetStatus reads data.budgets with month=2026-10', ...)
```

- [ ] **Step 2: Run** `flutter test test/models_test.dart test/api_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `models.dart` and `api.dart` against the interfaces above.
- [ ] **Step 4: Run** tests + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: models and api`

---

### Task 4: Auth (session, cubit, login page, app gate)

**Files:**
- Create: `lib/features/auth/session_store.dart`, `lib/features/auth/auth_cubit.dart`, `lib/features/auth/login_page.dart`
- Modify: `lib/main.dart` (replace the template entirely), `android/app/src/main/AndroidManifest.xml` (add `<uses-permission android:name="android.permission.INTERNET"/>`)
- Delete: `test/widget_test.dart` (counter template)
- Test: `test/auth_cubit_test.dart`

**Interfaces:**
- Consumes: `Api.login`, `ApiClient.token`, `ApiClient.onUnauthorized`, `ApiException`.
- Produces:
```dart
class SessionStore {               // wraps FlutterSecureStorage, keys 'token' and 'email'
  SessionStore([FlutterSecureStorage? storage]);
  Future<({String token, String email})?> read();
  Future<void> save(String token, String email);
  Future<void> clear();
}
enum AuthStatus { unknown, loggedOut, loggedIn }
class AuthState { final AuthStatus status; final String? email; final bool busy; final String? error; }
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this.api, this.store);   // sets api.client.onUnauthorized = logout
  Future<void> start(); Future<void> login(String email, String password); Future<void> logout();
}
```
- `main.dart`: `ApiClient(baseUrl: const String.fromEnvironment('API_BASE_URL'))` → `Api` → `AuthCubit(...)..start()`. `MaterialApp` with the theme from Global Constraints. `RepositoryProvider.value(api)` + `BlocProvider.value(authCubit)`. The home is a `BlocBuilder<AuthCubit, AuthState>`: unknown → `CircularProgressIndicator`, loggedOut → `LoginPage()`, loggedIn → `const Scaffold(body: Center(child: Text('Logged in')))` (replaced by `Shell` in Task 5).

- [ ] **Step 1: Write failing tests** (fakes: `class FakeStore extends SessionStore` in memory; `class FakeApi extends Api` overriding `login`)

```dart
test('start with saved session → loggedIn, client.token set, email restored', ...)
test('start without session → loggedOut', ...)
test('login success → saved, loggedIn; email falls back to typed (trimmed) when api returns null', ...)
test('login ApiException → loggedOut, error = exception message, busy false', ...)
test('onUnauthorized → loggedOut, store cleared, client.token null', ...)
```

- [ ] **Step 2: Run** `flutter test test/auth_cubit_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the store, cubit, and main.dart gate. Then `LoginPage`: email + password (obscured) fields; "Log in" `FilledButton` disabled while `busy`; `state.error` in `colorScheme.error`. A `Timer` shows "Waking up server…" if busy for more than 5 s. If `API_BASE_URL` is empty, show "API_BASE_URL not set" and disable the button.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: login and session`

---

### Task 5: FetchCubit, Shell, Home

**Files:**
- Create: `lib/features/fetch_cubit.dart`, `lib/features/shell.dart`, `lib/features/home/home_page.dart`
- Modify: `lib/main.dart` (loggedIn → `Shell(email: state.email!)`)
- Test: `test/fetch_cubit_test.dart`, `test/home_page_test.dart`

**Interfaces:**
- Consumes: `Api.budgetStatus`, `Api.categories`, `BudgetStatus`, Task 1 helpers.
- Produces:
```dart
class FetchState<T> { final DateTime month; final T? data; final bool loading; final String? error; }
class FetchCubit<T> extends Cubit<FetchState<T>> {
  FetchCubit(Future<T> Function(DateTime month) fetch, {DateTime? month}); // default: first of current month
  Future<void> load();                 // keeps previous data while loading; error = ApiException.message
  Future<void> setMonth(DateTime month);
}
Color budgetColor(double percentUsed, bool exceeded, ColorScheme cs);   // in home_page.dart
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onManageBudgets, required this.onCategoryTap, this.now = DateTime.now});
  final VoidCallback onManageBudgets;
  final void Function(String category, DateTime month) onCategoryTap;
  final DateTime Function() now;
}   // reads FetchCubit<List<BudgetStatus>> from context
class Shell extends StatefulWidget { const Shell({super.key, required this.email}); }
```
- Shell owns `statusCubit = FetchCubit(api.budgetStatus)` and `categoriesCubit = FetchCubit((_) => api.categories())`, both loaded in `initState`. It shows a `NavigationBar` with Home (`home_outlined`), Transactions (`receipt_long_outlined`), Reports (`bar_chart_outlined`), More (`more_horiz`) inside an `IndexedStack`. Tabs 1–3 are `Placeholder()` until their tasks; `onManageBudgets` and `onCategoryTap` are no-ops until Tasks 7–8.
- Home copy (exact): `You can spend` / `<formatMmk(allowance)> / day` / `for the next <N> days` (N == 1 → `for today`); `Over budget by <formatMmk(-remaining)>`; past month `Spent <spent> of <limit>`; `<remaining> left · <pct>% used`; no overall → card `Set a monthly budget to see your daily allowance` + button `Set budget`; no budgets → `Create your first budget`; banner line per category ≥ 80% → `<CATEGORY> is at <pct>% of budget`; error with no data → message + `Retry`. Header: `monthLabel` with ◀ and ▶; ▶ is disabled on the current month. Pull to refresh calls `load()`.

- [ ] **Step 1: Write failing tests**

```dart
// fetch_cubit_test.dart
test('load success → data set, loading false', ...)
test('load failure → error message, previous data kept', ...)
test('setMonth passes month to fetch and reloads', ...)

// home_page_test.dart — now = () => DateTime(2026, 10, 17); seed FetchCubit with a fake fetch
testWidgets('allowance', ...)          // overall remaining 32000000 → '21,333 MMK / day', 'for the next 15 days'
testWidgets('last day → for today', ...)   // now Oct 31
testWidgets('over budget', ...)        // remaining -500000 → 'Over budget by 5,000 MMK'
testWidgets('no overall budget', ...)  // only FOOD → 'Set a monthly budget to see your daily allowance' and 'FOOD'
testWidgets('80% banner', ...)         // FOOD 92.0 → 'FOOD is at 92% of budget'
testWidgets('past month', ...)         // month Sept 2026 → finds 'Spent', no '/ day'
testWidgets('empty', ...)              // [] → 'Create your first budget'
testWidgets('error + retry', ...)      // fetch throws ApiException(null, network msg) → message & 'Retry'; tap Retry → fetch called again
test('budgetColor thresholds', ...)    // 79.9 → green, 80 → amber, 100 → cs.error, (50, exceeded:true) → cs.error
```

- [ ] **Step 2: Run** `flutter test test/fetch_cubit_test.dart test/home_page_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** FetchCubit, HomePage, Shell, and the main.dart swap. Bars are `LinearProgressIndicator(value: (pct / 100).clamp(0, 1), color: budgetColor(...))`.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: home budget screen`

---

### Task 6: Add / Edit Expense sheet

**Files:**
- Create: `lib/features/expenses/expense_sheet.dart`, `lib/features/expenses/category_icon.dart`
- Modify: `lib/features/shell.dart` (FAB on tabs 0 and 1)
- Test: `test/expense_sheet_test.dart`

**Interfaces:**
- Consumes: `Api.createExpense/updateExpense/deleteExpense`, `Category`, `Expense`, `ExpenseInput`, `BudgetWarning`, `parseAmountInput`.
- Produces:
```dart
IconData categoryIcon(String name);  // FOOD restaurant, TRANSPORT directions_car, HOUSING home, SHOPPING shopping_bag,
                                     // HEALTH local_hospital, ENTERTAINMENT movie, EDUCATION school, UTILITIES bolt, else sell
/// Returns warnings after a save, const [] after a delete, null when cancelled.
Future<List<BudgetWarning>?> showExpenseSheet(BuildContext context,
    {required Api api, required List<Category> categories, Expense? existing});
```
- Sheet: amount `TextField` (autofocus, `TextInputType.numberWithOptions(decimal: true)`), `ChoiceChip` per category, `SegmentedButton<PaymentMethod>` (default cash), date row opening `showDatePicker` (default today, `lastDate` today), note `TextField(maxLength: 500)`, and a `Save` button that shows a spinner while busy. API errors appear inline. Validation copy: `Enter an amount greater than 0 (max 2 decimals)` and `Pick a category`. In edit mode everything is prefilled, plus a delete icon → `AlertDialog` "Delete this expense?" → `deleteExpense`.
- Shell after a non-null result: reload `statusCubit` (and the list cubit once Task 7 lands). If there are warnings, show one `SnackBar` with the `message`s joined by `\n`, with `colorScheme.error` background if any `exceeded`.

- [ ] **Step 1: Write failing tests** (fake `Api` records `createExpense` inputs; a harness button calls `showExpenseSheet` and stores the result)

```dart
testWidgets('empty amount → validation, no api call', ...)
testWidgets('5000.555 → validation', ...)
testWidgets('no category picked → Pick a category', ...)
testWidgets('valid save', ...)  // type '5,000', tap FOOD chip, Save →
  // input.amountMinor 500000, method cash, dateKey(spentAt) == dateKey(DateTime.now()); result == fake warnings
testWidgets('api error shown inline, sheet stays open', ...)
testWidgets('edit → delete confirmed → deleteExpense called, result is empty list', ...)
```

- [ ] **Step 2: Run** `flutter test test/expense_sheet_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the sheet, the icon map, and the shell FAB wiring.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add/edit expense sheet`

---

### Task 7: Transactions

**Files:**
- Create: `lib/features/expenses/expense_list_cubit.dart`, `lib/features/expenses/transactions_page.dart`
- Modify: `lib/features/shell.dart` (tab 1, `onCategoryTap`, refresh after sheet)
- Test: `test/expense_list_cubit_test.dart`

**Interfaces:**
- Consumes: `Api.expenses`, `Api.deleteExpense`, `showExpenseSheet`, `categoryIcon`, `shortDate`, `formatMmk`.
- Produces:
```dart
class ExpenseListState { final DateTime month; final String? category; final List<Expense> items;
  final int page; final bool hasMore, loading; final String? error; }
class ExpenseListCubit extends Cubit<ExpenseListState> {
  ExpenseListCubit(this.api, {DateTime? month});
  Future<void> refresh();       // page 1, replaces items
  Future<void> loadMore();      // no-op if loading || !hasMore; appends next page
  Future<void> setFilter({required DateTime month, String? category});  // resets + refresh
}
```
- Page: filter row (◀ month ▶ + `DropdownButton` "All categories" + names from `categoriesCubit`). The list is grouped by `spentAt`, with header `<shortDate> · <formatMmk(sum of that day's loaded rows)>`. Each row is a `ListTile`: `categoryIcon`, title = description ?? category, subtitle = `<category> · <method.label>` plus `Icons.repeat` if `isRecurring`, trailing `formatMmk(amountMinor)`. Tap → edit sheet. `Dismissible` (end-to-start) → confirm → delete → refresh list + status. `loadMore` fires when `extentAfter < 300`. Empty → `No expenses this month`. Error with no items → message + `Retry`; error with items → SnackBar. Wrapped in `RefreshIndicator`.
- Shell: `onCategoryTap(cat, month)` → `listCubit.setFilter(month: month, category: cat)` and switch to tab 1.

- [ ] **Step 1: Write failing tests** (fake `Api.expenses` returns pages and records calls)

```dart
test('refresh loads page 1, hasMore when totalPages 3', ...)
test('loadMore appends page 2', ...)
test('two concurrent loadMore → api called once for page 2, no duplicates', ...)
test('loadMore when !hasMore → no call', ...)
test('setFilter passes category FOOD and month, resets items', ...)
test('error keeps items and sets error', ...)
```

- [ ] **Step 2: Run** `flutter test test/expense_list_cubit_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the cubit, the page, and the shell wiring.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: transactions list`

---

### Task 8: More — Budgets, Categories, Account

**Files:**
- Create: `lib/features/more/more_page.dart`, `lib/features/more/budgets_page.dart`, `lib/features/more/categories_page.dart`
- Modify: `lib/features/shell.dart` (tab 3, `onManageBudgets` → push `BudgetsPage`)
- Test: `test/more_pages_test.dart`

**Interfaces:**
- Consumes: `Api` budget and category methods, `FetchCubit`, `AuthCubit.logout`, `parseAmountInput`, `formatMmk`.
- Produces: `MorePage({required String email, required VoidCallback onBudgetsChanged})`, `BudgetsPage({required VoidCallback onChanged})`, `CategoriesPage()`. CategoriesPage uses the shell's `categoriesCubit` from context, so the expense sheet sees new categories.
- MorePage: tiles `Budgets`, `Categories`; section `Account` with the email and `Log out` → confirm → `AuthCubit.logout()`.
- BudgetsPage: its own `FetchCubit((_) => api.budgets())`, with overall pinned first and titled `Overall monthly`. The FAB opens a dialog: a dropdown of `Overall` plus categories that don't have a budget yet, and an amount field. Tapping a row opens an edit dialog where the category is read-only text and only the amount can change. A trailing delete icon asks for confirmation. `ApiException.message` (e.g. the 409) shows inside the dialog. After any change, call `load()` + `onChanged()` (shell reloads `statusCubit`).
- CategoriesPage: defaults show `Icons.lock_outline` and no actions. Custom rows: tap → rename dialog; delete icon → confirm → API error shown as a SnackBar. The FAB opens an add dialog (name required, `maxLength: 100`), with the 409 shown inline. Reload the shared cubit after each change.

- [ ] **Step 1: Write failing tests**

```dart
testWidgets('budgets: overall pinned first as "Overall monthly"', ...)
testWidgets('budgets: create overall → createBudget(categoryId: null, amountMinor: 30000000)', ...)
testWidgets('budgets: 409 message shown in dialog', ...)
testWidgets('categories: default row has lock icon and no delete button', ...)
```

- [ ] **Step 2: Run** `flutter test test/more_pages_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the three pages and the shell wiring.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: budgets, categories, account`

---

### Task 9: Reports

**Files:**
- Create: `lib/features/reports/reports_page.dart`
- Modify: `lib/features/shell.dart` (tab 2; owns `reportCubit = FetchCubit(api.monthlyReport)`; reload it after expense saves)
- Test: `test/reports_page_test.dart`

**Interfaces:**
- Consumes: `FetchCubit<MonthlyReport>` from context, `MonthlyReport`, `formatMmk`, `monthLabel`, `addMonths`.
- Produces: `ReportsPage()`.
- Layout: month switcher (as Home); three cards `Income` / `Spent` / `Net` (Net in `colorScheme.error` if negative); sections `By category`, `By day`, `By payment method`. Each row is label + `LinearProgressIndicator(value: total / maxTotalInSection)` + `<formatMmk> · <count> items` (By day rows show `shortDate` and an amount only). `expenseCount == 0` → `No expenses this month`. Error with no data → message + `Retry`.

- [ ] **Step 1: Write failing tests**

```dart
testWidgets('renders totals and breakdown rows', ...)  // income 120000000, expense 68000000 → '1,200,000 MMK', '680,000 MMK', 'FOOD', 'KBZPay'
testWidgets('empty month → No expenses this month', ...)
```

- [ ] **Step 2: Run** `flutter test test/reports_page_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the page and the shell wiring.
- [ ] **Step 4: Run** `flutter test` + `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: monthly report`

---

### Task 10: End-to-end verification

- [ ] **Step 1:** `flutter analyze && flutter test`. Expected: `No issues found!` and all tests pass.
- [ ] **Step 2:** `flutter run --dart-define=API_BASE_URL=<gateway URL>` on the iOS Simulator or an Android emulator. Walk through the spec's Verification section:
  1. Log in.
  2. Create an overall budget and a FOOD budget.
  3. Add FOOD expenses until FOOD passes 80%. The SnackBar should appear and the bar should turn amber, then red.
  4. Check that the allowance equals ⌊remaining ÷ days left⌋ in whole MMK.
  5. Check that Transactions paging/filtering and the Reports totals match Swagger "Try it out".
  6. Log out. Then corrupt the stored token or wait for expiry, and confirm a 401 returns you to Login.
- [ ] **Step 3:** If the login response's token path differs from `data.token` / `token`, fix it in `Api.login` and add that JSON shape to `api_test.dart`.
- [ ] **Step 4: Commit** any fixes: `fix: verification follow-ups`
