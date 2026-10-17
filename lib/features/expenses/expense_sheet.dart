// Add and edit an expense.
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/palette.dart';
import '../../data/api.dart';
import '../../data/models.dart';

/// Returns warnings after a save, const [] after a delete, null when cancelled.
Future<List<BudgetWarning>?> showExpenseSheet(
  BuildContext context, {
  required Api api,
  required List<Category> categories,
  Expense? existing,
}) =>
    showModalBottomSheet<List<BudgetWarning>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ExpenseSheet(api: api, categories: categories, existing: existing),
    );

class _ExpenseSheet extends StatefulWidget {
  const new({required this.api, required this.categories, this.existing});

  final Api api;
  final List<Category> categories;
  final Expense? existing;

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  late final _amount = TextEditingController(
      text: widget.existing == null ? '' : formatMmk(widget.existing!.amountMinor).replaceAll(' MMK', ''));
  late final _note = TextEditingController(text: widget.existing?.description ?? '');
  late String? _categoryId = widget.existing?.categoryId;
  late PaymentMethod _method = widget.existing?.method ?? PaymentMethod.cash;
  late DateTime _date = widget.existing?.spentAt ?? DateUtils.dateOnly(DateTime.now());
  String? _amountError, _categoryError, _apiError;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmountInput(_amount.text);
    setState(() {
      _amountError = amount == null ? 'Enter an amount greater than 0 (max 2 decimals)' : null;
      _categoryError = _categoryId == null ? 'Pick a category' : null;
      _apiError = null;
    });
    if (amount == null || _categoryId == null) return;
    final input = ExpenseInput(
      amountMinor: amount,
      categoryId: _categoryId!,
      method: _method,
      spentAt: _date,
      description: _note.text,
    );
    await _run(() async {
      final existing = widget.existing;
      final (_, warnings) =
          existing == null ? await widget.api.createExpense(input) : await widget.api.updateExpense(existing.id, input);
      return warnings;
    });
  }

  Future<void> _delete() async {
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
    if (ok != true) return;
    await _run(() async {
      await widget.api.deleteExpense(widget.existing!.id);
      return const <BudgetWarning>[];
    });
  }

  Future<void> _run(Future<List<BudgetWarning>> Function() call) async {
    setState(() => _busy = true);
    try {
      final result = await call();
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _apiError = e.message;
          _busy = false;
        });
      }
    }
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final isToday = dateKey(_date) == dateKey(DateTime.now());
    const label = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.muted);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Row(children: [
              Expanded(
                child: Text(widget.existing == null ? 'New expense' : 'Edit expense',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              ),
              if (widget.existing != null)
                IconButton(
                  tooltip: 'Delete expense',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy ? null : _delete,
                ),
            ]),
            TextField(
              key: const Key('amount'),
              controller: _amount,
              autofocus: widget.existing == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -1),
              decoration: InputDecoration(
                labelText: 'Amount',
                suffixText: 'MMK',
                errorText: _amountError,
                filled: false,
                border: const UnderlineInputBorder(),
              ),
            ),
            const Text('Category', style: label),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in widget.categories)
                ChoiceChip(
                  label: Text(c.name),
                  selected: c.id == _categoryId,
                  onSelected: (_) => setState(() {
                    _categoryId = c.id;
                    _categoryError = null;
                  }),
                ),
            ]),
            if (_categoryError != null) Text(_categoryError!, style: const TextStyle(color: Palette.over)),
            const Text('Paid with', style: label),
            SegmentedButton<PaymentMethod>(
              showSelectedIcon: false,
              segments: [for (final m in PaymentMethod.values) ButtonSegment(value: m, label: Text(m.label))],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                  side: const BorderSide(color: Palette.divider), borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.calendar_today_outlined, color: Palette.accent),
              title: Text(isToday ? 'Today · ${shortDate(_date)}' : shortDate(_date),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDate,
            ),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_apiError != null) Text(_apiError!, style: const TextStyle(color: Palette.over)),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
