// Expense list grouped by day.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/palette.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../fetch_cubit.dart';
import 'category_icon.dart';
import 'expense_list_cubit.dart';

class TransactionsPage extends StatelessWidget {
  const new({super.key, required this.onEdit, required this.onChanged});

  final void Function(Expense) onEdit;

  /// Called after a delete so other screens can reload.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExpenseListCubit, ExpenseListState>(
      listenWhen: (a, b) => b.error != null && b.error != a.error && b.items.isNotEmpty,
      listener: (context, s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.error!))),
      builder: (context, s) {
        final cubit = context.read<ExpenseListCubit>();
        final now = DateTime.now();
        final isCurrent = !s.month.isBefore(DateTime(now.year, now.month));
        return SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Text('Transactions', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(spacing: 8, children: [
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => cubit.setFilter(month: addMonths(s.month, -1), category: s.category),
                ),
                Text(monthLabel(s.month), style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right),
                  onPressed:
                      isCurrent ? null : () => cubit.setFilter(month: addMonths(s.month, 1), category: s.category),
                ),
                Expanded(child: _CategoryFilter(selected: s.category, month: s.month)),
              ]),
            ),
            Expanded(child: _list(context, s, cubit)),
          ]),
        );
      },
    );
  }

  Widget _list(BuildContext context, ExpenseListState s, ExpenseListCubit cubit) {
    if (s.items.isEmpty) {
      if (s.loading) return const Center(child: CircularProgressIndicator());
      if (s.error != null) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            Text(s.error!, textAlign: TextAlign.center),
            TextButton(onPressed: cubit.refresh, child: const Text('Retry')),
          ]),
        );
      }
      return RefreshIndicator(
        onRefresh: cubit.refresh,
        child: ListView(children: const [
          SizedBox(height: 120),
          Center(child: Text('No expenses this month', style: TextStyle(color: Palette.muted))),
        ]),
      );
    }

    final groups = <List<Expense>>[];
    for (final e in s.items) {
      if (groups.isEmpty || dateKey(groups.last.first.spentAt) != dateKey(e.spentAt)) groups.add([]);
      groups.last.add(e);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 300) cubit.loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: cubit.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: [
            for (final g in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                child: Row(children: [
                  Expanded(child: Text(shortDate(g.first.spentAt), style: _groupStyle)),
                  Text(formatMmk(g.fold(0, (sum, e) => sum + e.amountMinor)), style: _groupStyle),
                ]),
              ),
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Column(children: [
                  for (final (i, e) in g.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: Palette.divider),
                    _ExpenseRow(expense: e, onTap: () => onEdit(e), onDeleted: () {
                      cubit.remove(e.id);
                      cubit.refresh();
                      onChanged();
                    }),
                  ],
                ]),
              ),
            ],
            if (s.loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            if (s.error != null && !s.loading)
              Center(child: TextButton(onPressed: cubit.refresh, child: const Text('Retry'))),
          ],
        ),
      ),
    );
  }
}

const _groupStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Palette.muted);

class _CategoryFilter extends StatelessWidget {
  const new({required this.selected, required this.month});

  final String? selected;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final names = context.watch<FetchCubit<List<Category>>>().state.data?.map((c) => c.name).toList() ?? const [];
    return DropdownButton<String?>(
      isExpanded: true,
      value: selected,
      underline: const SizedBox.shrink(),
      items: [
        const DropdownMenuItem(value: null, child: Text('All categories')),
        for (final n in names) DropdownMenuItem(value: n, child: Text(n)),
        if (selected != null && !names.contains(selected)) DropdownMenuItem(value: selected, child: Text(selected!)),
      ],
      onChanged: (v) => context.read<ExpenseListCubit>().setFilter(month: month, category: v),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const new({required this.expense, required this.onTap, required this.onDeleted});

  final Expense expense;
  final VoidCallback onTap, onDeleted;

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this expense?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return false;
    try {
      await context.read<Api>().deleteExpense(expense.id);
      return true;
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = expense;
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Palette.over,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDeleted(),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Palette.accentSoft, borderRadius: BorderRadius.circular(12)),
          child: Icon(categoryIcon(e.category), size: 20, color: Palette.hero),
        ),
        title: Text(e.description?.isNotEmpty == true ? e.description! : e.category,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Row(spacing: 6, children: [
          Flexible(child: Text('${e.category} · ${e.method.label}', overflow: TextOverflow.ellipsis)),
          if (e.isRecurring) const Icon(Icons.repeat, size: 14, color: Palette.hero, semanticLabel: 'Recurring'),
        ]),
        trailing: Text(formatMmk(e.amountMinor).replaceAll(' MMK', ''),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      ),
    );
  }
}
