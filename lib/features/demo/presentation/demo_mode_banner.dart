import 'package:budgetwise/features/demo/data/demo_mode.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Persistent demo-mode banner.
///
/// Wraps the router in `MaterialApp.builder`: while
/// [demoModeActiveProvider] is true, a banner marks the sandbox at the
/// top of every screen with a one-tap exit back to the real database.
/// In normal mode the child passes through untouched.
class DemoModeBanner extends ConsumerWidget {
  /// Creates the banner wrapper.
  const new({required this.child, super.key});

  /// The router's widget.
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(demoModeActiveProvider)) {
      return child ?? const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: scheme.tertiaryContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.science_outlined,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.demoBannerMessage,
                      key: const Key('demoModeBannerMessage'),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: scheme.onTertiaryContainer),
                    ),
                  ),
                  TextButton(
                    key: const Key('demoExitButton'),
                    onPressed: () =>
                        ref.read(demoModeControllerProvider).exitDemo(),
                    child: Text(l10n.demoExit),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(child: child ?? const SizedBox.shrink()),
      ],
    );
  }
}
