// Add and edit an expense.
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/palette.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/slip_reader.dart';
import 'category_icon.dart';

/// Returns warnings after a save, const [] after a delete, null when cancelled.
Future<List<BudgetWarning>?> showExpenseSheet(
  BuildContext context, {
  required Api api,
  required List<Category> categories,
  Expense? existing,
  SlipReader? slipReader,
}) => showModalBottomSheet<List<BudgetWarning>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _ExpenseSheet(
    api: api,
    categories: categories,
    existing: existing,
    slipReader: slipReader,
  ),
);

class _ExpenseSheet extends StatefulWidget {
  const new({
    required this.api,
    required this.categories,
    this.existing,
    this.slipReader,
  });

  final Api api;
  final List<Category> categories;
  final Expense? existing;
  final SlipReader? slipReader;

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  late final _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : formatMmk(widget.existing!.amountMinor).replaceAll(' MMK', ''),
  );
  late final _note = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late String? _categoryId = widget.existing?.categoryId;
  late PaymentMethod _method = widget.existing?.method ?? PaymentMethod.cash;
  late DateTime _date =
      widget.existing?.spentAt ?? DateUtils.dateOnly(DateTime.now());
  String? _amountError, _categoryError, _apiError;
  bool _busy = false, _scanning = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmountInput(_amount.text);
    setState(() {
      _amountError = amount == null
          ? 'Enter an amount greater than 0 (max 2 decimals)'
          : null;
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
      final (_, warnings) = existing == null
          ? await widget.api.createExpense(input)
          : await widget.api.updateExpense(existing.id, input);
      return warnings;
    });
  }

  /// Fills the form from a slip photo; fields the model couldn't read are left as they are.
  Future<void> _scan(ImageSource source) async {
    setState(() {
      _busy = _scanning = true;
      _apiError = null;
    });
    try {
      final d = await widget.slipReader!.scan(source);
      debugPrint('SlipReader returned: $d');
      if (!mounted || d == null) return;
      setState(() {
        if (d.amountMinor != null) {
          _amount.text = formatMmk(d.amountMinor!).replaceAll(' MMK', '');
          _amountError = null;
        }
        if (d.categoryId != null) {
          _categoryId = d.categoryId;
          _categoryError = null;
        }
        if (d.method != null) _method = d.method!;
        if (d.date != null && !d.date!.isAfter(DateTime.now())) _date = d.date!;
        if (d.note != null) _note.text = d.note!;
      });
    } catch (e) {
      if (mounted) setState(() => _apiError = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = _scanning = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this expense?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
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
    } catch (e) {
      if (mounted) {
        setState(() {
          _apiError = errorText(e);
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
    const label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: Palette.muted,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existing == null ? 'New expense' : 'Edit expense',
                    style: const TextStyle(
                      fontFamily: display,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.existing != null)
                  IconButton(
                    tooltip: 'Delete expense',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy ? null : _delete,
                  ),
              ],
            ),
            if (widget.existing == null && widget.slipReader != null)
              _scanning
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 12,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                        Text(
                          'Reading slip…',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    )
                  : Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _scan(ImageSource.camera),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Scan slip'),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _scan(ImageSource.gallery),
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('From gallery'),
                          ),
                        ),
                      ],
                    ),
            TextField(
              key: const Key('amount'),
              controller: _amount,
              autofocus: widget.existing == null,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(
                fontFamily: display,
                fontSize: 44,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
              decoration: InputDecoration(
                labelText: 'Amount',
                suffixText: 'MMK',
                suffixStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Palette.muted,
                ),
                errorText: _amountError,
                filled: false,
                border: const UnderlineInputBorder(),
                enabledBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: Palette.divider),
                ),
                focusedBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: Palette.accent, width: 2),
                ),
              ),
            ),
            const Text('Category', style: label),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in widget.categories)
                  ChoiceChip(
                    avatar: Icon(
                      categoryIcon(c.name),
                      size: 18,
                      color: categoryColor(c.name),
                    ),
                    label: Text(c.name),
                    selectedColor: categoryColor(c.name)
                        .withValues(alpha: 0.14),
                    side: BorderSide(
                      color: c.id == _categoryId
                          ? categoryColor(c.name)
                          : Palette.divider,
                    ),
                    selected: c.id == _categoryId,
                    onSelected: (_) => setState(() {
                      _categoryId = c.id;
                      _categoryError = null;
                    }),
                  ),
              ],
            ),
            if (_categoryError != null)
              Text(
                _categoryError!,
                style: const TextStyle(color: Palette.over),
              ),
            const Text('Paid with', style: label),
            SegmentedButton<PaymentMethod>(
              showSelectedIcon: false,
              segments: [
                for (final m in PaymentMethod.values)
                  ButtonSegment(value: m, label: Text(m.label)),
              ],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Palette.divider),
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                Icons.calendar_today_outlined,
                color: Palette.accent,
              ),
              title: Text(
                isToday ? 'Today · ${shortDate(_date)}' : shortDate(_date),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDate,
            ),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_apiError != null)
              Text(_apiError!, style: const TextStyle(color: Palette.over)),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
