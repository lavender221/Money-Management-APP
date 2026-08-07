import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';

/// 分類與標籤的管理畫面：新增/編輯/刪除分類本身、標籤本身。
/// 交易表單裡選分類、選標籤是另外一塊，這裡不處理。
class CategoryTagManagementScreen extends StatefulWidget {
  const CategoryTagManagementScreen({super.key});

  @override
  State<CategoryTagManagementScreen> createState() =>
      _CategoryTagManagementScreenState();
}

class _CategoryTagManagementScreenState
    extends State<CategoryTagManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onCategoryTab = _tabController.index == 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('分類與標籤'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [Tab(text: '分類'), Tab(text: '標籤')],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [_CategoryTab(), _TagTab()],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) =>
              onCategoryTab ? const _CategoryFormDialog() : const _TagFormDialog(),
        ),
        tooltip: onCategoryTab ? '新增分類' : '新增標籤',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _CategoryTab extends ConsumerWidget {
  const _CategoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoryListProvider);

    return categoriesAsync.when(
      data: (categories) {
        if (categories.isEmpty) {
          return const Center(child: Text('還沒有任何分類，點右下角「+」新增'));
        }
        final expense = categories
            .where((c) => c.type == CategoryType.expense && c.parentId == null)
            .toList();
        final income = categories
            .where((c) => c.type == CategoryType.income && c.parentId == null)
            .toList();
        List<Category> childrenOf(int parentId) =>
            categories.where((c) => c.parentId == parentId).toList();

        return ListView(
          children: [
            _CategoryGroup(
              title: '支出',
              topLevel: expense,
              childrenOf: childrenOf,
              allCategories: categories,
            ),
            _CategoryGroup(
              title: '收入',
              topLevel: income,
              childrenOf: childrenOf,
              allCategories: categories,
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(child: Text('讀取失敗：$error')),
    );
  }
}

class _CategoryGroup extends StatelessWidget {
  const _CategoryGroup({
    required this.title,
    required this.topLevel,
    required this.childrenOf,
    required this.allCategories,
  });

  final String title;
  final List<Category> topLevel;
  final List<Category> Function(int parentId) childrenOf;
  final List<Category> allCategories;

  @override
  Widget build(BuildContext context) {
    if (topLevel.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final category in topLevel) ...[
          _CategoryRow(category: category, allCategories: allCategories),
          for (final child in childrenOf(category.id))
            _CategoryRow(
              category: child,
              allCategories: allCategories,
              indent: true,
            ),
        ],
      ],
    );
  }
}

class _CategoryRow extends ConsumerWidget {
  const _CategoryRow({
    required this.category,
    required this.allCategories,
    this.indent = false,
  });

  final Category category;
  final List<Category> allCategories;
  final bool indent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: EdgeInsets.only(left: indent ? 48 : 16, right: 8),
      title: Text(category.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: '編輯',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => _CategoryFormDialog(existing: category),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '刪除',
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final hasChildren = allCategories.any((c) => c.parentId == category.id);
    if (hasChildren) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('這個分類底下還有子分類，請先刪除子分類')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除分類'),
        content: Text('確定要刪除「${category.name}」嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(categoryRepositoryProvider).delete(category.id);
    }
  }
}

class _CategoryFormDialog extends ConsumerStatefulWidget {
  const _CategoryFormDialog({this.existing});

  final Category? existing;

  @override
  ConsumerState<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends ConsumerState<_CategoryFormDialog> {
  late final TextEditingController _nameController;
  late CategoryType _type;
  int? _parentId;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _type = widget.existing?.type ?? CategoryType.expense;
    _parentId = widget.existing?.parentId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit(List<Category> categories) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final repo = ref.read(categoryRepositoryProvider);
    if (_isEditing) {
      await repo.update(id: widget.existing!.id, name: name, parentId: _parentId);
    } else {
      await repo.add(name: name, type: _type, parentId: _parentId);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoryListProvider);
    final categories = categoriesAsync.valueOrNull ?? const <Category>[];
    final hasChildren =
        _isEditing && categories.any((c) => c.parentId == widget.existing!.id);

    final parentOptions = categories
        .where((c) =>
            c.type == _type && c.parentId == null && c.id != widget.existing?.id)
        .toList();

    return AlertDialog(
      title: Text(_isEditing ? '編輯分類' : '新增分類'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('categoryNameField'),
            controller: _nameController,
            decoration: const InputDecoration(labelText: '名稱'),
            autofocus: true,
          ),
          const SizedBox(height: 12),
          if (_isEditing)
            Text('類型：${_type == CategoryType.expense ? '支出' : '收入'}（新增後不能更改）')
          else
            SegmentedButton<CategoryType>(
              segments: const [
                ButtonSegment(value: CategoryType.expense, label: Text('支出')),
                ButtonSegment(value: CategoryType.income, label: Text('收入')),
              ],
              selected: {_type},
              onSelectionChanged: (selection) => setState(() {
                _type = selection.first;
                _parentId = null;
              }),
            ),
          const SizedBox(height: 12),
          if (hasChildren)
            const Text('這個分類底下有子分類，不能再設定上層分類')
          else
            DropdownButtonFormField<int?>(
              initialValue: parentOptions.any((c) => c.id == _parentId)
                  ? _parentId
                  : null,
              decoration: const InputDecoration(labelText: '上層分類（可不選）'),
              items: [
                const DropdownMenuItem(value: null, child: Text('無（頂層分類）')),
                for (final parent in parentOptions)
                  DropdownMenuItem(value: parent.id, child: Text(parent.name)),
              ],
              onChanged: (value) => setState(() => _parentId = value),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => _submit(categories),
          child: Text(_isEditing ? '儲存' : '新增'),
        ),
      ],
    );
  }
}

class _TagTab extends ConsumerWidget {
  const _TagTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tagsAsync = ref.watch(tagListProvider);

    return tagsAsync.when(
      data: (tags) {
        if (tags.isEmpty) {
          return const Center(child: Text('還沒有任何標籤，點右下角「+」新增'));
        }
        return ListView.builder(
          itemCount: tags.length,
          itemBuilder: (context, index) {
            final tag = tags[index];
            return ListTile(
              title: Text(tag.name),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: '編輯',
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _TagFormDialog(existing: tag),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: '刪除',
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('刪除標籤'),
                          content: Text('確定要刪除「${tag.name}」嗎？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(false),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(true),
                              child: const Text('刪除'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref.read(tagRepositoryProvider).delete(tag.id);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(child: Text('讀取失敗：$error')),
    );
  }
}

class _TagFormDialog extends ConsumerStatefulWidget {
  const _TagFormDialog({this.existing});

  final Tag? existing;

  @override
  ConsumerState<_TagFormDialog> createState() => _TagFormDialogState();
}

class _TagFormDialogState extends ConsumerState<_TagFormDialog> {
  late final TextEditingController _nameController;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final repo = ref.read(tagRepositoryProvider);
    if (_isEditing) {
      await repo.update(id: widget.existing!.id, name: name);
    } else {
      await repo.add(name: name);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? '編輯標籤' : '新增標籤'),
      content: TextField(
        key: const Key('tagNameField'),
        controller: _nameController,
        decoration: const InputDecoration(labelText: '名稱'),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(onPressed: _submit, child: Text(_isEditing ? '儲存' : '新增')),
      ],
    );
  }
}
