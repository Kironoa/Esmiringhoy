import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/audio_recorder_service.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/permission_service.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/audio_recording.dart';
import '../../data/models/enums.dart';
import '../../data/models/expense.dart';
import '../../data/models/note.dart';
import '../../data/models/photo.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/audio_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../data/repositories/memory_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/audio_tile.dart';
import '../../shared/widgets/common_widgets.dart';
import '../expenses/expense_editor.dart';
import '../gallery/photo_view_screen.dart';
import '../memories/memory_detail_screen.dart';
import '../notes/note_edit_screen.dart';
import 'plan_edit_screen.dart';

class PlanDetailScreen extends StatefulWidget {
  final String planId;

  const PlanDetailScreen({super.key, required this.planId});

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  final _planRepo = PlanRepository();
  final _expenseRepo = ExpenseRepository();
  final _noteRepo = NoteRepository();
  final _galleryRepo = GalleryRepository();
  final _audioRepo = AudioRepository();
  final _memoryRepo = MemoryRepository();

  Plan? _plan;
  List<ChecklistItem> _checklist = [];
  List<ScheduleItem> _timeline = [];
  List<Expense> _expenses = [];
  List<Note> _notes = [];
  List<Photo> _photos = [];
  List<dynamic> _recordings = [];
  double _spent = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  Future<void> _load() async {
    try {
      final plan = await _planRepo.getById(widget.planId);
      if (plan == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'This plan no longer exists.';
          });
        }
        return;
      }
      final results = await Future.wait([
        _planRepo.checklistItems(plan.id),
        _planRepo.scheduleItems(plan.id),
        _expenseRepo.getAll(planId: plan.id),
        _noteRepo.forPlan(plan.id),
        _galleryRepo.photosForPlan(plan.id),
        _audioRepo.forPlan(plan.id),
        _expenseRepo.totalForPlan(plan.id),
      ]);
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _checklist = results[0] as List<ChecklistItem>;
        _timeline = results[1] as List<ScheduleItem>;
        _expenses = results[2] as List<Expense>;
        _notes = results[3] as List<Note>;
        _photos = results[4] as List<Photo>;
        _recordings = results[5] as List<dynamic>;
        _spent = results[6] as double;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load this plan.';
        });
      }
    }
  }

  Future<void> _reload() => _load();

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(), body: const AppLoadingState());
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: AppErrorState(message: _error!, onRetry: _load),
      );
    }
    final plan = _plan!;
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [_buildMenu(plan)],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
          children: [
            _header(plan),
            _budgetCard(plan),
            _checklistSection(),
            _timelineSection(),
            _notesSection(),
            _expensesSection(plan),
            _photosSection(),
            _recordingsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildMenu(Plan plan) {
    return PopupMenuButton<String>(
      onSelected: (v) => _menuAction(plan, v),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('Edit plan')),
        const PopupMenuItem(
          value: 'complete',
          child: Text('Mark as completed'),
        ),
        const PopupMenuItem(value: 'ongoing', child: Text('Mark as ongoing')),
        const PopupMenuItem(
          value: 'archive',
          child: Text('Archive or unarchive'),
        ),
        const PopupMenuItem(value: 'delete', child: Text('Delete plan')),
      ],
    );
  }

  Future<void> _menuAction(Plan plan, String v) async {
    switch (v) {
      case 'edit':
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PlanEditScreen(planId: plan.id)),
        );
        await _reload();
        break;
      case 'complete':
        await _setStatus(plan, PlanStatus.completed);
        break;
      case 'ongoing':
        await _setStatus(plan, PlanStatus.ongoing);
        break;
      case 'archive':
        await _planRepo.setArchived(plan.id, !plan.isArchived);
        if (!mounted) return;
        context.read<DataBus>().bump();
        await _reload();
        break;
      case 'delete':
        await _confirmDelete(plan);
        break;
    }
  }

  Future<void> _setStatus(Plan plan, PlanStatus status) async {
    final updated = plan.copyWith(status: status, updatedAt: DateTime.now());
    await _planRepo.update(updated);
    if (status != PlanStatus.completed) {
      await NotificationService.instance.cancelPlanReminder(plan.id);
      await NotificationService.instance.schedulePlanReminder(
        planId: plan.id,
        title: plan.title,
        startDate: plan.startDate,
        location: plan.location ?? '',
      );
    } else {
      await NotificationService.instance.cancelPlanReminder(plan.id);
    }
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _reload();
    if (status == PlanStatus.completed) {
      _offerMemory(plan);
    }
  }

  void _offerMemory(Plan plan) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.favorite, color: Color(0xFFD64550)),
        title: const Text('Turn this into a Memory?'),
        content: Text(
          '"${plan.title}" was a beautiful experience. Save it as a memory to keep forever.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _convertToMemory(plan);
            },
            child: const Text('Make it a Memory'),
          ),
        ],
      ),
    );
  }

  Future<void> _convertToMemory(Plan plan) async {
    try {
      final memory = await _memoryRepo.fromPlan(
        planId: plan.id,
        title: plan.title,
        date: plan.startDate,
        description: plan.description ?? '',
        location: plan.location,
        coverPhoto: plan.coverImage,
      );
      if (!mounted) return;
      context.read<DataBus>().bump();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Memory created \u2764')));
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MemoryDetailScreen(memoryId: memory.id),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not create the memory.')),
        );
      }
    }
  }

  Future<void> _confirmDelete(Plan plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete plan?'),
        content: Text(
          '"${plan.title}" and all attached photos, notes, expenses and recordings will be removed.',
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
    await NotificationService.instance.cancelPlanReminder(plan.id);
    await _planRepo.delete(plan.id);
    if (!mounted) return;
    context.read<DataBus>().bump();
    Navigator.of(context).pop();
  }

  Widget _header(Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plan.coverImage != null)
          CoverImage(
            path: plan.coverImage,
            width: double.infinity,
            height: 170,
            radius: 20,
          )
        else
          const SizedBox(height: 4),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                plan.title,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _badge(context, plan.status),
          ],
        ),
        const SizedBox(height: 10),
        _metaRow(
          Icons.calendar_month_outlined,
          Fmt.dateRange(plan.startDate, plan.endDate),
        ),
        if (plan.location != null && plan.location!.isNotEmpty)
          _metaRow(Icons.place_outlined, plan.location!),
        if (plan.startTime != null && plan.endTime != null)
          _metaRow(
            Icons.schedule,
            '${Fmt.timeOfDay(plan.startTime)} \u2013 ${Fmt.timeOfDay(plan.endTime)}',
          ),
        if (plan.description != null && plan.description!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            plan.description!,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context, PlanStatus status) {
    final (bg, fg) = switch (status) {
      PlanStatus.planned => (
        Colors.blue.withValues(alpha: 0.12),
        Colors.blue.shade700,
      ),
      PlanStatus.ongoing => (
        Colors.green.withValues(alpha: 0.12),
        Colors.green.shade700,
      ),
      PlanStatus.completed => (
        const Color(0xFFD64550).withValues(alpha: 0.12),
        const Color(0xFFD64550),
      ),
      PlanStatus.cancelled => (
        Colors.grey.withValues(alpha: 0.15),
        Colors.grey.shade700,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _budgetCard(Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    final remaining = plan.estimatedBudget - _spent;
    final pct = plan.estimatedBudget > 0
        ? (_spent / plan.estimatedBudget).clamp(0.0, 1.0)
        : 0.0;
    final over = remaining < 0;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.savings_outlined, size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'Budget',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${Fmt.money(_spent)} of ${Fmt.money(plan.estimatedBudget)}',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: pct.toDouble(),
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: over ? scheme.error : scheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                over
                    ? 'Over budget by ${Fmt.money(-remaining)}'
                    : remaining <= 0
                    ? 'Budget fully used'
                    : 'Remaining: ${Fmt.money(remaining)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: over ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required Widget child,
    VoidCallback? onAdd,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onAdd != null)
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _checklistSection() {
    return _section(
      title: 'Checklist',
      icon: Icons.checklist,
      onAdd: () => _addChecklistItem(),
      child: _checklist.isEmpty
          ? const SizedBox.shrink()
          : Card(
              child: Column(
                children: [
                  for (final item in _checklist)
                    CheckboxListTile(
                      value: item.isDone,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (_) => _toggleChecklist(item),
                      title: Text(
                        item.text,
                        style: TextStyle(
                          fontSize: 14,
                          decoration: item.isDone
                              ? TextDecoration.lineThrough
                              : null,
                          color: item.isDone
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : null,
                        ),
                      ),
                      secondary: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () => _deleteChecklist(item),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Future<void> _addChecklistItem() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add checklist item'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Book hotel, buy tickets\u2026',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty || !mounted) return;
    await _planRepo.insertChecklistItem(
      ChecklistItem(
        id: _uid(),
        planId: _plan!.id,
        text: text,
        isDone: false,
        sortOrder: _checklist.length,
      ),
    );
    await _reload();
  }

  Future<void> _toggleChecklist(ChecklistItem item) async {
    await _planRepo.updateChecklistItem(item.copyWithDone(!item.isDone));
    await _reload();
  }

  Future<void> _deleteChecklist(ChecklistItem item) async {
    await _planRepo.deleteChecklistItem(item.id);
    await _reload();
  }

  Widget _timelineSection() {
    return _section(
      title: 'Timeline',
      icon: Icons.schedule,
      onAdd: () => _addTimelineItem(),
      child: _timeline.isEmpty
          ? const SizedBox.shrink()
          : Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < _timeline.length; i++)
                      _timelineRow(
                        _timeline[i],
                        isLast: i == _timeline.length - 1,
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _timelineRow(ScheduleItem item, {required bool isLast}) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 14, top: 12),
          child: Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 34,
                  color: scheme.surfaceContainerHighest,
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 12, right: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.time != null && item.time!.isNotEmpty)
                        Text(
                          Fmt.timeOfDay(item.time),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      Text(item.title, style: const TextStyle(fontSize: 14)),
                      if (item.description != null &&
                          item.description!.isNotEmpty)
                        Text(
                          item.description!,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    await _planRepo.deleteScheduleItem(item.id);
                    await _reload();
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _addTimelineItem() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    TimeOfDay? time;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add timeline activity'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Activity',
                  hintText: 'Lunch',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descController,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: ctx,
                          initialTime:
                              time ?? const TimeOfDay(hour: 12, minute: 0),
                        );
                        if (picked != null) {
                          setDialogState(() => time = picked);
                        }
                      },
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text(
                        time == null ? 'Set time' : time!.format(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final title = titleController.text.trim();
    if (title.isEmpty) return;
    await _planRepo.insertScheduleItem(
      ScheduleItem(
        id: _uid(),
        planId: _plan!.id,
        time: time == null
            ? null
            : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}',
        title: title,
        description: descController.text.trim(),
        sortOrder: _timeline.length,
      ),
    );
    await _reload();
  }

  Widget _notesSection() {
    return _section(
      title: 'Notes',
      icon: Icons.sticky_note_2_outlined,
      onAdd: () => _addNote(),
      child: _notes.isEmpty
          ? const Text('No notes yet. Tap Add to write something.')
          : Column(
              children: [
                for (final note in _notes)
                  Card(
                    child: ListTile(
                      title: Text(
                        note.title.isEmpty ? 'Untitled note' : note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        note.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        Fmt.dateShort(note.updatedAt),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => NoteEditScreen(noteId: note.id),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _addNote() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NoteEditScreen(planId: _plan!.id)),
    );
    await _reload();
  }

  Widget _expensesSection(Plan plan) {
    return _section(
      title: 'Expenses',
      icon: Icons.receipt_long_outlined,
      onAdd: () => _addExpense(),
      child: _expenses.isEmpty
          ? const Text('No expenses yet for this plan.')
          : Card(
              child: Column(
                children: [
                  for (final e in _expenses.take(5))
                    ListTile(
                      dense: true,
                      title: Text(
                        e.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(e.category),
                      trailing: Text(
                        Fmt.money(e.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onTap: () => showExpenseEditor(
                        context,
                        expense: e,
                        planId: plan.id,
                      ),
                    ),
                  if (_expenses.length > 5)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        '+${_expenses.length - 5} more in Expenses tab',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Future<void> _addExpense() async {
    await showExpenseEditor(context, planId: _plan!.id);
    await _reload();
  }

  Widget _photosSection() {
    return _section(
      title: 'Photos',
      icon: Icons.photo_library_outlined,
      onAdd: () => _addPhotos(),
      child: _photos.isEmpty
          ? const Text('No photos yet. Capture the moments.')
          : _photoGrid(_photos),
    );
  }

  Future<void> _addPhotos() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    var added = 0;
    for (final path in paths) {
      await _galleryRepo.addPhoto(
        Photo(
          id: _uid(),
          path: path,
          planId: _plan!.id,
          takenAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );
      added++;
    }
    if (added > 0) {
      if (!mounted) return;
      context.read<DataBus>().bump();
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$added photo${added == 1 ? '' : 's'} added')),
        );
      }
    }
  }

  Widget _photoGrid(List<Photo> photos) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final photo = photos[i];
        return GestureDetector(
          onTap: () => _openPhotoViewer(i),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              File(photo.path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        );
      },
    );
  }

  void _openPhotoViewer(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhotoViewerScreen(
          photos: _photos.map((p) => p.path).toList(),
          initialIndex: index,
        ),
      ),
    );
  }

  Widget _recordingsSection() {
    return _section(
      title: 'Voice messages',
      icon: Icons.mic_outlined,
      onAdd: () => _addRecording(),
      child: _recordings.isEmpty
          ? const Text('No voice messages yet. Leave one for each other.')
          : Column(
              children: [
                for (final r in _recordings.cast<AudioRecording>())
                  AudioTile(
                    id: r.id,
                    title: r.title,
                    filePath: r.path,
                    duration: Duration(milliseconds: r.durationMs),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () async {
                        await _audioRepo.delete(r);
                        await _reload();
                      },
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _addRecording() async {
    final ok = await PermissionService.instance.microphone();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is needed to record.'),
          ),
        );
      }
      return;
    }
    final started = await AudioRecorderService.instance.start();
    if (!started) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start recording.')),
        );
      }
      return;
    }
    final session = await _showRecorderSheet();
    if (session == null || !mounted) return;
    final recording = AudioRecording(
      id: _uid(),
      title: 'Voice message ${Fmt.dateShort(DateTime.now())}',
      path: session.path,
      durationMs: session.duration.inMilliseconds,
      planId: _plan!.id,
      createdAt: DateTime.now(),
    );
    await _audioRepo.insert(recording);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _reload();
  }

  Future<RecordingSession?> _showRecorderSheet() async {
    return showModalBottomSheet<RecordingSession>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => _RecordingOverlay(
        onStop: () async {
          final session = await AudioRecorderService.instance.stop();
          if (ctx.mounted) {
            Navigator.pop(ctx, session);
          }
        },
      ),
    );
  }
}

class _RecordingOverlay extends StatefulWidget {
  final Future<void> Function() onStop;

  const _RecordingOverlay({required this.onStop});

  @override
  State<_RecordingOverlay> createState() => _RecordingOverlayState();
}

class _RecordingOverlayState extends State<_RecordingOverlay> {
  late final Stopwatch _stopwatch;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _stopwatch = Stopwatch()..start();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mic, size: 42, color: Color(0xFFD64550)),
            const SizedBox(height: 12),
            const Text(
              'Recording\u2026',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 6),
            Text(Fmt.duration(_stopwatch.elapsed)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: widget.onStop,
              icon: const Icon(Icons.stop),
              label: const Text('Stop and save'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _uid() =>
    '${DateTime.now().microsecondsSinceEpoch}_${DateTime.now().millisecond}';
