# Phase 8 — AI Features (feature-flagged) — progress log

Coordinated by the Phase 8 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 8: `9373af9` (1454/1454 tests). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. Receipt scan (ML Kit OCR + extraction heuristics, fixture corpus) | done — `ReceiptScanner` interface + ML Kit impl + fake; pure heuristics, 15-fixture corpus at 100% (60/60 fields), accuracy pinned by regression test; quick-add "Scan receipt" entry point, never auto-saves; graceful degradation; `ai.receiptScanEnabled` flag + settings section; deps image_picker, google_mlkit_text_recognition | `0554fa7` | 1492/1492 |
| 2. Auto-categorization (keyword rules + local frequency model, 3-correction threshold) | done — pure engine (`auto_categorizer.dart`: normalization, ~60 priority-ordered D5 PH keyword rules resolving seed names against live categories, kind-gated); `category_learning` Drift table (schema v9, composite PK, counts saturate at 100, no time decay) + DAO + tested v8→v9 migration; quick-add sheet pre-selects suggestion with localized "Suggested" badge, save applies only when user never picked, explicit picker choice ≠ suggestion records a correction; `ai.autoCategorizationEnabled` flag + settings switch with on-device guarantee | `39edeb6` | 1526/1526 |
| 3. NL quick-add (deterministic grammar parser, offline) | done — pure `nl_parser.dart` (`parseNlTransaction`, injectable clock): exactly-one-amount rule (both thousands conventions, currency symbols/words, k-suffix, integer minor units), date priority chain with documented weekday resolution (last = strictly past, this = on/after, bare = past-biased), first-at/from merchant + leading-merchant keyword rule, Task 2 keyword category reuse, income-hint type flip; "Type it" sheet mode prefills + review notice, never auto-saves, failure → use-as-note; `ai.nlQuickAddEnabled` flag + settings switch with fully-offline subtitle | `ae3c650` | 1589/1589 |
| 4. Insights v2 (anomaly detection >2σ, template monthly summary) | _pending_ | — | — |
| 5. (Optional) Remote LLM chat behind opt-in + own key | _pending_ | — | — |
