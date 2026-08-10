import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/expense.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/plan_repository.dart';

Future<void> showExpenseEditor(
  BuildContext context, {
  Expense? expense,
  String? planId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => ExpenseEditorSheet(expense: expense, presetPlanId: planId),
  );
}

class ExpenseEditorSheet extends StatefulWidget {
  final Expense? expense;
  final String? presetPlanId;

  const ExpenseEditorSheet({super.key, this.expense, this.presetPlanId});

  @override
  State<ExpenseEditorSheet> createState() => _ExpenseEditorSheetState();
}

class _ExpenseEditorSheetState extends State<ExpenseEditorSheet> {
  final _repo = ExpenseRepository();
  final _planRepo = PlanRepository();
  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();
  final _amountController = TextEditingController();
  final _paidByController = TextEditingController();
  final _noteController = TextEditingController();

  String _category = AppConstants.expenseCategories.first;
  DateTime _date = DateTime.now();
  String? _receiptImage;
  String? _planId;
  List<Plan> _plans = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    if (e != null) {
      _descController.text = e.description;
      _amountController.text = e.amount.toStringAsFixed(2);
      _category = e.category;
      _date = e.date;
      _paidByController.text = e.paidBy ?? '';
      _noteController.text = e.note ?? '';
      _receiptImage = e.receiptImage;
      _planId = e.planId;
    } else {
      _planId = widget.presetPlanId;
    }
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    final plans = await _planRepo.getAll();
    if (mounted) {
      setState(() {
        _plans = plans;
      });
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    _paidByController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    final paths = await PhotoPickerService.instance.pickPhotos(multi: false);
    if (paths.isNotEmpty && mounted) {
      setState(() => _receiptImage = paths.first);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final expense =
          widget.expense ??
          Expense(
            id: const Uuid().v4(),
            description: '',
            amount: 0,
            category: _category,
            date: _date,
          );
      final updated = Expense(
        id: expense.id,
        description: _descController.text.trim(),
        amount: double.parse(_amountController.text),
        category: _category,
        date: _date,
        paidBy: _paidByController.text.trim().isEmpty
            ? null
            : _paidByController.text.trim(),
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        receiptImage: _receiptImage,
        planId: _planId,
      );
      if (widget.expense == null) {
        await _repo.insert(updated);
      } else {
        await _repo.update(updated);
      }
      if (!mounted) return;
      context.read<DataBus>().bump();
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the expense.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPad),
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.expense == null ? 'Add Expense' : 'Edit Expense',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _descController,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Hotel for 2 nights',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Describe the expense'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            prefixText: '${Fmt.currencySymbol} ',
                            hintText: '2000',
                          ),
                          validator: (v) {
                            final n = double.tryParse(v ?? '');
                            if (n == null || n <= 0) return 'Enter an amount';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(14),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                            ),
                            child: Text(Fmt.date(_date)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in AppConstants.expenseCategories)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _planId,
                    decoration: const InputDecoration(
                      labelText: 'Associated plan (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No plan'),
                      ),
                      for (final p in _plans)
                        DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(p.title),
                        ),
                    ],
                    onChanged: (v) => setState(() => _planId = v),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _paidByController,
                    decoration: const InputDecoration(
                      labelText: 'Paid by',
                      hintText: 'You or your partner',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickReceipt,
                          icon: const Icon(
                            Icons.receipt_long_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _receiptImage == null
                                ? 'Add receipt photo'
                                : 'Change receipt',
                          ),
                        ),
                      ),
                      if (_receiptImage != null) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => setState(() => _receiptImage = null),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(_receiptImage!),
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.image_not_supported),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      widget.expense == null ? 'Save Expense' : 'Save Changes',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
