// Four-tab shell. Owns the shared cubits and the add-expense button.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api.dart';
import '../data/models.dart';
import 'fetch_cubit.dart';
import 'home/home_page.dart';

class Shell extends StatefulWidget {
  const new({super.key, required this.email});

  final String email;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final Api api = context.read<Api>();
  late final status = StatusCubit(api.budgetStatus)..load();
  late final categories = FetchCubit<List<Category>>((_) => api.categories())..load();
  int _tab = 0;

  @override
  void dispose() {
    status.close();
    categories.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: status),
        BlocProvider.value(value: categories),
      ],
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            HomePage(onManageBudgets: () {}, onCategoryTap: (_, _) {}),
            const Placeholder(),
            const Placeholder(),
            const Placeholder(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Transactions'),
            NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
            NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
          ],
        ),
      ),
    );
  }
}
