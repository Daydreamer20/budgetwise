import 'dart:async';

import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/presentation/remote_chat_setup_sheet.dart';
import 'package:budgetwise/features/demo/presentation/demo_entry.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/data/crash_reporting_providers.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/features/settings/presentation/currency_picker_dialog.dart';
import 'package:budgetwise/features/settings/presentation/erase_data_flow.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Top-level settings screen.
///
/// One coherent home for every settings area (PLAN.md Phase 7, Task 3):
/// general preferences (profile, language, number format, month start
/// day, default currency), appearance, privacy & security, data
/// management, about, and the danger zone. Areas that already owned a
/// screen (notifications, security, import, backup) keep it — this
/// screen links to them instead of duplicating them.
class SettingsScreen extends ConsumerWidget {
  /// Creates the settings screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final profileName = ref.watch(profileNameProvider).value ?? '';
    final localeTag = ref.watch(localeOverrideProvider).value?.toLanguageTag();
    final numberFormat =
        ref.watch(numberFormatOptionProvider).value ??
        NumberFormatOption.followLocale;
    final monthStartDay = ref.watch(monthStartDayProvider).value ?? 1;
    final currencyCode = ref.watch(defaultCurrencyProvider).value ?? 'USD';
    final themeMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final crashReportingEnabled =
        ref.watch(crashReportingEnabledProvider).value ?? false;
    final currency = Currencies.of(currencyCode);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          _SectionHeader(title: l10n.settingsGeneralSection),
          ListTile(
            key: const Key('settingsProfileRow'),
            leading: const Icon(Icons.person_outlined),
            title: Text(l10n.settingsProfileNameTitle),
            subtitle: Text(
              profileName.isEmpty
                  ? l10n.settingsProfileNameNotSet
                  : profileName,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (dialogContext) =>
                    _ProfileNameDialog(initialName: profileName),
              ),
            ),
          ),
          ListTile(
            key: const Key('settingsLanguageRow'),
            leading: const Icon(Icons.language_outlined),
            title: Text(l10n.settingsLanguageTitle),
            subtitle: Text(
              localeTag == null
                  ? l10n.settingsLanguageSystem
                  : _localeDisplayName(l10n, localeTag),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (dialogContext) => const _LanguageDialog(),
              ),
            ),
          ),
          ListTile(
            key: const Key('settingsNumberFormatRow'),
            leading: const Icon(Icons.pin_outlined),
            title: Text(l10n.settingsNumberFormatTitle),
            subtitle: Text(_numberFormatExample(l10n, numberFormat)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (dialogContext) => const _NumberFormatDialog(),
              ),
            ),
          ),
          ListTile(
            key: const Key('settingsMonthStartDayRow'),
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(l10n.settingsMonthStartDayTitle),
            subtitle: Text(l10n.settingsMonthStartDayValue(monthStartDay)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (dialogContext) =>
                    _MonthStartDayDialog(initialDay: monthStartDay),
              ),
            ),
          ),
          ListTile(
            key: const Key('settingsCurrencyRow'),
            leading: const Icon(Icons.currency_exchange_outlined),
            title: Text(l10n.settingsDefaultCurrencyTitle),
            subtitle: Text(
              l10n.settingsDefaultCurrencyValue(
                currency?.code ?? currencyCode,
                currency?.name ?? '',
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final picked = await showDialog<String>(
                context: context,
                builder: (dialogContext) =>
                    CurrencyPickerDialog(selectedCode: currencyCode),
              );
              if (picked != null) {
                await ref
                    .read(setupSettingsProvider)
                    .setDefaultCurrency(picked);
              }
            },
          ),
          const _HapticsSwitch(),
          _SectionHeader(title: l10n.settingsAiSection),
          const _ReceiptScanSwitch(),
          const _AutoCategorizeSwitch(),
          const _NlQuickAddSwitch(),
          const _InsightsV2Switch(),
          const _RemoteChatSetupRow(),
          const _OpenChatRow(),
          _SectionHeader(title: l10n.settingsAppearanceSection),
          ListTile(
            key: const Key('settingsAppearanceRow'),
            leading: const Icon(Icons.palette_outlined),
            title: Text(l10n.settingsAppearanceTitle),
            subtitle: Text(themeModeLabel(l10n, themeMode)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/appearance'),
          ),
          _SectionHeader(title: l10n.settingsPrivacySecuritySection),
          SwitchListTile(
            key: const Key('settingsPrivacySwitch'),
            secondary: const Icon(Icons.visibility_outlined),
            title: Text(l10n.settingsPrivacyModeTitle),
            subtitle: Text(l10n.settingsPrivacyModeSubtitle),
            value: privacyMode,
            onChanged: (value) => unawaited(
              ref.read(privacySettingsProvider).setPrivacyMode(enabled: value),
            ),
          ),
          SwitchListTile(
            key: const Key('settingsCrashReportingSwitch'),
            secondary: const Icon(Icons.bug_report_outlined),
            title: Text(l10n.settingsCrashReportingTitle),
            subtitle: Text(l10n.settingsCrashReportingSubtitle),
            value: crashReportingEnabled,
            onChanged: (value) =>
                unawaited(_setCrashReportingEnabled(ref, value)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: Text(
              l10n.settingsCrashReportingPrivacyNote,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          ListTile(
            key: const Key('settingsCrashReportsRow'),
            leading: const Icon(Icons.list_alt_outlined),
            title: Text(l10n.settingsCrashReportsRowTitle),
            subtitle: Text(l10n.settingsCrashReportsRowSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/crash-reports'),
          ),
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
          _SectionHeader(title: l10n.settingsDataSection),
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
          _SectionHeader(title: l10n.settingsAboutSection),
          ListTile(
            leading: const Icon(Icons.info_outlined),
            title: Text(l10n.settingsAboutTitle),
            subtitle: Text(l10n.settingsAboutSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/about'),
          ),
          _SectionHeader(title: l10n.settingsDangerSection),
          ListTile(
            key: const Key('settingsEraseRow'),
            leading: Icon(
              Icons.delete_forever_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l10n.settingsEraseDataTitle,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: Text(l10n.settingsEraseDataSubtitle),
            onTap: () => showEraseAllDataFlow(context, ref),
          ),
        ],
      ),
    );
  }
}

/// Display name for a supported-locale language tag.
String _localeDisplayName(AppLocalizations l10n, String tag) {
  switch (tag) {
    case 'en':
      return l10n.settingsLocaleNameEn;
    default:
      return tag;
  }
}

/// Example text for a number-format option.
String _numberFormatExample(AppLocalizations l10n, NumberFormatOption option) =>
    switch (option) {
      NumberFormatOption.followLocale => l10n.settingsNumberFormatFollow,
      NumberFormatOption.usStyle => l10n.settingsNumberFormatUs,
      NumberFormatOption.europeanStyle => l10n.settingsNumberFormatEuropean,
      NumberFormatOption.spaceStyle => l10n.settingsNumberFormatSpace,
    };

/// A settings section header.
class _SectionHeader extends StatelessWidget {
  const new({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// Haptics kill switch (PLAN.md Phase 7, Task 6).
///
/// Lives in the General section; every haptic call consults this
/// setting, so flipping it takes effect immediately.
class _HapticsSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(hapticsEnabledProvider).value ?? true;
    return SwitchListTile(
      key: const Key('settingsHapticsSwitch'),
      secondary: const Icon(Icons.vibration_outlined),
      title: Text(l10n.settingsHapticsTitle),
      subtitle: Text(l10n.settingsHapticsSubtitle),
      value: enabled,
      onChanged: (value) => unawaited(
        ref.read(appSettingsProvider).setHapticsEnabled(enabled: value),
      ),
    );
  }
}

/// Receipt-scan feature flag (PLAN.md Phase 8, Task 1).
///
/// Own "AI features" section. The subtitle states the on-device
/// processing guarantee, per the Phase 8 acceptance criteria.
class _ReceiptScanSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(receiptScanEnabledProvider).value ?? true;
    return SwitchListTile(
      key: const Key('settingsReceiptScanSwitch'),
      secondary: const Icon(Icons.document_scanner_outlined),
      title: Text(l10n.settingsReceiptScanTitle),
      subtitle: Text(l10n.settingsReceiptScanSubtitle),
      value: enabled,
      onChanged: (value) => unawaited(
        ref.read(aiSettingsProvider).setReceiptScanEnabled(enabled: value),
      ),
    );
  }
}

/// Auto-categorization feature flag (PLAN.md Phase 8, Task 2).
///
/// Lives in the "AI features" section next to the receipt-scan flag. The
/// subtitle states the on-device guarantee, per the Phase 8 acceptance
/// criteria.
class _AutoCategorizeSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(autoCategorizationEnabledProvider).value ?? true;
    return SwitchListTile(
      key: const Key('settingsAutoCategorizeSwitch'),
      secondary: const Icon(Icons.auto_awesome_outlined),
      title: Text(l10n.settingsAutoCategorizeTitle),
      subtitle: Text(l10n.settingsAutoCategorizeSubtitle),
      value: enabled,
      onChanged: (value) => unawaited(
        ref
            .read(aiSettingsProvider)
            .setAutoCategorizationEnabled(enabled: value),
      ),
    );
  }
}

/// Natural-language quick-add feature flag (PLAN.md Phase 8, Task 3).
///
/// Lives in the "AI features" section next to the other AI flags. The
/// subtitle states the fully-offline guarantee, per the Phase 8
/// acceptance criteria.
class _NlQuickAddSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(nlQuickAddEnabledProvider).value ?? true;
    return SwitchListTile(
      key: const Key('settingsNlQuickAddSwitch'),
      secondary: const Icon(Icons.keyboard_outlined),
      title: Text(l10n.settingsNlQuickAddTitle),
      subtitle: Text(l10n.settingsNlQuickAddSubtitle),
      value: enabled,
      onChanged: (value) => unawaited(
        ref.read(aiSettingsProvider).setNlQuickAddEnabled(enabled: value),
      ),
    );
  }
}

/// Smart-insights feature flag (PLAN.md Phase 8, Task 4).
///
/// Lives in the "AI features" section next to the other AI flags. The
/// subtitle states the fully-offline guarantee, per the Phase 8
/// acceptance criteria.
class _InsightsV2Switch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(insightsV2EnabledProvider).value ?? true;
    return SwitchListTile(
      key: const Key('settingsInsightsV2Switch'),
      secondary: const Icon(Icons.insights_outlined),
      title: Text(l10n.settingsInsightsV2Title),
      subtitle: Text(l10n.settingsInsightsV2Subtitle),
      value: enabled,
      onChanged: (value) => unawaited(
        ref.read(aiSettingsProvider).setInsightsV2Enabled(enabled: value),
      ),
    );
  }
}

/// Remote-chat opt-in row (PLAN.md Phase 8, Task 5).
///
/// Lives in the "AI features" section. Opens the opt-in sheet with the
/// privacy warning; the subtitle reports whether remote chat is active.
/// The actual chat entry point ([_OpenChatRow]) stays hidden until the
/// chat is fully configured.
class _RemoteChatSetupRow extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final configured = ref.watch(remoteChatConfigProvider).value != null;
    return ListTile(
      key: const Key('settingsRemoteChatRow'),
      leading: const Icon(Icons.chat_outlined),
      title: Text(l10n.settingsRemoteChatTitle),
      subtitle: Text(
        configured
            ? l10n.settingsRemoteChatOnSubtitle
            : l10n.settingsRemoteChatOffSubtitle,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => unawaited(
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) => const RemoteChatSetupSheet(),
        ),
      ),
    );
  }
}

/// Chat entry point (PLAN.md Phase 8, Task 5).
///
/// Rendered only when remote chat is fully configured (flag on +
/// valid endpoint + API key present) — the chat stays hidden until the
/// user opts in.
class _OpenChatRow extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(remoteChatConfigProvider).value != null;
    if (!configured) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      key: const Key('settingsOpenChatRow'),
      leading: const Icon(Icons.forum_outlined),
      title: Text(l10n.settingsOpenChatTitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/settings/chat'),
    );
  }
}

/// Profile-name edit dialog.
class _ProfileNameDialog extends ConsumerStatefulWidget {
  const new({required this.initialName});

  final String initialName;

  @override
  ConsumerState<_ProfileNameDialog> createState() => _ProfileNameDialogState();
}

class _ProfileNameDialogState extends ConsumerState<_ProfileNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.settingsProfileNameDialogTitle),
      content: TextField(
        key: const Key('profileNameField'),
        controller: _controller,
        decoration: InputDecoration(
          labelText: l10n.settingsProfileNameFieldLabel,
        ),
        textCapitalization: TextCapitalization.words,
        maxLength: 60,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.accountsCancel),
        ),
        FilledButton(
          key: const Key('profileNameSave'),
          onPressed: () async {
            await ref
                .read(appSettingsProvider)
                .setProfileName(_controller.text);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Text(l10n.accountsSave),
        ),
      ],
    );
  }
}

/// Language picker dialog: follow system, or an explicit locale from
/// [AppLocalizations.supportedLocales].
class _LanguageDialog extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final current = ref.watch(localeOverrideProvider).value;
    return AlertDialog(
      title: Text(l10n.settingsLanguageDialogTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<Locale?>(
          groupValue: current,
          onChanged: (value) async {
            await ref
                .read(appSettingsProvider)
                .setLocaleOverride(value?.toLanguageTag());
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<Locale?>(
                key: const Key('languageOption-system'),
                value: null,
                title: Text(l10n.settingsLanguageSystem),
              ),
              for (final locale in AppLocalizations.supportedLocales)
                RadioListTile<Locale?>(
                  key: Key('languageOption-${locale.toLanguageTag()}'),
                  value: locale,
                  title: Text(_localeDisplayName(l10n, locale.toLanguageTag())),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Number-format picker dialog (PLAN.md A3).
class _NumberFormatDialog extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final current =
        ref.watch(numberFormatOptionProvider).value ??
        NumberFormatOption.followLocale;
    return AlertDialog(
      title: Text(l10n.settingsNumberFormatDialogTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<NumberFormatOption>(
          groupValue: current,
          onChanged: (value) async {
            if (value != null) {
              await ref.read(appSettingsProvider).setNumberFormatOption(value);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in NumberFormatOption.values)
                RadioListTile<NumberFormatOption>(
                  key: Key('numberFormatOption-${option.name}'),
                  value: option,
                  title: Text(_numberFormatExample(l10n, option)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Month-start-day picker dialog (1–31 stepper, mirroring the setup
/// wizard's month-day step).
class _MonthStartDayDialog extends ConsumerStatefulWidget {
  const new({required this.initialDay});

  final int initialDay;

  @override
  ConsumerState<_MonthStartDayDialog> createState() =>
      _MonthStartDayDialogState();
}

class _MonthStartDayDialogState extends ConsumerState<_MonthStartDayDialog> {
  late int _day = widget.initialDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.settingsMonthStartDayDialogTitle),
      content: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            key: const Key('settingsMonthDayMinus'),
            icon: const Icon(Icons.remove_circle_outline),
            tooltip: l10n.stepperDecrease,
            onPressed: _day > 1 ? () => setState(() => _day--) : null,
          ),
          SizedBox(
            width: 96,
            child: Text(
              _day.toString(),
              key: const Key('settingsMonthDayValue'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall,
            ),
          ),
          IconButton(
            key: const Key('settingsMonthDayPlus'),
            icon: const Icon(Icons.add_circle_outline),
            tooltip: l10n.stepperIncrease,
            onPressed: _day < 31 ? () => setState(() => _day++) : null,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.accountsCancel),
        ),
        FilledButton(
          key: const Key('settingsMonthDaySave'),
          onPressed: () async {
            await ref.read(setupSettingsProvider).setMonthStartDay(_day);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Text(l10n.accountsSave),
        ),
      ],
    );
  }
}

/// Applies the crash-reporting opt-in toggle.
///
/// Enabling persists the flag and starts recording; disabling persists
/// the flag and wipes the journal (revoking consent deletes what was
/// recorded). The switch reflects the persisted flag, so a restart with
/// the flag on is picked up by `main()` before `runApp`.
Future<void> _setCrashReportingEnabled(WidgetRef ref, bool enabled) async {
  await ref.read(crashReportingSettingsProvider).setEnabled(enabled: enabled);
  final service = ref.read(crashReportingServiceProvider);
  if (enabled) {
    await service.start();
  } else {
    await service.disable();
  }
}
