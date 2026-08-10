import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/data_bus.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/enums.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'plan_detail_screen.dart';
import 'plan_edit_screen.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen>
    with SingleTickerProviderStateMixin {
  final _repo = PlanRepository();
  late final TabController _tabController;
  List<Plan> _plans = [];
  bool _loading = true;
  String? _error;
  String _query = '';

  late final DataBus _bus;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _bus = context.read<DataBus>();
    _bus.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _bus.removeListener(_load);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final plans = await _repo.getAll(includeArchived: true);
      plans.sort((a, b) => b.startDate.compareTo(a.startDate));
      if (mounted) {
        setState(() {
          _plans = plans;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load plans.';
        });
      }
    }
  }

  List<Plan> get _upcoming => _plans
      .where(
        (p) =>
            (p.status == PlanStatus.planned ||
                p.status == PlanStatus.ongoing) &&
            !p.isArchived,
      )
      .toList();

  List<Plan> get _past => _plans
      .where(
        (p) =>
            p.status == PlanStatus.completed ||
            p.status == PlanStatus.cancelled ||
            p.isArchived,
      )
      .toList();

  List<Plan> _filter(List<Plan> list) {
    if (_query.isEmpty) return list;
    final q = _query.toLowerCase();
    return list.where((p) {
      return p.title.toLowerCase().contains(q) ||
          (p.location?.toLowerCase().contains(q) ?? false) ||
          (p.description?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plans'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Upcoming'),
            Tab(text: 'Past'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search plans',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _query = ''),
                      ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const AppLoadingState()
                : _error != null
                ? AppErrorState(message: _error!, onRetry: _load)
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildList(
                        _filter(_upcoming),
                        emptyTitle: 'No upcoming plans yet',
                        emptyIcon: Icons.calendar_month_outlined,
                      ),
                      _buildList(
                        _filter(_past),
                        emptyTitle: 'No past plans yet',
                        emptyIcon: Icons.history,
                      ),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_plans',
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PlanEditScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New Plan'),
      ),
    );
  }

  Widget _buildList(
    List<Plan> plans, {
    required String emptyTitle,
    required IconData emptyIcon,
  }) {
    if (plans.isEmpty) {
      return AppEmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: 'Start dreaming together.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      itemCount: plans.length,
      itemBuilder: (context, i) => _planCard(context, plans[i]),
    );
  }

  Widget _planCard(BuildContext context, Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PlanDetailScreen(planId: plan.id)),
        ),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 110,
                child: plan.coverImage == null
                    ? Container(
                        color: scheme.primaryContainer.withValues(alpha: 0.5),
                        child: Icon(
                          Icons.luggage_outlined,
                          color: scheme.primary,
                          size: 34,
                        ),
                      )
                    : Image.file(File(plan.coverImage!), fit: BoxFit.cover),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              plan.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _StatusBadge(status: plan.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _infoRow(
                        Icons.calendar_month_outlined,
                        Fmt.dateRange(plan.startDate, plan.endDate),
                      ),
                      if (plan.location != null && plan.location!.isNotEmpty)
                        _infoRow(Icons.place_outlined, plan.location!),
                      if (plan.estimatedBudget > 0)
                        _infoRow(
                          Icons.savings_outlined,
                          Fmt.money(plan.estimatedBudget),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Icon(
            icon,
            size: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final PlanStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
