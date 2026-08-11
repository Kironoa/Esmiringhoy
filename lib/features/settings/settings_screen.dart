import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/file_storage.dart';
import '../../core/services/settings_controller.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/common_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double? _storageUsed;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStorageInfo();
  }

  Future<void> _loadStorageInfo() async {
    try {
      final dir = await FileStorage.instance.dir('backups');
      final root = dir.parent;
      double total = 0;
      await for (final entity in root.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      if (mounted) setState(() => _storageUsed = total);
    } catch (_) {}
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final path = await BackupService.instance.exportBackup();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup saved. \n$path'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not create the backup.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final backups = await BackupService.instance.listBackups();
    if (backups.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No backups found. Export one first.')),
        );
      }
      return;
    }
    if (!mounted) return;
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choose a backup to restore'),
        children: [
          for (final b in backups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, b.parent.path),
              child: Text(_backupLabel(b)),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
          'All current plans, expenses, notes, photos and recordings will be replaced with the backup contents.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await BackupService.instance.importBackup(chosen);
      if (!mounted) return;
      context.read<DataBus>().bump();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Backup restored.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not restore the backup.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _backupLabel(File f) {
    try {
      final name = f.parent.path.split(Platform.pathSeparator).last;
      return name.replaceAll('_', ' ').replaceAll('T', ' ');
    } catch (_) {
      return f.path;
    }
  }

  Future<void> _clearCache() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear cache?'),
        content: const Text(
          'This removes temporary files but keeps your data and media safe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final dir = await FileStorage.instance.dir('cache');
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      await dir.create(recursive: true);
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Cache cleared.')));
    }
    await _loadStorageInfo();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Card(
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/images/logo.jpg',
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
              title: Text(
                settings.profileName.isEmpty
                    ? 'Our Plans'
                    : settings.profileName,
              ),
              subtitle: const Text('Private space for two'),
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit your name',
                onPressed: () => _editProfileName(settings),
              ),
            ),
          ),
          const SectionHeader(title: 'Appearance'),
          Card(
            child: RadioGroup<ThemeMode>(
              groupValue: settings.themeMode,
              onChanged: (v) => settings.setThemeMode(v!),
              child: const Column(
                children: [
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.light,
                    title: Text('Light theme'),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.dark,
                    title: Text('Dark theme'),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.system,
                    title: Text('System default'),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Money'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.currency_exchange),
              title: const Text('Currency symbol'),
              subtitle: Text('Currently ${settings.currencySymbol}'),
              trailing: DropdownMenu<String>(
                initialSelection: settings.currencySymbol,
                onSelected: (v) {
                  if (v != null) {
                    Fmt.currencySymbol = v;
                    settings.setCurrencySymbol(v);
                  }
                },
                dropdownMenuEntries: const [
                  DropdownMenuEntry(value: '\u20b1', label: 'Peso (\u20b1)'),
                  DropdownMenuEntry(value: '\$', label: 'Dollar (\$)'),
                  DropdownMenuEntry(value: '\u20ac', label: 'Euro (\u20ac)'),
                  DropdownMenuEntry(value: '\u00a3', label: 'Pound (\u00a3)'),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Notifications'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Plan reminders'),
                  subtitle: const Text('Get notified before upcoming plans'),
                  value: settings.notificationsEnabled,
                  onChanged: (v) async {
                    final bus = context.read<DataBus>();
                    await settings.setNotificationsEnabled(v);
                    if (v) {
                      bus.bump();
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Remind me'),
                  subtitle: Text(
                    '${settings.reminderHours} hours before a plan starts',
                  ),
                  trailing: DropdownMenu<int>(
                    initialSelection: settings.reminderHours,
                    onSelected: (v) {
                      if (v != null) settings.setReminderHours(v);
                    },
                    dropdownMenuEntries: const [
                      DropdownMenuEntry(value: 2, label: '2 hours'),
                      DropdownMenuEntry(value: 6, label: '6 hours'),
                      DropdownMenuEntry(value: 12, label: '12 hours'),
                      DropdownMenuEntry(value: 24, label: '1 day'),
                      DropdownMenuEntry(value: 48, label: '2 days'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'Backup'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Export backup'),
                  subtitle: const Text(
                    'Saves plans, notes, expenses, photos and recordings to a folder',
                  ),
                  onTap: _busy ? null : _export,
                ),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore backup'),
                  subtitle: const Text('Replace current data with a backup'),
                  onTap: _busy ? null : _import,
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Clear cache'),
                  subtitle: const Text('Remove temporary files'),
                  onTap: _busy ? null : _clearCache,
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'Storage'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: const Text('App storage used'),
              subtitle: Text(
                _storageUsed == null
                    ? 'Calculating\u2026'
                    : '${(_storageUsed! / (1024 * 1024)).toStringAsFixed(1)} MB on this device',
              ),
            ),
          ),
          const SectionHeader(title: 'About'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.favorite, color: Color(0xFFD64550)),
              title: const Text(AppConstants.appName),
              subtitle: Text(
                '${AppConstants.tagline}\nVersion 1.0.0 \u00b7 Designed for two people in love',
              ),
              isThreeLine: true,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfileName(SettingsController settings) async {
    final controller = TextEditingController(text: settings.profileName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your names'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Roro & Inje'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name != null) {
      await settings.setProfileName(name);
    }
  }
}
