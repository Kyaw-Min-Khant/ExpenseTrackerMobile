// Monthly income, spend, and breakdowns.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/palette.dart';
import '../../data/models.dart';
import '../fetch_cubit.dart';

typedef ReportCubit = FetchCubit<MonthlyReport>;

int _max(Iterable<int> xs) => xs.fold(0, (m, x) => x > m ? x : m);

class ReportsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReportCubit, FetchState<MonthlyReport>>(
      builder: (context, s) {
        final cubit = context.read<ReportCubit>();
        final now = DateTime.now();
        final isCurrent = !s.month.isBefore(DateTime(now.year, now.month));
        final r = s.data;
        return SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(children: [
                const Expanded(child: Text('Reports', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => cubit.setMonth(addMonths(s.month, -1)),
                ),
                Text(monthLabel(s.month), style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: isCurrent ? null : () => cubit.setMonth(addMonths(s.month, 1)),
                ),
              ]),
            ),
            Expanded(
              child: r == null
                  ? Center(
                      child: s.error == null
                          ? const CircularProgressIndicator()
                          : Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                              Text(s.error!, textAlign: TextAlign.center),
                              TextButton(onPressed: cubit.load, child: const Text('Retry')),
                            ]),
                    )
                  : RefreshIndicator(onRefresh: cubit.load, child: _ReportBody(r)),
            ),
          ]),
        );
      },
    );
  }
}

class _ReportBody extends StatelessWidget {
  const new(this.r);

  final MonthlyReport r;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(spacing: 8, children: [
          _Total('Income', formatMmk(r.totalIncomeMinor)),
          _Total('Spent', formatMmk(r.totalExpenseMinor)),
          _Total('Net', '${r.netMinor > 0 ? '+' : ''}${formatMmk(r.netMinor)}', dark: true, negative: r.netMinor < 0),
        ]),
        if (r.expenseCount == 0)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: Text('No expenses this month', style: TextStyle(color: Palette.muted))),
          )
        else ...[
          _Section('By category', [for (final c in r.byCategory) _Bar(c, max: _max(r.byCategory.map((x) => x.totalMinor)))]),
          _Section('By day', [
            for (final d in r.byDay)
              _Bar((label: shortDate(d.date), totalMinor: d.totalMinor, count: 0), max: _max(r.byDay.map((x) => x.totalMinor))),
          ]),
          _Section('By payment method', [
            for (final p in r.byPaymentMethod) _Bar(p, max: _max(r.byPaymentMethod.map((x) => x.totalMinor)), color: Palette.hero),
          ]),
        ],
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const new(this.label, this.value, {this.dark = false, this.negative = false});

  final String label, value;
  final bool dark, negative;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : Palette.ink;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: dark ? (negative ? Palette.overHero : Palette.hero) : Palette.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
          Text(label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? Palette.heroText : Palette.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg)),
          ),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new(this.title, this.rows);

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 14),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ...rows,
        ]),
      ),
    );
  }
}

/// Label, amount, and a bar scaled to the section's largest total. A count of 0 hides "· n items".
class _Bar extends StatelessWidget {
  const new(this.b, {required this.max, this.color = Palette.okBar});

  final Breakdown b;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final amount = formatMmk(b.totalMinor);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      Row(children: [
        Expanded(child: Text(b.label, style: const TextStyle(fontWeight: FontWeight.w700))),
        Text(b.count == 0 ? amount : '$amount · ${b.count} ${b.count == 1 ? 'item' : 'items'}'),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: max == 0 ? 0 : b.totalMinor / max,
          minHeight: 8,
          color: color,
          backgroundColor: Palette.track,
        ),
      ),
    ]);
  }
}
