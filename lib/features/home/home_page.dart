// Daily allowance and budget status for the selected month.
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

typedef StatusCubit = FetchCubit<List<BudgetStatus>>;

/// Text and bar colours for a budget's usage.
({Color text, Color bar}) budgetColors(double percentUsed, bool exceeded) {
  if (exceeded || percentUsed >= 100) {
    return (text: Palette.over, bar: Palette.overBar);
  }
  if (percentUsed >= 80) return (text: Palette.warn, bar: Palette.warnBar);
  return (text: Palette.ok, bar: Palette.okBar);
}

String _amount(int minor) => formatMmk(minor).replaceAll(' MMK', '');

class HomePage extends StatelessWidget {
  const new({
    super.key,
    required this.onManageBudgets,
    required this.onCategoryTap,
    this.now = DateTime.now,
  });

  final VoidCallback onManageBudgets;
  final void Function(String category, DateTime month) onCategoryTap;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StatusCubit, FetchState<List<BudgetStatus>>>(
      builder: (context, s) {
        final cubit = context.read<StatusCubit>();
        final today = now();
        final isCurrent = !s.month.isBefore(DateTime(today.year, today.month));
        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    MonthPill(
                      month: s.month,
                      onPrevious: () => cubit.setMonth(addMonths(s.month, -1)),
                      onNext: isCurrent ? null : () => cubit.setMonth(addMonths(s.month, 1)),
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(context, s, cubit, today, isCurrent)),
            ],
          ),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    FetchState<List<BudgetStatus>> s,
    StatusCubit cubit,
    DateTime today,
    bool isCurrent,
  ) {
    final data = s.data;
    if (data == null) {
      return s.error == null
          ? const Center(child: CircularProgressIndicator())
          : _ErrorView(message: s.error!, onRetry: cubit.load);
    }
    if (data.isEmpty) return _EmptyView(onCreate: onManageBudgets);

    final overall = data.where((b) => b.isOverall).firstOrNull;
    final categories = data.where((b) => !b.isOverall).toList();
    return RefreshIndicator(
      onRefresh: cubit.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
        children: [
          if (s.error != null)
            _ErrorView(message: s.error!, onRetry: cubit.load, compact: true),
          overall == null
              ? _SetBudgetCard(onSet: onManageBudgets)
              : _Hero(status: overall, isCurrent: isCurrent, today: today),
          for (final c in categories.where((c) => c.percentUsed >= 80)) ...[
            const SizedBox(height: 10),
            _Banner('${c.category} is at ${c.percentUsed.round()}% of budget'),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              const Text(
                'By category',
                style: TextStyle(fontFamily: display, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(onPressed: onManageBudgets, child: const Text('Manage')),
            ],
          ),
          const SizedBox(height: 4),
          // Two tiles per row; rows stretch so a tile pair always lines up.
          for (var i = 0; i < categories.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final c in categories.skip(i).take(2))
                    Expanded(
                      child: _CategoryTile(
                        status: c,
                        onTap: () => onCategoryTap(c.category!, s.month),
                      ),
                    ),
                  if (i + 1 >= categories.length) const Expanded(child: SizedBox()),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const new({
    required this.status,
    required this.isCurrent,
    required this.today,
  });

  final BudgetStatus status;
  final bool isCurrent;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final over = status.remainingMinor < 0;
    final dim = over ? Palette.overHeroText : Palette.heroText;
    final daysLeft = daysLeftInMonth(today);
    final pct = status.percentUsed.round();
    const big = TextStyle(
      fontFamily: display,
      fontSize: 52,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.5,
      height: 1.05,
      color: Colors.white,
    );
    final unit = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: dim);
    final small = TextStyle(fontSize: 14, color: dim);

    final List<Widget> top;
    if (!isCurrent) {
      top = [
        Text(
          'Spent ${formatMmk(status.spentMinor)} of ${formatMmk(status.limitMinor)}',
          style: const TextStyle(
            fontFamily: display,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ];
    } else if (over) {
      top = [
        Text('Over budget by', style: small.copyWith(fontWeight: FontWeight.w600)),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: _amount(-status.remainingMinor), style: big),
              TextSpan(text: ' MMK', style: unit),
            ],
          ),
        ),
        Text(
          daysLeft == 1 ? 'on the last day of the month' : 'with $daysLeft days left',
          style: small,
        ),
      ];
    } else {
      top = [
        Text('You can spend', style: small.copyWith(fontWeight: FontWeight.w600)),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: _amount(dailyAllowanceMinor(status.remainingMinor, daysLeft)),
                style: big,
              ),
              TextSpan(text: ' MMK / day', style: unit),
            ],
          ),
        ),
        Text(
          daysLeft == 1 ? 'for today' : 'for the next $daysLeft days',
          style: small,
        ),
      ];
    }

    return WalletCard(
      danger: over,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          ...top,
          const SizedBox(height: 22),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (status.percentUsed / 100).clamp(0, 1),
              minHeight: 6,
              color: over ? const Color(0xFFFF8A80) : Palette.heroBar,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            over
                ? '${formatMmk(status.spentMinor)} of ${formatMmk(status.limitMinor)} spent · $pct%'
                : '${formatMmk(status.remainingMinor)} left · $pct% used',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const new({required this.status, required this.onTap});

  final BudgetStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = budgetColors(status.percentUsed, status.exceeded);
    final pct = status.percentUsed.round();
    final left = status.remainingMinor;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CategoryBadge(status.category!, size: 36),
                  const Spacer(),
                  if (pct >= 80) Icon(Icons.warning_amber_rounded, size: 18, color: colors.text),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                status.category!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.muted),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  fontFamily: display,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: colors.text,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (status.percentUsed / 100).clamp(0, 1),
                  minHeight: 5,
                  color: colors.bar,
                  backgroundColor: Palette.track,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                left >= 0 ? '${_amount(left)} left' : '${_amount(-left)} over',
                style: const TextStyle(fontSize: 12, color: Palette.muted, fontFeatures: tabular),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Palette.warnSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        spacing: 12,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Palette.warn, size: 20),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B4408),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetBudgetCard extends StatelessWidget {
  const new({required this.onSet});

  final VoidCallback onSet;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: Palette.accentSoft,
              child: Icon(Icons.account_balance_wallet_outlined, color: Palette.accent),
            ),
            const SizedBox(height: 2),
            const Text(
              'Set a monthly budget to see your daily allowance',
              style: TextStyle(
                fontFamily: display,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: Palette.ink,
              ),
            ),
            const Text(
              "Your daily allowance is what's left of your monthly budget, split over the days left in the month.",
              style: TextStyle(fontSize: 14, height: 1.5, color: Palette.muted),
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: onSet,
              icon: const Icon(Icons.add),
              label: const Text('Set budget'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const new({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            const CircleAvatar(
              radius: 48,
              backgroundColor: Palette.accentSoft,
              child: Icon(Icons.account_balance_wallet_outlined, size: 42, color: Palette.accent),
            ),
            const SizedBox(height: 4),
            const Text(
              'Create your first budget',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: display, fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const Text(
              'Set a monthly limit, then log expenses to see how much you can spend each day.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.5, color: Palette.muted),
            ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: onCreate,
              style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
              child: const Text('Create budget'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const new({
    required this.message,
    required this.onRetry,
    this.compact = false,
  });

  final String message;
  final Future<void> Function() onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final retry = TextButton(onPressed: onRetry, child: const Text('Retry'));
    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(child: Text(message, style: const TextStyle(color: Palette.over))),
            retry,
          ],
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: Palette.muted),
            Text(message, textAlign: TextAlign.center),
            retry,
          ],
        ),
      ),
    );
  }
}
