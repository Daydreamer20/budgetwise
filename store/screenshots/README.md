# Store screenshots — generation procedure

The VM that builds this repo cannot run an Android emulator or iOS simulator,
so store screenshots cannot be captured in CI. They are taken **manually on a
real device or emulator**, using the app's deterministic demo-data mode.

What is automated vs. manual (honest accounting):

- **Automated:** the demo dataset itself. `DemoSeeder` (Phase 6, Task 5) is
  deterministic — fixed reference date **2026-09-30**, RNG seed **20260930** —
  so every screenshot session renders the same numbers: 4 accounts
  (Cash, BDO Checking, BDO Savings, credit card), 6 months of daily spending
  (Apr–Sep 2026, PHP), 3 budgets, 5 recurring rules, 1 goal, 1 debt.
- **NOT automated / not usable:** the golden tests. They render pinned fixture
  data with fixed fonts and a fake clock and exist to catch regressions, not
  to represent the product. Store screenshots must show the demo dataset on a
  real device — never golden files.
- **Manual:** everything below.

## 1. Prepare the device

1. Install the release (or debug) build on the target device.
2. Set the device language to English and the system theme as required per
   shot (see §3).
3. On a **fresh install**, the setup wizard offers "Just looking around?
   Explore with demo data" on step 0. Otherwise go to **Settings → Explore
   demo data** (`settingsDemoRow`). Wait for the "Preparing demo data…"
   dialog to finish — the persistent banner **"Demo mode — you're exploring
   sample data"** with an **Exit demo** button appears at the top of every
   screen. It is part of demo mode; crop the top ~64 dp out of each shot, or
   keep it (it honestly signals sample data).

## 2. Capture order (phone, 1080 × 2400 portrait)

Capture in this order; the data is identical every run.

| # | Screen | How to get there | Notes |
|---|---|---|---|
| 1 | Dashboard | App start (demo opens on `/`) | Scroll top: budget card + period summary |
| 2 | Transactions | Transactions tab | Day-grouped list with month totals |
| 3 | Quick-add sheet | Center ＋ button | Amount keypad + category picker visible |
| 4 | Budgets | Budgets tab | Animated progress bars, one over-budget row if present |
| 5 | Reports | Reports tab | Donut + bars (scroll for daily spend if needed) |
| 6 | Bills | Dashboard → Upcoming bills (or `/bills`) | Overdue/upcoming sections |
| 7 | Goals | Goals entry point | Progress ring + contributions |

Take shots 1–7 in **light** mode, then switch the system to **dark** mode and
repeat shots 1, 4, 5 (dashboard, budgets, reports) — dark mode is a headline
feature, but a full dark set doubles review work for little gain.

File naming: `screenshot_<NN>_<screen>_<light|dark>.png`
(e.g. `screenshot_01_dashboard_light.png`).

## 3. Tablet set (10", 2560 × 1600 landscape)

Repeat shots 1, 2, 4, 5 in light mode only, in landscape, to show the
two-pane layouts. Name them `screenshot_<NN>_<screen>_tablet_light.png`.

## 4. Store slots

- **Google Play:** up to 8 phone screenshots + tablet set. Upload order =
  capture order above (dashboard first).
- **App Store:** 6.5" and 5.5" iPhone sets (portrait) + iPad 12.9" set.
  The same procedure applies; the iPad set doubles as the tablet shots.

## 5. After the session

1. Tap **Exit demo** in the banner — demo data lives in a separate database
   file and never touches real data, but exiting keeps the device clean.
2. Do **not** commit screenshots to this repo (they are large binaries and go
   stale every release); upload them directly in Play Console / App Store
   Connect. The feature graphic (`store/feature-graphic.png`) *is* committed
   because it is generated deterministically by
   `store/tools/generate_assets.py`.

## 6. Privacy notes

- Demo data is fictional (PH-flavored merchants like "Jollibee", "Meralco")
  and safe to publish.
- Keep **privacy mode off** during the session (amounts are the point), and
  make sure no real account was ever entered on the capture device — demo
  mode uses a separate database file, but a screenshot of the wrong database
  would leak real numbers.
