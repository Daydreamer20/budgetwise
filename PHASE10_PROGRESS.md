# Phase 10 — Hardening & Release — progress log

Coordinated by the Phase 10 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 10: `698b748` (1693/1693 tests). Phase 9 skipped (optional, deferred). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. Full regression + coverage report | done — 1736/1736 green, §10 targets met (domain 93.19%, application 90.68%, core 95.59%; all DAOs + 8 migrations tested; calendar goldens added; residuals documented) | `a875e8f` | 1736/1736 |
| 2. Migration drill (seeded DBs per schema version) | done — 1746/1746 green (8 version drills v1→v9…v8→v9 + hand-computed balance anchor + target pin; genuine-shape gaps in old downgrade helpers fixed; negative probe verified) | `5809f74` | 1746/1746 |
| 3. Error UX audit + crash-reporting opt-in | done — fixed 4 raw-exception leaks (chat test-connection, encryption SnackBar, auto-backup errors); chose local crash journal over Crashlytics (privacy policy: no tracking SDKs), default OFF, /settings/crash-reports screen; default-off asserted in tests | `6ddce74` | 1780/1780 |
| 4. Store assets (icon, screenshots, graphic, listing, privacy policy) | done — adaptive icon (hand-authored, monochrome themed-icon entry, iOS set regenerated), feature graphic 1024×500, EN listing (short desc 79 chars), privacy policy (in-app + store/privacy-policy.md, truthful: no tracking, crash journal opt-in, chat opt-in); screenshot procedure documented in store/screenshots/README.md (manual, demo-mode) | `f7137a9` | 1780/1780 |
| 5. Release builds (AAB signing, R8/ProGuard, iOS archive, version-code CI) | done — 1780/1780 green (no Dart changes): release build type with explicit R8 flags + `android/app/proguard-rules.pro` (ML Kit keeps, `-dontwarn` for the four compileOnly script recognizers, androidx.security.crypto keep; Drift needs no keep rules — pure Dart/FFI); signing config from `BUDGETWISE_KEYSTORE_*` env or `android/key.properties` (template committed, real file + .jks gitignored) with loud debug-signing fallback; iOS verified (dwarf-with-dsym, bitcode off) — no changes; CI: new `release-android` job builds + uploads the release AAB, debug-APK job keeps working, versionCode = `git rev-list --count HEAD`, versionName = pubspec major.minor.patch; no new deps, no schema change | `0668fd2` | 1780/1780 |
| 6. CHANGELOG.md + v1.0.0 tag | done — curated phase-by-phase CHANGELOG (85 conventional commits, milestone hashes verified), 20-step physical-device smoke-test checklist at docs/smoke-test-v1.0.0.md, `v1.0.0` annotated tag created locally on the final commit (NOT pushed) | — | — |

Phase 10 COMPLETE (2026-10-04): all 6 tasks committed locally, 1780/1780 tests green, format clean, analyzer zero issues. No pushes — Hekki approves pushes. Remaining: Hekki's physical-device 20-step smoke test (docs/smoke-test-v1.0.0.md) on low-end Android + iPhone, plus the first `release-android` CI run after the push.
