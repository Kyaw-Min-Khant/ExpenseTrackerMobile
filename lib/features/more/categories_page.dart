// Custom categories. Defaults stay locked.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../core/palette.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../expenses/category_icon.dart';
import '../fetch_cubit.dart';

typedef CategoriesCubit = FetchCubit<List<Category>>;

class CategoriesPage extends StatelessWidget {
  const new({super.key, this.onChanged});

  /// Called after any add, rename, or delete so other screens can reload.
  final VoidCallback? onChanged;

  Future<void> _nameDialog(BuildContext context, {Category? existing}) async {
    final api = context.read<Api>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _NameDialog(
        title: existing == null ? 'New category' : 'Rename category',
        initial: existing?.name ?? '',
        onSave: (name) => existing == null ? api.createCategory(name) : api.updateCategory(existing.id, name),
      ),
    );
    if (saved == true && context.mounted) {
      context.read<CategoriesCubit>().load();
      onChanged?.call();
    }
  }

  Future<void> _delete(BuildContext context, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await context.read<Api>().deleteCategory(c.id);
      if (context.mounted) {
        context.read<CategoriesCubit>().load();
        onChanged?.call();
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CategoriesCubit>().state;
    final all = s.data ?? const <Category>[];
    final custom = all.where((c) => !c.isDefault).toList();
    final defaults = all.where((c) => c.isDefault).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Categories'), backgroundColor: Colors.transparent),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _nameDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (s.error != null)
            Row(children: [
              Expanded(child: Text(s.error!, style: const TextStyle(color: Palette.over))),
              TextButton(onPressed: context.read<CategoriesCubit>().load, child: const Text('Retry')),
            ]),
          if (s.data == null && s.error == null)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          if (custom.isNotEmpty) ...[
            const _Heading('YOURS'),
            _Group([
              for (final c in custom)
                ListTile(
                  leading: Icon(categoryIcon(c.name), color: Palette.hero),
                  title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: c.description == null ? null : Text(c.description!),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Rename ${c.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _nameDialog(context, existing: c),
                    ),
                    IconButton(
                      tooltip: 'Delete ${c.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context, c),
                    ),
                  ]),
                ),
            ]),
          ],
          const _Heading('DEFAULT'),
          _Group([
            for (final c in defaults)
              ListTile(
                leading: Icon(categoryIcon(c.name), color: Palette.hero),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.lock_outline, size: 18, color: Palette.muted, semanticLabel: "Default, can't be changed"),
              ),
          ]),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Palette.muted)),
      );
}

class _Group extends StatelessWidget {
  const new(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Column(children: children),
      );
}

class _NameDialog extends StatefulWidget {
  const new({required this.title, required this.initial, required this.onSave});

  final String title, initial;
  final Future<Object?> Function(String name) onSave;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Enter a name');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(name);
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
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 100,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
      ),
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
