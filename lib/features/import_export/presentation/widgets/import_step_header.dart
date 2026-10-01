import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Horizontal progress indicator for the five import wizard steps.
class ImportStepHeader extends StatelessWidget {
  /// Creates the header.
  const new({required this.step, super.key});

  /// The current step.
  final ImportWizardStep step;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final labels = [
      l10n.importStepFile,
      l10n.importStepMapping,
      l10n.importStepPreview,
      l10n.importStepDuplicates,
      l10n.importStepReview,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            _Segment(
              label: labels[i],
              state: i < step.index
                  ? _SegmentState.done
                  : i == step.index
                  ? _SegmentState.current
                  : _SegmentState.todo,
              theme: theme,
            ),
            if (i < labels.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: i < step.index
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerHighest,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

enum _SegmentState { done, current, todo }

class _Segment extends StatelessWidget {
  const new({required this.label, required this.state, required this.theme});

  final String label;
  final _SegmentState state;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final colorScheme = theme.colorScheme;
    final color = state == _SegmentState.todo
        ? colorScheme.onSurfaceVariant
        : colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: state == _SegmentState.done
                ? colorScheme.primary
                : colorScheme.surfaceContainerHighest,
            border: state == _SegmentState.current
                ? Border.all(color: colorScheme.primary, width: 2)
                : null,
          ),
          child: Icon(
            state == _SegmentState.done ? Icons.check : Icons.circle,
            size: 14,
            color: state == _SegmentState.done
                ? colorScheme.onPrimary
                : state == _SegmentState.current
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: color)),
      ],
    );
  }
}
