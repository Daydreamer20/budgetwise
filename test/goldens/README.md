# Golden tests

Pixel-comparison tests for dashboard, budgets, reports, and calendar.
Each screen is captured in four configurations — phone (390×844) and
tablet (820×1180), light and dark theme — and the reports screen is
captured twice per configuration: once at the top (period picker,
comparison card, insights strip) and once scrolled to the chart cards
(donut, income-vs-expenses bars). The responsive suite additionally
captures the transactions two-pane and reports wide layouts on a
landscape tablet (1280×800, light/dark).

## Files

- `golden_harness.dart` — shared harness: pinned-font loading, the
  phone/tablet × light/dark matrix, and `pumpGolden()` which sets the
  surface size, applies the app theme with pinned fonts, and settles
  animations before capture.
- `golden_fixtures.dart` — deterministic fixtures: a pinned "today"
  (2026-09-15), a September 2026 ledger whose figures match the budget
  spends, three budgets (20% on-track / 85% warning / 150% over), the
  report view models, and the calendar month view (September 2026 with
  expense/income/transfer days).
- `dashboard_golden_test.dart`, `budgets_golden_test.dart`,
  `reports_golden_test.dart`, `calendar_golden_test.dart`,
  `responsive_golden_test.dart` — the tests; `*.png` are the committed
  golden images.

## Why the goldens are stable in CI

- **Fonts are pinned.** Text never uses system fonts: `setUpAll`
  registers the repo's subset Noto Sans TTFs (`assets/fonts/`, already
  shipped for the PDF export) under the `GoldenNoto` family via
  `FontLoader`, and the harness applies that family to the whole text
  theme plus a `DefaultTextStyle` fallback for non-themed text (fl_chart
  labels). CI Linux and a developer laptop therefore render identical
  glyphs.
- **The clock is pinned.** No fixture calls `DateTime.now()`: the
  dashboard's current period, the reports period selection (a fixed
  custom September 2026 range), and every budget's `today` are
  overridden/injected with fixed dates, so "days left", period labels,
  pacing and the MoM comparison window never drift day to day.
- **Animations are settled.** `pumpAndSettle()` runs before every
  capture, so fl_chart and progress-bar animations are caught in their
  deterministic end state.
- **Privacy mode is OFF** in every golden (see DECISIONS.md): amounts
  render as real figures so regressions in money formatting are visible.

## Regenerating

After an intentional UI change, regenerate the affected goldens:

```sh
flutter test test/goldens/<name>_golden_test.dart --update-goldens
```

Inspect the diff (`git diff --stat` plus the PNGs) before committing —
a golden that changed for a reason you cannot explain is a regression,
not an update.
