// Create, edit, and delete budgets.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../core/money.dart';
import '../../core/palette.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../expenses/category_icon.dart';
import '../fetch_cubit.dart';

class BudgetsPage extends StatefulWidget {
  const new({super.key, required this.onChanged});

  /// Called after any create, edit, or delete so Home can reload.
  final VoidCallback onChanged;

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late final Api api = context.read<Api>();
  late final budgets = FetchCubit<List<Budget>>((_) => api.budgets())..load();

  @override
  void dispose() {
    budgets.close();
    super.dispose();
  }

  void _changed() {
    budgets.load();
    widget.onChanged();
  }

  Future<void> _edit({Budget? existing, required List<Budget> current}) async {
    final cubit = context.read<FetchCubit<List<Category>>>();
    if (cubit.state.data == null) await cubit.load();
    if (!mounted) return;
    final categories = cubit.state.data ?? const <Category>[];
    final taken = {for (final b in current) b.categoryId ?? ''};
    final options = [
      if (!taken.contains('')) (id: '', label: 'Overall (all categories)'),
      for (final c in categories)
        if (!taken.contains(c.id)) (id: c.id, label: c.name),
    ];
    if (existing == null && options.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BudgetDialog(api: api, existing: existing, options: options),
    );
    if (saved == true) _changed();
  }

  Future<void> _delete(Budget b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${b.category ?? 'overall'} budget?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.deleteBudget(b.id);
      _changed();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FetchCubit<List<Budget>>, FetchState<List<Budget>>>(
      bloc: budgets,
      builder: (context, s) {
        final list = s.data ?? const <Budget>[];
        final overall = list.where((b) => b.isOverall).firstOrNull;
        final byCategory = list.where((b) => !b.isOverall).toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Budgets'), backgroundColor: Colors.transparent),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: s.data == null ? null : () => _edit(current: list),
            icon: const Icon(Icons.add),
            label: const Text('Add budget'),
          ),
          body: s.data == null
              ? Center(
                  child: s.error == null
                      ? const CircularProgressIndicator()
                      : TextButton(onPressed: budgets.load, child: Text('${s.error}\nRetry', textAlign: TextAlign.center)),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    const Text('Budgets repeat every month. Tap one to change its amount.',
                        style: TextStyle(color: Palette.muted, height: 1.5)),
                    if (overall != null) ...[
                      const SizedBox(height: 16),
                      Material(
                        color: Palette.hero,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                          onTap: () => _edit(existing: overall, current: list),
                          title: const Text('Overall monthly',
                              style: TextStyle(color: Palette.heroText, fontWeight: FontWeight.w700)),
                          subtitle: Text(formatMmk(overall.amountMinor),
                              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                          trailing: IconButton(
                            tooltip: 'Delete overall budget',
                            color: Colors.white,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(overall),
                          ),
                        ),
                      ),
                    ],
                    if (byCategory.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text('BY CATEGORY',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Palette.muted)),
                      const SizedBox(height: 8),
                      Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        child: Column(children: [
                          for (final b in byCategory)
                            ListTile(
                              onTap: () => _edit(existing: b, current: list),
                              leading: Icon(categoryIcon(b.category!), color: Palette.hero),
                              title: Text(b.category!, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(formatMmk(b.amountMinor)),
                              trailing: IconButton(
                                tooltip: 'Delete ${b.category} budget',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(b),
                              ),
                            ),
                        ]),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _BudgetDialog extends StatefulWidget {
  const new({required this.api, required this.existing, required this.options});

  final Api api;
  final Budget? existing;

  /// Categories without a budget yet; id '' is the overall budget.
  final List<({String id, String label})> options;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final _amount = TextEditingController(
      text: widget.existing == null ? '' : formatMmk(widget.existing!.amountMinor).replaceAll(' MMK', ''));
  late String _categoryId = widget.options.firstOrNull?.id ?? '';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmountInput(_amount.text);
    if (amount == null) return setState(() => _error = 'Enter an amount greater than 0 (max 2 decimals)');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final existing = widget.existing;
      if (existing == null) {
        await widget.api.createBudget(categoryId: _categoryId.isEmpty ? null : _categoryId, amountMinor: amount);
      } else {
        await widget.api.updateBudget(existing.id, amount);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'New budget' : 'Edit budget'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        if (existing == null)
          DropdownButtonFormField<String>(
            initialValue: _categoryId,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [for (final o in widget.options) DropdownMenuItem(value: o.id, child: Text(o.label))],
            onChanged: (v) => setState(() => _categoryId = v ?? ''),
          )
        else
          Text(existing.category ?? 'Overall monthly', style: const TextStyle(fontWeight: FontWeight.w700)),
        TextField(
          key: const Key('budgetAmount'),
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Monthly limit', suffixText: 'MMK'),
        ),
        if (_error != null) Text(_error!, style: const TextStyle(color: Palette.over, fontWeight: FontWeight.w600)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
