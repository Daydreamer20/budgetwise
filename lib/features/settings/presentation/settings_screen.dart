import 'package:budgetwise/features/demo/presentation/demo_entry.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Top-level settings screen.
///
/// Grows with one row per settings area (Phase 7 fills it out); Phase 4
/// contributes the notifications row, Phase 6 the demo-data sandbox row.
class SettingsScreen extends ConsumerWidget {
  /// Creates the settings screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: Text(l10n.settingsNotificationsTitle),
            subtitle: Text(l10n.settingsNotificationsSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/notifications'),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outlined),
            title: Text(l10n.settingsSecurityTitle),
            subtitle: Text(l10n.settingsSecuritySubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/security'),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: Text(l10n.settingsImportTitle),
            subtitle: Text(l10n.settingsImportSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/import'),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: Text(l10n.settingsBackupTitle),
            subtitle: Text(l10n.settingsBackupSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/backup'),
          ),
          ListTile(
            key: const Key('settingsDemoRow'),
            leading: const Icon(Icons.science_outlined),
            title: Text(l10n.settingsDemoTitle),
            subtitle: Text(l10n.settingsDemoSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => enterDemoMode(context, ref),
          ),
        ],
      ),
    );
  }
}
