import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/data_bus.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/expense.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'expense_editor.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _expenseRepo = ExpenseRepository();
  final _planRepo = PlanRepository();

  List<Expense> _expenses = [];
  List<Plan> _plans = [];
  Map<String, double> _byCategory = {};
  double _total = 0;
  double _budgetTotal = 0;
  bool _loading = true;
  String? _error;
  final String _query = '';
  String? _categoryFilter;
  String? _planFilter;

  late final DataBus _bus;

  @override
  void initState() {
    super.initState();
    _bus = context.read<DataBus>();
    _bus.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _bus.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _expenseRepo.getAll(),
        _planRepo.getAll(),
        _expenseRepo.totalsByCategory(),
        _expenseRepo.total(),
      ]);
      final expenses = results[0] as List<Expense>;
      final plans = results[1] as List<Plan>;
      final byCategory = results[2] as Map<String, double>;
      final budgetTotal = plans.fold(0.0, (sum, p) => sum + p.estimatedBudget);
      final total = results[3] as double;
      if (mounted) {
        setState(() {
          _expenses = expenses;
          _plans = plans;
          _byCategory = byCategory;
          _budgetTotal = budgetTotal;
          _total = total;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load expenses.';
        });
      }
    }
  }

  List<Expense> get _visible {
    var list = _expenses;
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where(
            (e) =>
                e.description.toLowerCase().contains(q) ||
                e.category.toLowerCase().contains(q) ||
                (e.paidBy?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    if (_categoryFilter != null) {
      list = list.where((e) => e.category == _categoryFilter).toList();
    }
    if (_planFilter != null) {
      list = list.where((e) => e.planId == _planFilter).toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      body: _loading
          ? const AppLoadingState()
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                children: [
                  _summaryCard(),
                  _filterChips(),
                  if (_visible.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: AppEmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No expenses yet',
                        subtitle:
                            'Track what you two spend together to stay on budget.',
                      ),
                    )
                  else
                    for (final e in _visible) _expenseTile(e),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_expenses',
        onPressed: () => showExpenseEditor(context).then((_) => _load()),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
    );
  }

  Widget _summaryCard() {
    final scheme = Theme.of(context).colorScheme;
    final remaining = _budgetTotal - _total;
    final over = remaining < 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _summaryColumn(
                  'Estimated budget',
                  Fmt.money(_budgetTotal),
                  scheme.primary,
                ),
                _summaryColumn('Actual spent', Fmt.money(_total), scheme.error),
                _summaryColumn(
                  'Remaining',
                  Fmt.money(remaining.abs()),
                  over ? scheme.error : scheme.tertiary,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_budgetTotal > 0)
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (_total / _budgetTotal).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: over ? scheme.error : scheme.primary,
                ),
              ),
            if (_byCategory.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'By category',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final entry in _byCategory.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          entry.key,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _total <= 0
                                ? 0
                                : (entry.value / _total).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: scheme.surfaceContainerHighest,
                            color: scheme.tertiary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Fmt.moneyShort(entry.value),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summaryColumn(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _filterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip(null, 'All categories'),
                for (final c in AppConstants.expenseCategories) _chip(c, c),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _planChip(null, 'All plans'),
                for (final p in _plans) _planChip(p.id, p.title),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String? value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _categoryFilter == value,
        onSelected: (_) => setState(
          () => _categoryFilter = value == _categoryFilter ? null : value,
        ),
      ),
    );
  }

  Widget _planChip(String? value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _planFilter == value,
        onSelected: (_) =>
            setState(() => _planFilter = value == _planFilter ? null : value),
      ),
    );
  }

  Widget _expenseTile(Expense e) {
    String? planTitle;
    for (final p in _plans) {
      if (p.id == e.planId) {
        planTitle = p.title;
        break;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
            child: Icon(_categoryIcon(e.category)),
          ),
          title: Text(
            e.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            [
              Fmt.date(e.date),
              e.category,
              if (e.paidBy != null && e.paidBy!.isNotEmpty)
                'paid by ${e.paidBy}',
              ?planTitle,
            ].join(' \u2022 '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Text(
            Fmt.money(e.amount),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          onTap: () => showExpenseEditor(context, expense: e),
          onLongPress: () => _deleteExpense(e),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    return switch (category) {
      'Transportation' => Icons.directions_bus_outlined,
      'Food' => Icons.restaurant_outlined,
      'Hotel' => Icons.hotel_outlined,
      'Activities' => Icons.attractions_outlined,
      'Shopping' => Icons.shopping_bag_outlined,
      'Tickets' => Icons.confirmation_number_outlined,
      _ => Icons.category_outlined,
    };
  }

  Future<void> _deleteExpense(Expense e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete expense?'),
        content: Text('"${e.description}" will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _expenseRepo.delete(e);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }
}
