// Four-tab shell. Owns the shared cubits and the add-expense button.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/palette.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/slip_reader.dart';
import 'expenses/expense_list_cubit.dart';
import 'expenses/expense_sheet.dart';
import 'expenses/transactions_page.dart';
import 'fetch_cubit.dart';
import 'home/home_page.dart';
import 'more/budgets_page.dart';
import 'more/more_page.dart';
import 'reports/reports_page.dart';

class Shell extends StatefulWidget {
  const new({super.key, required this.email});

  final String email;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final Api api = context.read<Api>();
  late final status = StatusCubit(api.budgetStatus)..load();
  late final categories = FetchCubit<List<Category>>((_) => api.categories())..load();
  late final list = ExpenseListCubit(api)..refresh();
  late final report = ReportCubit(api.monthlyReport)..load();
  int _tab = 0;

  @override
  void dispose() {
    status.close();
    categories.close();
    list.close();
    report.close();
    super.dispose();
  }

  /// Reloads everything that shows expense, budget, or category data.
  /// [clearFilter] drops the transactions category filter (its category may be gone).
  void _refreshAll({bool clearFilter = false}) {
    status.load();
    report.load();
    clearFilter ? list.setFilter(month: list.state.month) : list.refresh();
  }

  Future<void> _openSheet([Expense? existing]) async {
    if (categories.state.data == null) await categories.load();
    if (!mounted) return;
    final result = await showExpenseSheet(
      context,
      api: api,
      categories: categories.state.data ?? const [],
      existing: existing,
      slipReader: SlipReader(api),
    );
    if (result == null || !mounted) return;
    _refreshAll();
    if (result.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.map((w) => w.message).join('\n')),
      backgroundColor: result.any((w) => w.exceeded) ? Palette.over : null,
    ));
  }

  void _openBudgets() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(value: categories, child: BudgetsPage(onChanged: _refreshAll)),
      ));

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: status),
        BlocProvider.value(value: categories),
        BlocProvider.value(value: list),
        BlocProvider.value(value: report),
      ],
      child: Scaffold(
        // Content scrolls under the floating nav pill.
        extendBody: true,
        body: IndexedStack(
          index: _tab,
          children: [
            HomePage(
              onManageBudgets: _openBudgets,
              onCategoryTap: (category, month) {
                list.setFilter(month: month, category: category);
                setState(() => _tab = 1);
              },
            ),
            TransactionsPage(onEdit: _openSheet, onChanged: _refreshAll),
            const ReportsPage(),
            MorePage(
              email: widget.email,
              onBudgetsChanged: _refreshAll,
              onCategoriesChanged: () => _refreshAll(clearFilter: true),
            ),
          ],
        ),
        floatingActionButton: _tab < 2
            ? FloatingActionButton(
                tooltip: 'Add expense',
                onPressed: _openSheet,
                child: const Icon(Icons.add),
              )
            : null,
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long),
                    label: 'Transactions'),
                NavigationDestination(
                    icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
                NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
