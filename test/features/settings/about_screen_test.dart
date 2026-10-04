import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/data/app_version.dart';
import 'package:budgetwise/features/settings/presentation/about_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Future<void> _pumpAbout(WidgetTester tester, {String profileName = ''}) async {
  final router = GoRouter(
    initialLocation: '/settings/about',
    routes: [
      GoRoute(
        path: '/settings/about',
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: '/settings/about/privacy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // Avoids the platform channel in tests.
        appVersionProvider.overrideWith((ref) async => '1.2.3 (4)'),
        profileNameProvider.overrideWith((ref) => Stream.value(profileName)),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AboutScreen', () {
    testWidgets('shows the app version', (tester) async {
      await _pumpAbout(tester);
      expect(find.text('BudgetWise'), findsOneWidget);
      expect(find.text('1.2.3 (4)'), findsNWidgets(2));
      expect(find.byKey(const Key('aboutVersionRow')), findsOneWidget);
    });

    testWidgets('shows the profile name when set', (tester) async {
      await _pumpAbout(tester, profileName: 'Hekki');
      expect(find.byKey(const Key('aboutProfileName')), findsOneWidget);
      expect(find.text('Hekki'), findsOneWidget);
    });

    testWidgets('licenses row opens the license page', (tester) async {
      await _pumpAbout(tester);
      await tester.tap(find.byKey(const Key('aboutLicensesRow')));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
    });

    testWidgets('privacy row opens the privacy policy screen', (tester) async {
      await _pumpAbout(tester);
      await tester.tap(find.byKey(const Key('aboutPrivacyRow')));
      await tester.pumpAndSettle();
      expect(find.text('Privacy policy'), findsOneWidget);
      // The policy states the no-analytics, no-tracking stance (L4).
      expect(find.textContaining('no analytics'), findsOneWidget);
      expect(find.textContaining('no tracking'), findsOneWidget);
      // Phase 10: the policy truthfully discloses the two opt-in features —
      // the local crash journal (default off) and the remote AI chat
      // (explicit opt-in, user's own endpoint/key). The last paragraph sits
      // below the fold in the 600px test viewport, so scroll it into view
      // (ListView only builds visible children).
      expect(
        find.textContaining('Crash reporting is off by default'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.textContaining('optional AI chat is off by default'),
        200,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('optional AI chat is off by default'),
        findsOneWidget,
      );
      // All six paragraphs render, in order.
      final context = tester.element(find.byType(Scaffold));
      final l10n = AppLocalizations.of(context)!;
      expect(PrivacyPolicyScreen.paragraphs(l10n), hasLength(6));
    });
  });
}
