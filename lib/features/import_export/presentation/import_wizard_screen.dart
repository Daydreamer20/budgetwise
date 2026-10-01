import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_duplicates_step.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_file_step.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_mapping_step.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_preview_step.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_review_step.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_step_header.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Five-step CSV import wizard: file, columns, preview, duplicates,
/// review. All import logic lives in [ImportWizardController].
class ImportWizardScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final step = ref.watch(importWizardProvider.select((s) => s.step));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.importTitle)),
      body: Column(
        children: [
          ImportStepHeader(step: step),
          const Divider(height: 1),
          Expanded(
            child: switch (step) {
              ImportWizardStep.file => const ImportFileStep(),
              ImportWizardStep.mapping => ImportMappingStep(
                key: ValueKey(
                  ref.watch(importWizardProvider.select((s) => s.fileName)),
                ),
              ),
              ImportWizardStep.preview => const ImportPreviewStep(),
              ImportWizardStep.duplicates => const ImportDuplicatesStep(),
              ImportWizardStep.review => const ImportReviewStep(),
            },
          ),
          const Divider(height: 1),
          const _BottomBar(),
        ],
      ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(importWizardProvider);
    final controller = ref.read(importWizardProvider.notifier);

    // After a successful import the review step owns its actions.
    if (state.step == ImportWizardStep.review && state.importResult != null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => context.pop(),
              child: Text(l10n.importDone),
            ),
          ),
        ),
      );
    }

    final isFirst = state.step == ImportWizardStep.file;
    final isReview = state.step == ImportWizardStep.review;
    final canContinue = switch (state.step) {
      ImportWizardStep.file => state.hasFile,
      ImportWizardStep.mapping =>
        state.hasFile && state.targetAccountId != null,
      ImportWizardStep.preview => state.preview?.hasValue ?? false,
      ImportWizardStep.duplicates => true,
      ImportWizardStep.review => !state.importing,
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (!isFirst)
              TextButton(
                onPressed: state.importing ? null : controller.previous,
                child: Text(l10n.importBack),
              ),
            if (!isFirst) const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: !canContinue || state.importing
                    ? null
                    : () => _advance(context, ref),
                child: state.importing
                    ? Text(l10n.importImporting)
                    : Text(isReview ? l10n.importButton : l10n.importContinue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _advance(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(importWizardProvider.notifier);
    final state = ref.read(importWizardProvider);
    if (state.step == ImportWizardStep.review) {
      final result = await AsyncValue.guard(controller.commit);
      if (!context.mounted) return;
      if (result.hasError) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.importFailed)));
      }
      return;
    }
    await controller.next();
  }
}
