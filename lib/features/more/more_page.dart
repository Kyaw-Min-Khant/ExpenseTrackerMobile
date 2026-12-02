// Budgets, categories, and account.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/palette.dart';
import '../../core/wallet_card.dart';
import '../auth/auth_cubit.dart';
import 'budgets_page.dart';
import 'categories_page.dart';

/// Pushes a page that still sees the Shell's categories cubit.
void pushWithCategories(BuildContext context, Widget page) {
  final categories = context.read<CategoriesCubit>();
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => BlocProvider.value(value: categories, child: page),
  ));
}

class MorePage extends StatelessWidget {
  const new({super.key, required this.email, required this.onBudgetsChanged, required this.onCategoriesChanged});

  final String email;
  final VoidCallback onBudgetsChanged, onCategoriesChanged;

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok == true && context.mounted) context.read<AuthCubit>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final initial = email.isEmpty ? '?' : email[0].toUpperCase();
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text('More', style: TextStyle(fontFamily: display, fontSize: 28, fontWeight: FontWeight.w700)),
          ),
          WalletCard(
            padding: const EdgeInsets.all(18),
            child: Row(spacing: 14, children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                child: Text(initial,
                    style: const TextStyle(fontFamily: display, fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  const Text('Logged in as', style: TextStyle(fontSize: 13, color: Palette.heroText)),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(children: [
              ListTile(
                leading: const _IconSquare(Icons.account_balance_wallet_outlined),
                title: const Text('Budgets'),
                subtitle: const Text('Monthly limits, overall and per category'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushWithCategories(context, BudgetsPage(onChanged: onBudgetsChanged)),
              ),
              const Divider(indent: 68, endIndent: 16),
              ListTile(
                leading: const _IconSquare(Icons.sell_outlined),
                title: const Text('Categories'),
                subtitle: const Text('Defaults plus your own'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushWithCategories(context, CategoriesPage(onChanged: onCategoriesChanged)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const _IconSquare(Icons.logout, color: Palette.over),
              title: const Text('Log out', style: TextStyle(color: Palette.over)),
              onTap: () => _logout(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconSquare extends StatelessWidget {
  const new(this.icon, {this.color = Palette.accent});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: color),
      );
}
