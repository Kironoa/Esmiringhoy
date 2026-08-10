import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/data_bus.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/memory.dart';
import '../../data/repositories/memory_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'memory_detail_screen.dart';

class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key});

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  final _memoryRepo = MemoryRepository();
  List<Memory> _memories = [];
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
      final memories = await _memoryRepo.getAll();
      if (mounted) {
        setState(() {
          _memories = memories;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load memories.';
        });
      }
    }
  }

  Future<void> _delete(Memory m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete memory?'),
        content: Text('"${m.title}" will be removed.'),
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
    if (ok != true) return;
    await _memoryRepo.delete(m);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memories')),
      body: _loading
          ? const AppLoadingState()
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : _memories.isEmpty
          ? const AppEmptyState(
              icon: Icons.favorite_outline,
              title: 'No memories yet',
              subtitle:
                  'Complete a plan and turn it into a memory to keep forever.',
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
              itemCount: _memories.length,
              itemBuilder: (context, i) => _memoryCard(_memories[i]),
            ),
    );
  }

  Widget _memoryCard(Memory m) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MemoryDetailScreen(memoryId: m.id)),
      ),
      onLongPress: () => _delete(m),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: m.coverPhoto == null
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.primaryContainer.withValues(alpha: 0.7),
                    const Color(0xFFD64550).withValues(alpha: 0.5),
                  ],
                )
              : null,
          color: m.coverPhoto == null ? null : scheme.surfaceContainerHighest,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: m.coverPhoto == null
                  ? const Center(
                      child: Icon(
                        Icons.favorite,
                        size: 42,
                        color: Colors.white,
                      ),
                    )
                  : SizedBox.expand(
                      child: Image.file(
                        File(m.coverPhoto!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(Icons.favorite),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 13,
                        color: Color(0xFFD64550),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          Fmt.date(m.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
