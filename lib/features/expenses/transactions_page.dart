// Expense list grouped by day.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/month_pill.dart';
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
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text('Transactions', style: TextStyle(fontFamily: display, fontSize: 28, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(spacing: 8, children: [
                MonthPill(
                  month: s.month,
                  onPrevious: () => cubit.setFilter(month: addMonths(s.month, -1), category: s.category),
                  onNext: isCurrent ? null : () => cubit.setFilter(month: addMonths(s.month, 1), category: s.category),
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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          children: [
            for (final g in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
                child: Row(children: [
                  Expanded(child: Text(shortDate(g.first.spentAt), style: _groupStyle)),
                  Text(formatMmk(g.fold(0, (sum, e) => sum + e.amountMinor)), style: _groupStyle),
                ]),
              ),
              Card(
                child: Column(children: [
                  for (final (i, e) in g.indexed) ...[
                    if (i > 0) const Divider(indent: 68, endIndent: 16),
                    _ExpenseRow(expense: e, onTap: () => onEdit(e), onDeleted: () {
                      cubit.remove(e.id);
                      onChanged(); // refreshes the list too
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

const _groupStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.muted, fontFeatures: tabular);

class _CategoryFilter extends StatelessWidget {
  const new({required this.selected, required this.month});

  final String? selected;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final names = context.watch<FetchCubit<List<Category>>>().state.data?.map((c) => c.name).toList() ?? const [];
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: BoxDecoration(
        color: selected == null ? Palette.surface : Palette.accentSoft,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: selected == null ? Palette.divider : Palette.accent),
      ),
      child: DropdownButton<String?>(
        isExpanded: true,
        value: selected,
        underline: const SizedBox.shrink(),
        borderRadius: BorderRadius.circular(16),
        icon: const Icon(Icons.expand_more, size: 20),
        style: const TextStyle(fontFamily: 'Figtree', fontSize: 14, fontWeight: FontWeight.w600, color: Palette.ink),
        items: [
          const DropdownMenuItem(value: null, child: Text('All categories')),
          for (final n in names) DropdownMenuItem(value: n, child: Text(n)),
          if (selected != null && !names.contains(selected)) DropdownMenuItem(value: selected, child: Text(selected!)),
        ],
        onChanged: (v) => context.read<ExpenseListCubit>().setFilter(month: month, category: v),
      ),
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
    final hasNote = e.description?.isNotEmpty == true;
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: CategoryBadge(e.category),
        title: Text(hasNote ? e.description! : e.category, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Row(spacing: 6, children: [
          // Without a note the title already names the category.
          if (hasNote) Flexible(child: Text(e.category, overflow: TextOverflow.ellipsis)),
          _MethodBadge(e.method),
          if (e.isRecurring) const Icon(Icons.repeat, size: 14, color: Palette.accent, semanticLabel: 'Recurring'),
        ]),
        trailing: Text(formatMmk(e.amountMinor).replaceAll(' MMK', ''),
            style: const TextStyle(
                fontFamily: display, fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink, fontFeatures: tabular)),
      ),
    );
  }
}

/// Small pill naming how it was paid.
class _MethodBadge extends StatelessWidget {
  const new(this.method);

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: Palette.bg, borderRadius: BorderRadius.circular(99)),
        child: Text(method.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Palette.muted)),
      );
}
