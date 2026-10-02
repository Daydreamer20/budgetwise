import 'package:budgetwise/core/widgets/responsive.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps a probe widget at [size] and returns the value read from [read].
Future<T> _probeAt<T>(
  WidgetTester tester,
  Size size,
  T Function(BuildContext context) read,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  late T result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          result = read(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return result;
}

void main() {
  group('responsive breakpoints', () {
    test('two-pane breakpoint is the Material 3 expanded class', () {
      expect(kTwoPaneBreakpointDp, 840);
    });

    testWidgets('isTwoPane is true at and above 840dp', (tester) async {
      expect(await _probeAt(tester, const Size(840, 800), isTwoPane), isTrue);
      expect(await _probeAt(tester, const Size(1280, 800), isTwoPane), isTrue);
    });

    testWidgets('isTwoPane is false below 840dp', (tester) async {
      expect(await _probeAt(tester, const Size(839, 800), isTwoPane), isFalse);
      expect(await _probeAt(tester, const Size(390, 844), isTwoPane), isFalse);
      // Portrait tablets stay single-pane.
      expect(await _probeAt(tester, const Size(820, 1180), isTwoPane), isFalse);
    });

    testWidgets('isLandscape follows orientation', (tester) async {
      expect(await _probeAt(tester, const Size(844, 390), isLandscape), isTrue);
      expect(
        await _probeAt(tester, const Size(390, 844), isLandscape),
        isFalse,
      );
    });

    testWidgets('reportChartHeight grows in landscape only', (tester) async {
      Future<double> heightAt(Size size, [double base = 220]) =>
          _probeAt(tester, size, (context) => reportChartHeight(context, base));
      expect(await heightAt(const Size(390, 844)), 220);
      expect(await heightAt(const Size(844, 390)), 260);
      expect(await heightAt(const Size(844, 390), 160), 200);
    });
  });
}
