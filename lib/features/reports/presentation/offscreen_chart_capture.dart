import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/presentation/budget_overlay_card.dart';
import 'package:budgetwise/features/reports/presentation/daily_spend_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/donut_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/income_expense_bar_card.dart';
import 'package:budgetwise/features/reports/presentation/net_worth_chart_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Renders the five report chart cards off-screen and captures each as a
/// PNG for the PDF export.
///
/// The cards are built inside an [OverlayEntry] positioned far off-screen:
/// they must be laid out *and painted* for
/// [RenderRepaintBoundary.toImage] to work ([Offstage] skips painting, so
/// it cannot be used). Each card is wrapped in a [RepaintBoundary] with
/// its own [GlobalKey]. The cards read the same Riverpod providers as the
/// reports screen, so the captured images match the on-screen charts.
///
/// The caller should warm the view-model providers first (await each
/// provider's future) so the first frame already shows data instead of
/// loading spinners. After the first frame, [captureSettleDelay] lets
/// fl_chart's first-build animation finish before capturing — otherwise
/// the images may show mid-animation frames.
Future<Map<ReportChartSlot, Uint8List>> captureReportChartImages(
  BuildContext context, {
  Duration captureSettleDelay = const Duration(milliseconds: 600),
}) async {
  final overlay = Overlay.of(context);
  final keys = {for (final slot in reportChartSlotOrder) slot: GlobalKey()};
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: 100000,
      top: 0,
      width: 560,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final slot in reportChartSlotOrder)
            RepaintBoundary(key: keys[slot], child: _slotCard(slot)),
        ],
      ),
    ),
  );
  overlay.insert(entry);
  try {
    // Two frames: the overlay's first build, then one more so the card
    // bodies (and their chart animations) have started.
    await _nextFrame();
    await _nextFrame();
    await Future<void>.delayed(captureSettleDelay);
    final images = <ReportChartSlot, Uint8List>{};
    for (final slot in reportChartSlotOrder) {
      final boundary =
          keys[slot]!.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) continue;
      final image = await boundary.toImage(pixelRatio: 2);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) continue;
      images[slot] = byteData.buffer.asUint8List();
    }
    return images;
  } finally {
    entry.remove();
  }
}

/// The report chart card for [slot] — the same widgets the reports
/// screen shows.
Widget _slotCard(ReportChartSlot slot) => switch (slot) {
  ReportChartSlot.donut => const DonutChartCard(),
  ReportChartSlot.bars => const IncomeExpenseBarCard(),
  ReportChartSlot.daily => const DailySpendChartCard(),
  ReportChartSlot.budgetOverlay => const BudgetOverlayCard(),
  ReportChartSlot.netWorth => const NetWorthChartCard(),
};

/// Completes after the next frame is rendered.
Future<void> _nextFrame() {
  final completer = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!completer.isCompleted) completer.complete();
  });
  return completer.future;
}
