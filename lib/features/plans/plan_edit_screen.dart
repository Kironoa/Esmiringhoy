import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/data_bus.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/enums.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/common_widgets.dart';

class PlanEditScreen extends StatefulWidget {
  final String? planId;

  const PlanEditScreen({super.key, this.planId});

  @override
  State<PlanEditScreen> createState() => _PlanEditScreenState();
}

class _PlanEditScreenState extends State<PlanEditScreen> {
  final _repo = PlanRepository();
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _descController = TextEditingController();
  final _budgetController = TextEditingController();

  DateTime _startDate = DateTime.now().add(const Duration(days: 14));
  DateTime? _endDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  String? _coverImage;
  PlanStatus _status = PlanStatus.planned;
  bool _loading = true;
  bool _saving = false;
  Plan? _existing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.planId == null) {
      setState(() => _loading = false);
      return;
    }
    final plan = await _repo.getById(widget.planId!);
    if (plan == null || !mounted) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    _existing = plan;
    _titleController.text = plan.title;
    _locationController.text = plan.location ?? '';
    _descController.text = plan.description ?? '';
    _budgetController.text = plan.estimatedBudget == 0
        ? ''
        : plan.estimatedBudget.toStringAsFixed(2);
    _startDate = plan.startDate;
    _endDate = plan.endDate;
    _startTime = plan.startTime == null ? null : _parseTime(plan.startTime!);
    _endTime = plan.endTime == null ? null : _parseTime(plan.endTime!);
    _coverImage = plan.coverImage;
    _status = plan.status;
    setState(() => _loading = false);
  }

  TimeOfDay? _parseTime(String t) {
    final parts = t.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final path = await PhotoPickerService.instance.pickPhotos(multi: false);
    if (path.isNotEmpty && mounted) {
      setState(() => _coverImage = path.first);
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) _endDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart
          ? (_startTime ?? const TimeOfDay(hour: 8, minute: 0))
          : (_endTime ?? const TimeOfDay(hour: 18, minute: 0)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final plan =
          _existing ??
          Plan(
            id: const Uuid().v4(),
            title: '',
            startDate: _startDate,
            createdAt: now,
            updatedAt: now,
          );
      final updated = plan.copyWith(
        title: _titleController.text.trim(),
        coverImage: _coverImage,
        startDate: _startDate,
        endDate: _endDate,
        startTime: _startTime == null ? null : _timeString(_startTime!),
        endTime: _endTime == null ? null : _timeString(_endTime!),
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        description: _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        estimatedBudget: double.tryParse(_budgetController.text) ?? 0,
        status: _status,
        updatedAt: now,
      );
      if (_existing == null) {
        await _repo.insert(updated);
      } else {
        await _repo.update(updated);
      }
      await NotificationService.instance.cancelPlanReminder(updated.id);
      await NotificationService.instance.schedulePlanReminder(
        planId: updated.id,
        title: updated.title,
        startDate: updated.startDate,
        location: updated.location ?? '',
      );
      if (!mounted) return;
      context.read<DataBus>().bump();
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the plan.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _timeString(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Plan')),
        body: const AppLoadingState(),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'New Plan' : 'Edit Plan'),
        actions: [
          if (_existing != null)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'delete') _confirmDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'delete', child: Text('Delete plan')),
              ],
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
          children: [
            GestureDetector(
              onTap: _pickCover,
              child: CoverImage(
                path: _coverImage,
                width: double.infinity,
                height: 170,
                radius: 20,
                fallbackIcon: const Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 42,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _pickCover,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _coverImage == null ? 'Add cover photo' : 'Change cover photo',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Cebu Trip \u2764',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Give your plan a title'
                  : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dateField(
                    context,
                    'Start date',
                    Fmt.date(_startDate),
                    () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateField(
                    context,
                    'End date',
                    _endDate == null ? 'Same day' : Fmt.date(_endDate!),
                    () => _pickDate(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dateField(
                    context,
                    'Start time',
                    _startTime == null
                        ? 'Optional'
                        : _startTime!.format(context),
                    () => _pickTime(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateField(
                    context,
                    'End time',
                    _endTime == null ? 'Optional' : _endTime!.format(context),
                    () => _pickTime(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Location',
                hintText: 'Cebu City',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'Visit museums, try restaurants, watch a movie\u2026',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _budgetController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Estimated budget',
                prefixIcon: Icon(Icons.savings_outlined),
                hintText: '15000',
              ),
            ),
            const SizedBox(height: 16),
            Text('Status', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: PlanStatus.values.map((s) {
                return ChoiceChip(
                  label: Text(s.label),
                  selected: _status == s,
                  onSelected: (_) => setState(() => _status = s),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_existing == null ? 'Create Plan' : 'Save Changes'),
          ),
        ),
      ),
    );
  }

  Widget _dateField(
    BuildContext context,
    String label,
    String value,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(
          value,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete plan?'),
        content: Text(
          '"${_existing!.title}" and everything attached to it will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await NotificationService.instance.cancelPlanReminder(_existing!.id);
      await _repo.delete(_existing!.id);
      if (!mounted) return;
      context.read<DataBus>().bump();
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the plan.')),
        );
      }
    }
  }
}
