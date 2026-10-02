import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Asks where the receipt image should come from.
///
/// Returns the chosen [ReceiptImageSource], or null when the dialog is
/// dismissed. Showing the choice up front doubles as graceful
/// degradation: a device without a camera can still pick from the photo
/// library.
Future<ReceiptImageSource?> showReceiptSourceDialog(BuildContext context) {
  return showDialog<ReceiptImageSource>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext)!;
      return SimpleDialog(
        title: Text(l10n.receiptScanSourceTitle),
        children: [
          _SourceOption(
            optionKey: 'receiptSourceCamera',
            icon: Icons.photo_camera_outlined,
            label: l10n.receiptScanCamera,
            source: ReceiptImageSource.camera,
          ),
          _SourceOption(
            optionKey: 'receiptSourceGallery',
            icon: Icons.photo_library_outlined,
            label: l10n.receiptScanGallery,
            source: ReceiptImageSource.gallery,
          ),
        ],
      );
    },
  );
}

/// One camera/gallery row in the receipt-source dialog.
class _SourceOption extends StatelessWidget {
  /// Creates the row.
  const new({
    required this.optionKey,
    required this.icon,
    required this.label,
    required this.source,
  });

  /// The widget-test key suffix.
  final String optionKey;

  /// The leading icon.
  final IconData icon;

  /// The localized label.
  final String label;

  /// The image source this row selects.
  final ReceiptImageSource source;

  @override
  Widget build(BuildContext context) {
    return SimpleDialogOption(
      key: Key(optionKey),
      onPressed: () => Navigator.of(context).pop(source),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    );
  }
}
