# Expense Tracker — Flutter App Design (UI + Architecture)

## Context

`/Users/kyawminkhant/Tesing/expensetracker` is a fresh Flutter template (Flutter 3.47, Dart ^3.13, only `cupertino_icons`). We need a mobile app on top of the existing **Expense Tracker API** (OpenAPI 3.0.3, docs at `https://expense-service-8i5i.onrender.com/api-docs/`, raw spec at `/api-docs.json`).

The API is Myanmar-oriented (default currency MMK; payment methods `CASH`, `KBZ_PAY`, `AYA_PAY`, `ONLINE_PAYMENT`). All money is returned as **2-decimal strings** (`"5000.00"`). Responses are wrapped `{ success, data, message?, pagination?, budgetWarnings? }`; errors are `{ success:false, error }`.

**Auth (from spec):** the service sits behind the *messaging app's gateway*. You log in with `POST /v1/api/auth/login` on the gateway, which issues a JWT (`token` cookie). Expense calls must also go **through the gateway**: direct calls get a 403 (`x-internal-secret`). Send the JWT as `Authorization: Bearer <token>`.

**User decisions (theirs):**
- Deliverable: both **screen design** and **Flutter architecture**.
- Main job of the app: **checking budget status** ("how much can I still spend?").
- Own **email + password login screen** that calls the gateway.
- State management: **Bloc/Cubit** (`flutter_bloc`).
- Home screen style: **Daily allowance** ("You can spend X MMK/day for the next N days").
- Scope: **Core first.** v1 = login, home budgets, expenses CRUD + list, categories, budget management, monthly report. v2 = income, recurring rules, CSV export.

## Goals / Non-goals / Anti-goals

- **Goals:** open the app and know within 2 seconds how much is left today and this month; logging an expense takes under 10 seconds; budget warnings surface the moment they happen.
- **Non-goals (v1):** income entry screens, recurring rules UI, CSV export, offline mode or sync, multi-currency conversion, Burmese localisation (keep strings in one place so it can be added later), push notifications.
- **Anti-goals:** a dashboard so dense that the "how much is left" number gets buried; doing money math with `double`.

---

## Part 1 — Screen design

### Navigation
Bottom `NavigationBar` with 4 tabs: **Home · Transactions · Reports · More**. A FAB "+" on Home and Transactions opens the Add Expense sheet. Unauthenticated users only see Login.

### 1. Login
Email, password, "Log in" button, inline error from the API's `error` string. On success, store the token and go to Home. Show a spinner during the call; Render cold start can take ~30–60 s, so show "Waking up server…" after 5 s.

### 2. Home (budget-first, "Daily allowance")
```
October 2026            ◀  ▶
You can spend
  21,333 MMK / day
for the next 15 days
─────────────────────
320,000 left · 68% used
████████████████░░░░░
⚠ FOOD is at 92% of budget     (banner when any category ≥ 80%)
By category
FOOD      ██████████░ 92% ⚠
TRANSPORT ██████░░░░ 60%
HOUSING   ████████░░ 80%
                       ( + )
```
- Data: `GET /v1/api/expenses/budgets/status?month=YYYY-MM`. The **overall** budget is the row with `categoryId == null`.
- **Daily allowance** = overall `remaining` ÷ days left in the month, counting today (current month only). If `remaining ≤ 0`, show "Over budget by X" in red instead.
- **Past months** (via ◀): no allowance. Show "Spent X of Y" and the final bars.
- **Future months**: ▶ is disabled past the current month.
- **No overall budget** (my call): replace the allowance block with a card, "Set a monthly budget to see your daily allowance", that opens Budget setup. Category bars still render.
- **No budgets at all**: empty state with a "Create your first budget" CTA.
- Bar colours: green < 80%, amber 80–99%, red ≥ 100% / `exceeded`.
- Tapping a category row opens Transactions filtered to that category and month.
- Pull to refresh.

### 3. Add / Edit Expense (modal bottom sheet)
- Large amount field (numeric keyboard, max 2 decimals), category chips (from `GET /categories`), payment method segmented control (Cash · KBZPay · AYA Pay · Online, default Cash), date (default today), optional note (≤ 500 chars).
- Save calls `POST /v1/api/expenses` (or `PUT /{id}` for edits). If the response has `budgetWarnings`, show a SnackBar such as "FOOD budget 92% used" (red with "exceeded" when `exceeded`). Then refresh Home.
- Edit mode adds a Delete action, with a confirmation dialog, calling `DELETE /{id}`.

### 4. Transactions
- Infinite-scroll list from `GET /v1/api/expenses?startDate&endDate&category&page&limit=20`, grouped by `spentAt` day with a daily total in each header.
- Filter bar: month picker (defaults to the current month) and a category dropdown.
- Rows show category icon/name, note, payment method badge, and amount. Tap to edit; swipe to delete.
- Rows with `recurringId != null` get a small "recurring" badge (read-only info in v1).

### 5. Reports (monthly)
- `GET /v1/api/expenses/reports/monthly?month=YYYY-MM`.
- Header: Income / Spent / Net cards (income is shown even though the income entry UI is v2).
- Donut chart by category (`byCategory`), bar chart by day (`byDay`), list by payment method (`byPaymentMethod`).
- Month switcher ◀ ▶.

### 6. More
- **Budgets**: list (`GET /budgets`) with Overall pinned first. Add (`POST`, omit `categoryId` for overall; handle 409 with "already exists"), edit amount (`PUT`), delete. The category can't be changed (API rule), so the edit form shows it read-only.
- **Categories**: defaults (`userId == null`) shown locked; custom ones can be added, renamed, or deleted. Show 409 "name exists" inline. Names are stored in uppercase. Deleting a category that's in use fails, so show the API error.
- **Account**: shows the logged-in email; Log out clears the token and returns to Login.
- v2 placeholders (hidden in v1): Income, Recurring, Export CSV.

### Visual style (my call)
Material 3, `ColorScheme.fromSeed` with a calm teal or green seed, plus light and dark themes. Amounts are formatted as `21,333 MMK` with no decimals when `.00`. Category icons come from a local map (FOOD → restaurant, TRANSPORT → car, HOUSING → home, etc.), with a generic tag icon for custom categories.

---

## Part 2 — Flutter architecture

> **Revised while planning (builder's call):** the stack is trimmed to 3 packages. Flutter and Dart already cover the rest in a few lines each: `go_router` → an auth gate plus `Navigator`; `get_it` → constructor arguments; `equatable` → not needed with Cubits; `dio` → `http` (its `MockClient` also covers tests); `decimal` → integer minor units; `intl` → a small number formatter; `fl_chart` → `LinearProgressIndicator` bars; `ExpenseFormCubit` → a `StatefulWidget` form.

### Packages
`flutter_bloc`, `http`, `flutter_secure_storage`. No other dependencies, including for tests (`flutter_test` + `package:http/testing.dart`).

### Config
The gateway base URL comes from `--dart-define=API_BASE_URL=...`. If it's empty, the login page shows "API_BASE_URL not set". All paths are relative to it: `/v1/api/auth/login`, `/v1/api/expenses/...`.

### Folder structure
```
lib/
  main.dart                 # theme, AuthGate (Login ⇄ Shell)
  core/api_client.dart      # http wrapper: base URL, Bearer, timeout, error mapping, ApiException
  core/money.dart           # minor-unit int ⇄ API strings, input parsing, MMK formatting
  core/month.dart           # 'YYYY-MM' helpers, days left, month label
  data/models.dart          # Category, Expense, PaymentMethod, Budget, BudgetStatus, BudgetWarning, MonthlyReport, ExpensePage, ExpenseInput
  data/api.dart             # Api: one method per endpoint used in v1
  features/auth/            # session_store.dart, auth_cubit.dart, login_page.dart
  features/shell.dart       # NavigationBar + FAB + owns shared cubits
  features/fetch_cubit.dart # generic month-scoped load cubit
  features/home/home_page.dart
  features/expenses/        # expense_sheet.dart, expense_list_cubit.dart, transactions_page.dart
  features/reports/reports_page.dart
  features/more/            # more_page.dart, budgets_page.dart, categories_page.dart
```

### Layers
- **Money:** all amounts are `int` minor units (`"5000.00"` → `500000`). A double is never used for money; the only exception is converting to a JSON number for the expense `amount`.
- **Models:** immutable classes with `fromJson`. `PaymentMethod` is an enum with the API strings and display labels (Cash, KBZPay, AYA Pay, Online).
- **Api:** one class over `ApiClient`. It returns models or throws `ApiException(status, message)`. `createExpense` / `updateExpense` return `(Expense, List<BudgetWarning>)`.
- **Cubits:** `AuthCubit` (app-wide); `FetchCubit<T>` (loading/data/error for a month: Home budget status, Reports, Budgets, Categories); `ExpenseListCubit` (paging plus month/category filters). After a save, the sheet pops with its warnings, and the shell shows a SnackBar and reloads Home and Transactions.
- **Auth flow (user confirmed):** `POST /v1/api/auth/login { email, password }`. The token comes back **in the JSON body** (read from `data.token`, else `token`). Tokens are **long-lived with no refresh endpoint**. Store the token and email in secure storage. Use the email from `data.user.email` / `user.email` if present, otherwise the email that was typed (my call). `ApiClient` sends `Authorization: Bearer <token>`. A 401 clears the session and returns to Login, with no refresh or retry. Confirm the token's JSON path with one real login.
- **Platforms:** Android + iOS only. The `web/` folder is left untouched.
- **Errors:** 400 / 409 → inline message from `error`; 401 → back to login; 403 → "Server configuration error (must go through gateway)"; non-JSON response → "Request failed (<status>)"; timeout (60 s, for Render cold starts) or no network → "Can't reach server. Check your connection and try again." with a Retry button.



## Implementation order (after approval)

1. Save this design to `docs/superpowers/specs/2026-10-16-expense-app-design.md` in the repo.
2. Add packages to `pubspec.yaml`; set up `core/` (ApiClient, money/month utils) with unit tests for money parsing and the days-left/allowance calculation.
3. Auth: repository, cubit, login page, router redirect.
4. Categories and budgets data layer; Home (BudgetStatusCubit + UI) with all empty, over-budget, and past-month states.
5. Add/Edit Expense sheet with budget-warning SnackBars.
6. Transactions list with paging and filters.
7. Budgets and Categories management under More.
8. Reports screen (progress-bar breakdowns).
9. Theme polish, dark mode, empty/error states.

Detailed task breakdown via `superpowers:writing-plans` once this design is approved.

## Verification

- `flutter analyze` is clean; `flutter test` passes (money parsing, allowance math, cubits against fake `Api` subclasses).
- Run `flutter run --dart-define=API_BASE_URL=<gateway>` on a simulator. Log in with a real account, create an overall budget and a FOOD budget, then add expenses until FOOD passes 80%. Check that the SnackBar warning appears and the Home bars turn amber or red. Check that the daily allowance equals remaining ÷ days left. Check that Transactions paging/filtering and the Reports charts match the API (compare with Swagger "Try it out").
- Log out, then make sure a 401 (expired token) returns you to Login.

## Calls I made (please check)
- Daily allowance counts today among the days left, current month only; there's a fallback card when no overall budget exists.
- The month uses the device's local calendar, but the API month is UTC. Accepted for v1 (edge cases only near midnight on the 1st).
- Account email comes from the login response, or the typed email if the response has none.
- English only, Material 3, teal seed, light and dark themes.
- Lean stack: `flutter_bloc`, `http`, `flutter_secure_storage` only; int minor units for money; progress bars instead of a chart library.
- The Transactions category filter sends the category value the API expects (checked against the spec during step 6).

## Open
- Real **gateway base URL**. It's passed with `--dart-define`, so the build isn't blocked; it's needed for manual verification.
