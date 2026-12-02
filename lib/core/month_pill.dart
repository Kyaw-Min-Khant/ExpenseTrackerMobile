// "‹ October 2026 ›" switcher shared by Home, Transactions, and Reports.
import 'package:flutter/material.dart';

import 'month.dart';
import 'palette.dart';

class MonthPill extends StatelessWidget {
  const new({super.key, required this.month, required this.onPrevious, required this.onNext});

  final DateTime month;
  final VoidCallback onPrevious;

  /// Null on the current month: there is nothing to show in the future.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Palette.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left, size: 20),
            onPressed: onPrevious,
          ),
          Text(monthLabel(month), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          IconButton(
            tooltip: 'Next month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right, size: 20),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
