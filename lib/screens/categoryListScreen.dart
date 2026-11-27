import 'package:flutter/material.dart';

import '../models/category.dart';
import '../screens/addCategoryScreen.dart';
import '../services/app_settings_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_prefs.dart';
import '../utils/app_theme_extensions.dart';
import '../utils/layout_breakpoints.dart';
import '../utils/local_image.dart';
import '../services/catalog_service.dart';
import '../widgets/add_new_fab.dart';
import '../widgets/dbHelper.dart';

class CategoryListScreen extends StatefulWidget {
  @override
  _CategoryListScreenState createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  final DbHelper _dbHelper = DbHelper();
  List<Category> _categories = [];
  bool _canDelete = false;
  bool _reordering = false;

  @override
  void initState() {
    super.initState();
    _refreshCategories();
  }

  Future<void> _fetchDelete() async {
    final canDelete = await AppSettingsService.instance.getBool(
      AppPrefs.enableDelete,
      defaultValue: false,
    );
    if (!mounted) return;
    setState(() {
      _canDelete = canDelete;
    });
  }

  Future<void> _fetchCategories() async {
    final categories = await _dbHelper.getCategories();
    if (!mounted) return;
    setState(() {
      _categories = categories;
    });
  }

  Future<void> _refreshCategories() async {
    await _fetchDelete();
    await _fetchCategories();
  }

  Future<void> _deleteCategory(int id) async {
    await CatalogService.instance.deleteCategory(id);
    await _fetchCategories();
  }

  Future<void> _toggleCategoryVisible(Category category) async {
    await CatalogService.instance.updateCategory(
      category.copyWith(isVisible: !category.isVisible),
    );
    _fetchCategories();
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (_reordering) return;
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _categories.removeAt(oldIndex);
      _categories.insert(newIndex, item);
      _reordering = true;
    });
    try {
      await CatalogService.instance.reorderCategories(_categories);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save order: $e')),
        );
        await _fetchCategories();
      }
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCategories,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: _categories.isEmpty
                ? _buildEmptyState()
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.fromLTRB(
                      horizontalScreenPadding(context),
                      8,
                      horizontalScreenPadding(context),
                      rootTabBodyBottomScrollPadding(context),
                    ),
                    itemCount: _categories.length,
                    onReorder: _onReorder,
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      final tile = _buildCategoryTile(category, index);
                      if (_canDelete) {
                        return Dismissible(
                          key: ValueKey('cat_${category.id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: const Icon(
                              Icons.delete_forever,
                              color: AppColors.error,
                              size: 24,
                            ),
                          ),
                          confirmDismiss: (direction) async {
                            return await showDialog<bool>(
                                  context: context,
                                  builder: (context) {
                                    return AlertDialog(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      title: const Text('Delete Category'),
                                      content: const Text(
                                        'Are you sure you want to delete this category?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(true),
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppColors.error,
                                          ),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    );
                                  },
                                ) ??
                                false;
                          },
                          onDismissed: (direction) async {
                            try {
                              await _deleteCategory(category.id!);
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Delete failed: $e'),
                                  ),
                                );
                                await _fetchCategories();
                              }
                            }
                          },
                          child: tile,
                        );
                      }
                      return KeyedSubtree(
                        key: ValueKey('cat_${category.id}'),
                        child: tile,
                      );
                    },
                  ),
          ),
        ),
      ),
      floatingActionButton: AddNewFab(
        heroTag: 'fab_category_list',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  AddCategoryScreen(onSave: _fetchCategories),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategoryTile(Category category, int index) {
    return Opacity(
      opacity: category.isVisible ? 1 : 0.55,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 64,
              height: 64,
              child: LocalOrAssetImage(
                path: category.imagePath,
                entity: LocalImageEntity.category,
                fit: BoxFit.cover,
              ),
            ),
          ),
          title: Text(
            category.name,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          subtitle: category.isVisible
              ? null
              : Text(
                  'Hidden from order catalog',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip:
                    category.isVisible ? 'Hide from catalog' : 'Show in catalog',
                onPressed: () => _toggleCategoryVisible(category),
                icon: Icon(
                  category.isVisible ? Icons.visibility : Icons.visibility_off,
                  color: category.isVisible
                      ? AppColors.primary
                      : context.colorScheme.onSurfaceVariant,
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.drag_handle,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AddCategoryScreen(
                  category: category,
                  onSave: _fetchCategories,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.2),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.category_outlined,
                    size: 34,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No Categories Found',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Add a category to get started.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
