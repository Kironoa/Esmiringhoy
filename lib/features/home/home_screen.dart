import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/enums.dart';
import '../../data/models/photo.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/audio_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../data/repositories/memory_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import '../audio/audio_screen.dart';
import '../expenses/expense_editor.dart';
import '../notes/note_edit_screen.dart';
import '../plans/plan_detail_screen.dart';
import '../plans/plan_edit_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeStats {
  final Plan? nextPlan;
  final List<Plan> upcoming;
  final int totalPlans;
  final double estimatedBudget;
  final double actualExpenses;
  final int memories;
  final int photos;
  final int notes;
  final int audio;
  final List<dynamic> recentNotes;
  final List<Plan> recentCompleted;

  const _HomeStats({
    this.nextPlan,
    this.upcoming = const [],
    this.totalPlans = 0,
    this.estimatedBudget = 0,
    this.actualExpenses = 0,
    this.memories = 0,
    this.photos = 0,
    this.notes = 0,
    this.audio = 0,
    this.recentNotes = const [],
    this.recentCompleted = const [],
  });
}

class _HomeScreenState extends State<HomeScreen> {
  final _planRepo = PlanRepository();
  final _expenseRepo = ExpenseRepository();
  final _noteRepo = NoteRepository();
  final _galleryRepo = GalleryRepository();
  final _audioRepo = AudioRepository();
  final _memoryRepo = MemoryRepository();

  _HomeStats? _stats;
  bool _loading = true;
  String? _error;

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
      final plans = await _planRepo.getAll();
      final upcoming = await _planRepo.getUpcoming();
      final recentCompleted =
          plans.where((p) => p.status == PlanStatus.completed).toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final results = await Future.wait([
        _expenseRepo.total(),
        _memoryRepo.count(),
        _galleryRepo.photoCount(),
        _noteRepo.count(),
        _audioRepo.count(),
        _noteRepo.getAll(),
      ]);
      final stats = _HomeStats(
        nextPlan: upcoming.isNotEmpty ? upcoming.first : null,
        upcoming: upcoming.take(5).toList(),
        totalPlans: plans.length,
        estimatedBudget: plans.fold(0.0, (sum, p) => sum + p.estimatedBudget),
        actualExpenses: results[0] as double,
        memories: results[1] as int,
        photos: results[2] as int,
        notes: results[3] as int,
        audio: results[4] as int,
        recentNotes: (results[5] as List).take(3).toList(),
        recentCompleted: recentCompleted.take(2).toList(),
      );
      if (mounted) {
        setState(() {
          _stats = stats;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load your plans.';
          _loading = false;
        });
      }
    }
  }

  void _quickAction(BuildContext context, QuickAction action) {
    switch (action) {
      case QuickAction.newPlan:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PlanEditScreen()));
      case QuickAction.addExpense:
        showExpenseEditor(context);
      case QuickAction.newNote:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const NoteEditScreen()));
      case QuickAction.addPhoto:
        _addPhoto();
      case QuickAction.recordAudio:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AudioScreen(openRecorder: true),
          ),
        );
    }
  }

  Future<void> _addPhoto() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    if (paths.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No photos were added.')));
      }
      return;
    }
    var added = 0;
    for (final path in paths) {
      await _galleryRepo.addPhoto(_photo(path));
      added++;
    }
    if (!mounted) return;
    context.read<DataBus>().bump();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added == 1
              ? 'Photo saved to your gallery.'
              : '$added photos saved to your gallery.',
        ),
      ),
    );
  }

  Photo _photo(String path) => Photo(
    id: _id('photo'),
    path: path,
    takenAt: DateTime.now(),
    createdAt: DateTime.now(),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Our Plans'),
            Text(
              AppConstants.tagline,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => Navigator.of(context).pushNamed('/search'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const AppLoadingState()
            : _error != null
            ? AppErrorState(message: _error!, onRetry: _load)
            : _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final stats = _stats!;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (stats.nextPlan != null) _nextPlanCard(context, stats.nextPlan!),
        _quickActions(context),
        const SectionHeader(title: 'Your space'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              StatCard(
                icon: Icons.calendar_month,
                label: 'Total plans',
                value: '${stats.totalPlans}',
              ),
              StatCard(
                icon: Icons.savings_outlined,
                label: 'Estimated budget',
                value: Fmt.moneyShort(stats.estimatedBudget),
                color: scheme.tertiary,
              ),
              StatCard(
                icon: Icons.receipt_long,
                label: 'Actual expenses',
                value: Fmt.moneyShort(stats.actualExpenses),
                color: scheme.error,
              ),
              StatCard(
                icon: Icons.favorite,
                label: 'Memories',
                value: '${stats.memories}',
                color: const Color(0xFFD64550),
              ),
              StatCard(
                icon: Icons.photo_library_outlined,
                label: 'Photos',
                value: '${stats.photos}',
              ),
              StatCard(
                icon: Icons.sticky_note_2_outlined,
                label: 'Notes',
                value: '${stats.notes}',
              ),
              StatCard(
                icon: Icons.mic_outlined,
                label: 'Voice messages',
                value: '${stats.audio}',
              ),
            ],
          ),
        ),
        if (stats.upcoming.length > 1) ...[
          const SectionHeader(
            title: 'Upcoming plans',
            actionLabel: 'View all',
            onAction: null,
          ),
          ..._upcomingList(context, stats.upcoming.skip(1).toList()),
        ],
        if (stats.recentNotes.isNotEmpty) ...[
          const SectionHeader(title: 'Recent notes'),
          ...stats.recentNotes.map((n) => _noteTile(context, n)),
        ],
        if (stats.recentCompleted.isNotEmpty) ...[
          const SectionHeader(
            title: 'Recent memories in the making',
            actionLabel: 'Open plans',
            onAction: null,
          ),
          ...stats.recentCompleted.map((p) => _completedTile(context, p)),
        ],
      ],
    );
  }

  Widget _nextPlanCard(BuildContext context, Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    final remaining = plan.estimatedBudget;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _openPlan(context, plan.id),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: 0.85),
                        const Color(0xFFD64550).withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NEXT PLAN',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        plan.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month,
                            size: 15,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            Fmt.dateRange(plan.startDate, plan.endDate),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      if (plan.location != null &&
                          plan.location!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 15,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              plan.location!,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          Fmt.countdown(plan.startDate),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (plan.estimatedBudget > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Budget: ${Fmt.money(remaining)}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    final actions = const [
      (QuickAction.newPlan, Icons.add_circle_outline, 'New Plan'),
      (QuickAction.addExpense, Icons.receipt_outlined, 'Expense'),
      (QuickAction.newNote, Icons.edit_note, 'Note'),
      (QuickAction.addPhoto, Icons.add_a_photo_outlined, 'Photo'),
      (QuickAction.recordAudio, Icons.mic_none, 'Voice'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        children: [
          for (final (action, icon, label) in actions)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _quickAction(context, action),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          icon,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(label, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _upcomingList(BuildContext context, List<Plan> plans) {
    return [
      for (final plan in plans)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: _planRow(context, plan),
        ),
    ];
  }

  Widget _planRow(BuildContext context, Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        onTap: () => _openPlan(context, plan.id),
        leading: plan.coverImage == null
            ? CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.airplane_ticket_outlined,
                  color: scheme.primary,
                ),
              )
            : CircleAvatar(backgroundImage: FileImage(File(plan.coverImage!))),
        title: Text(
          plan.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${Fmt.dateShort(plan.startDate)} \u2022 ${plan.location ?? 'No location'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          Fmt.countdown(plan.startDate),
          style: TextStyle(
            fontSize: 12,
            color: scheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _noteTile(BuildContext context, dynamic note) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.sticky_note_2_outlined),
          title: Text(
            note.title.isEmpty ? 'Untitled note' : note.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            note.content,
            maxLines: 1,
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
            MaterialPageRoute(builder: (_) => NoteEditScreen(noteId: note.id)),
          ),
        ),
      ),
    );
  }

  Widget _completedTile(BuildContext context, Plan plan) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Card(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.favorite)),
          title: Text(
            plan.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('Completed ${Fmt.date(plan.updatedAt)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openPlan(context, plan.id),
        ),
      ),
    );
  }

  void _openPlan(BuildContext context, String planId) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PlanDetailScreen(planId: planId)));
  }
}

enum QuickAction { newPlan, addExpense, newNote, addPhoto, recordAudio }

String _id(String prefix) =>
    '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
