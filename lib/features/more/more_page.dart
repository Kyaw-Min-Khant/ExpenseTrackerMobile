// Budgets, categories, and account.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/palette.dart';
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
    final card = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text('More', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
          ),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: card,
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: const CircleAvatar(
                radius: 26,
                backgroundColor: Palette.hero,
                child: Icon(Icons.person_outline, color: Palette.heroBar),
              ),
              title: const Text('Logged in as', style: TextStyle(fontSize: 13, color: Palette.muted)),
              subtitle: Text(email, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: card,
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined, color: Palette.hero),
                title: const Text('Budgets', style: TextStyle(fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushWithCategories(context, BudgetsPage(onChanged: onBudgetsChanged)),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16, color: Palette.divider),
              ListTile(
                leading: const Icon(Icons.sell_outlined, color: Palette.hero),
                title: const Text('Categories', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Defaults plus your own'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushWithCategories(context, CategoriesPage(onChanged: onCategoriesChanged)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: card,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.logout, color: Palette.over),
              title: const Text('Log out', style: TextStyle(fontWeight: FontWeight.w800, color: Palette.over)),
              onTap: () => _logout(context),
            ),
          ),
        ],
      ),
    );
  }
}
