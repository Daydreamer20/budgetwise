import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/features/settings/data/crash_reporting.dart';
import 'package:budgetwise/features/settings/data/crash_reporting_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

/// Crash reports at `/settings/crash-reports` (PLAN.md Phase 10, Task 3).
///
/// Lists the locally recorded crash reports (newest first) with an
/// expandable stack-trace section, plus Share (exports the journal file
/// via the system share sheet) and Clear (confirmation dialog) actions.
/// Reports stay on the device; nothing is ever uploaded automatically.
class CrashReportsScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final reports = ref.watch(crashReportsProvider);
    final hasReports = reports.value?.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.crashReportsTitle),
        actions: [
          if (hasReports)
            IconButton(
              key: const Key('crashReportsShareButton'),
              icon: const Icon(Icons.share_outlined),
              tooltip: l10n.crashReportsShare,
              onPressed: () => _share(context, ref),
            ),
          if (hasReports)
            IconButton(
              key: const Key('crashReportsClearButton'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.crashReportsClear,
              onPressed: () => _confirmClear(context, ref),
            ),
        ],
      ),
      body: reports.when(
        data: (list) => list.isEmpty
            ? Center(
                child: EmptyState(
                  icon: Icons.bug_report_outlined,
                  title: l10n.crashReportsEmptyTitle,
                  body: l10n.crashReportsEmptyBody,
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (context, index) => CrashReportTile(
                  key: ValueKey(
                    'crashReport-${list[index].timestamp.toIso8601String()}',
                  ),
                  report: list[index],
                ),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: EmptyState(
            icon: Icons.error_outline,
            title: l10n.crashReportsEmptyTitle,
            body: l10n.crashReportsEmptyBody,
          ),
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    final file = await ref.read(crashReportStoreProvider).shareableFile();
    if (!context.mounted || file == null) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/plain')],
        fileNameOverrides: [FileCrashReportStore.fileName],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.crashReportsClearTitle),
        content: Text(l10n.crashReportsClearBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.crashReportsCancel),
          ),
          FilledButton(
            key: const Key('crashReportsClearConfirmButton'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.crashReportsClear),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(crashReportStoreProvider).clear();
    ref.invalidate(crashReportsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.crashReportsCleared)));
    }
  }
}

/// One crash report: timestamp + error type + message, with the stack
/// trace behind an expandable "Details" section.
///
/// Public so widget tests can assert on the rendered reports.
class CrashReportTile extends StatelessWidget {
  /// Creates the tile.
  const new({required this.report, super.key});

  /// The report to display.
  final CrashReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.bug_report_outlined),
        title: Text(
          l10n.crashReportSummary(report.errorType, _firstLine(report.message)),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          DateFormat.yMMMd(localeTag)
              .add_jm()
              .format(report.timestamp.toLocal()),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.crashReportsDetails,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    report.stackTrace,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _firstLine(String message) {
    final line = message.split('\n').first.trim();
    return line.length > 120 ? '${line.substring(0, 120)}…' : line;
  }
}
