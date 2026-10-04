import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/data/app_version.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// About screen at `/settings/about` (PLAN.md A8).
///
/// Shows the app version (from the platform bundle via
/// [appVersionProvider]), the open-source licenses page, and the
/// privacy policy. The privacy policy is an in-app text summary: the
/// app has no website, and its policy is short enough to state plainly
/// — "no analytics, no tracking, your data stays on this device"
/// (PLAN.md L4).
class AboutScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final version = ref.watch(appVersionProvider).value ?? '';
    final profileName = ref.watch(profileNameProvider).value ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAboutTitle)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                Text(
                  l10n.appTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (profileName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    profileName,
                    key: const Key('aboutProfileName'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  version,
                  key: const Key('aboutVersion'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('aboutVersionRow'),
            leading: const Icon(Icons.info_outlined),
            title: Text(l10n.settingsAboutVersion),
            subtitle: Text(version),
          ),
          ListTile(
            key: const Key('aboutLicensesRow'),
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.settingsAboutLicenses),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(context: context),
          ),
          ListTile(
            key: const Key('aboutPrivacyRow'),
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.settingsAboutPrivacyPolicy),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/about/privacy'),
          ),
        ],
      ),
    );
  }
}

/// The in-app privacy policy summary (PLAN.md L4).
///
/// BudgetWise collects no analytics and ships no tracking SDKs; the
/// policy states this in plain language instead of linking out, because
/// the app has no website to host a policy page on. The same text is
/// committed as `store/privacy-policy.md` for the store listing.
class PrivacyPolicyScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  /// The policy paragraphs, in order (ARB keys `settingsPrivacyPolicyP1..6`).
  static List<String> paragraphs(AppLocalizations l10n) => [
    l10n.settingsPrivacyPolicyP1,
    l10n.settingsPrivacyPolicyP2,
    l10n.settingsPrivacyPolicyP3,
    l10n.settingsPrivacyPolicyP4,
    l10n.settingsPrivacyPolicyP5,
    l10n.settingsPrivacyPolicyP6,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsPrivacyPolicyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final paragraph in paragraphs(l10n)) ...[
            Text(paragraph, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
