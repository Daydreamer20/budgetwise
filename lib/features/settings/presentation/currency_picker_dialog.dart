import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// A searchable currency picker dialog, mirroring the setup wizard's
/// currency step.
///
/// Returns the picked ISO 4217 code, or null when dismissed.
class CurrencyPickerDialog extends StatefulWidget {
  /// Creates the dialog, preselecting [selectedCode].
  const new({required this.selectedCode, super.key});

  /// The currently selected currency code.
  final String selectedCode;

  @override
  State<CurrencyPickerDialog> createState() => _CurrencyPickerDialogState();
}

class _CurrencyPickerDialogState extends State<CurrencyPickerDialog> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final query = _query.trim().toLowerCase();
    final matches = Currencies.all
        .where(
          (currency) =>
              query.isEmpty ||
              currency.code.toLowerCase().contains(query) ||
              currency.name.toLowerCase().contains(query),
        )
        .toList();
    return AlertDialog(
      title: Text(l10n.settingsDefaultCurrencyDialogTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('currencyPickerSearch'),
              decoration: InputDecoration(
                hintText: l10n.settingsDefaultCurrencySearch,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                key: const Key('currencyPickerList'),
                shrinkWrap: true,
                itemCount: matches.length,
                itemBuilder: (context, index) {
                  final currency = matches[index];
                  final selected = currency.code == widget.selectedCode;
                  return ListTile(
                    key: Key('currencyPicker-${currency.code}'),
                    leading: Text(
                      currency.symbol,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    title: Text(currency.code),
                    subtitle: Text(currency.name),
                    trailing: selected
                        ? Icon(
                            Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    selected: selected,
                    onTap: () => Navigator.of(context).pop(currency.code),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.accountsCancel),
        ),
      ],
    );
  }
}
