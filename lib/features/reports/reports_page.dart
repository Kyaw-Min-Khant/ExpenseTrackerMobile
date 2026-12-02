// Monthly income, spend, and breakdowns.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/money.dart';
import '../../core/month.dart';
import '../../core/month_pill.dart';
import '../../core/palette.dart';
import '../../core/wallet_card.dart';
import '../../data/models.dart';
import '../expenses/category_icon.dart';
import '../fetch_cubit.dart';

typedef ReportCubit = FetchCubit<MonthlyReport>;

int _max(Iterable<int> xs) => xs.fold(0, (m, x) => x > m ? x : m);

const _sectionTitle = TextStyle(fontFamily: display, fontSize: 17, fontWeight: FontWeight.w700);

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
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text('Reports', style: TextStyle(fontFamily: display, fontSize: 28, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: MonthPill(
                month: s.month,
                onPrevious: () => cubit.setMonth(addMonths(s.month, -1)),
                onNext: isCurrent ? null : () => cubit.setMonth(addMonths(s.month, 1)),
              ),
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
                  : RefreshIndicator(onRefresh: cubit.load, child: _ReportBody(r, month: s.month)),
            ),
          ]),
        );
      },
    );
  }
}

class _ReportBody extends StatelessWidget {
  const new(this.r, {required this.month});

  final MonthlyReport r;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
      children: [
        _Totals(r),
        if (r.expenseCount == 0)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: Text('No expenses this month', style: TextStyle(color: Palette.muted))),
          )
        else ...[
          _Section('By category', [
            Center(child: _Donut(r.byCategory, totalMinor: r.totalExpenseMinor)),
            for (final c in r.byCategory)
              _Bar(c, max: _max(r.byCategory.map((x) => x.totalMinor)), color: categoryColor(c.label), dot: true),
          ]),
          _Section('By day', [_DayChart(r.byDay, month: month)]),
          _Section('By payment method', [
            for (final p in r.byPaymentMethod)
              _Bar(p, max: _max(r.byPaymentMethod.map((x) => x.totalMinor)), color: Palette.accent),
          ]),
        ],
      ],
    );
  }
}

/// Net on the wallet card, with income and spend underneath.
class _Totals extends StatelessWidget {
  const new(this.r);

  final MonthlyReport r;

  @override
  Widget build(BuildContext context) {
    final negative = r.netMinor < 0;
    final dim = negative ? Palette.overHeroText : Palette.heroText;
    Widget stat(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text(label, style: TextStyle(fontSize: 13, color: dim)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white, fontFeatures: tabular)),
            ),
          ]),
        );
    return WalletCard(
      danger: negative,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Net', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: dim)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '${r.netMinor > 0 ? '+' : ''}${formatMmk(r.netMinor)}',
            style: const TextStyle(
                fontFamily: display, fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -1),
          ),
        ),
        const SizedBox(height: 16),
        Row(spacing: 16, children: [
          stat('Income', formatMmk(r.totalIncomeMinor)),
          stat('Spent', formatMmk(r.totalExpenseMinor)),
        ]),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const new(this.title, this.rows);

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            Text(title, style: _sectionTitle),
            ...rows,
          ]),
        ),
      ),
    );
  }
}

/// Label, amount, and a bar scaled to the section's largest total. A count of 0 hides "· n items".
class _Bar extends StatelessWidget {
  const new(this.b, {required this.max, this.color = Palette.okBar, this.dot = false});

  final Breakdown b;
  final int max;
  final Color color;

  /// Colour dot before the label, matching the donut.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final amount = formatMmk(b.totalMinor);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      Row(spacing: 8, children: [
        if (dot) Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        Expanded(child: Text(b.label, style: const TextStyle(fontWeight: FontWeight.w700))),
        // The amount gets up to two thirds of the row, the label the rest.
        Flexible(
          flex: 2,
          child: Text(b.count == 0 ? amount : '$amount · ${b.count} ${b.count == 1 ? 'item' : 'items'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Palette.muted, fontFeatures: tabular)),
        ),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: max == 0 ? 0 : b.totalMinor / max,
          minHeight: 6,
          color: color,
          backgroundColor: Palette.track,
        ),
      ),
    ]);
  }
}

/// Category share of the month's spend, total in the middle.
class _Donut extends StatelessWidget {
  const new(this.parts, {required this.totalMinor});

  final List<Breakdown> parts;
  final int totalMinor;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 164,
      child: CustomPaint(
        painter: _DonutPainter([for (final p in parts) (p.totalMinor, categoryColor(p.label))]),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              child: Text(formatMmk(totalMinor).replaceAll(' MMK', ''),
                  style: const TextStyle(fontFamily: display, fontSize: 22, fontWeight: FontWeight.w700)),
            ),
            const Text('MMK spent', style: TextStyle(fontSize: 12, color: Palette.muted)),
          ]),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.parts);

  final List<(int, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold(0, (s, p) => s + p.$1);
    const stroke = 18.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = Palette.track);
    if (total == 0) return;
    // A small gap between segments keeps neighbouring colours apart.
    final gap = parts.length > 1 ? 0.04 : 0.0;
    var start = -math.pi / 2;
    for (final (value, color) in parts) {
      final sweep = value / total * math.pi * 2;
      if (sweep > gap) canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.parts != parts;
}

/// One column per day of the month; the busiest day is called out underneath.
class _DayChart extends StatelessWidget {
  const new(this.days, {required this.month});

  final List<({DateTime date, int totalMinor})> days;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final byDay = {for (final d in days) d.date.day: d.totalMinor};
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final max = _max(byDay.values);
    final peak = days.isEmpty ? null : days.reduce((a, b) => b.totalMinor > a.totalMinor ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      SizedBox(
        height: 110,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 3, children: [
          for (var day = 1; day <= daysInMonth; day++)
            Expanded(
              child: FractionallySizedBox(
                heightFactor: max == 0 ? 0.02 : math.max(0.02, (byDay[day] ?? 0) / max),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: day == peak?.date.day ? Palette.accent : Palette.okBar.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ]),
      ),
      Row(children: [
        const Text('1', style: TextStyle(fontSize: 11, color: Palette.muted)),
        const Spacer(),
        Text('$daysInMonth', style: const TextStyle(fontSize: 11, color: Palette.muted)),
      ]),
      if (peak != null)
        Text('Busiest day: ${shortDate(peak.date)}, ${formatMmk(peak.totalMinor)}',
            style: const TextStyle(fontSize: 13, color: Palette.muted, fontFeatures: tabular)),
    ]);
  }
}
