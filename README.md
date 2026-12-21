# Saving Jar

A warm, tactile savings companion for Android, iOS, web, and Windows. Saving Jar turns everyday goals into colorful, glass "jars" you fill with deposits — making financial progress feel physical, clear, and rewarding.

> **Note:** Saving Jar is a _progress tracker_. It records your savings goals and habits; it never moves or touches your real money.

![Flutter 3.47](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter)
![Dart 3.13](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart)
![Riverpod 3.5](https://img.shields.io/badge/Riverpod-3.5-2A5C8F)
![go_router 18](https://img.shields.io/badge/go__router-18-02569B)
![Tests 312](https://img.shields.io/badge/Dart_tests-312-4A9579)

> Saving Jar was ported from an Expo/React Native codebase to Flutter (October–November 2026). The transfer/backup wire format (`lib/transfer/transfer.dart`) is a faithful port of the original `shared/transfer.ts`, so QR codes and `.jarly` backups stay interchangeable across both generations of the app.

---

## Table of contents

- [What is Saving Jar?](#what-is-saving-jar)
- [Features](#features)
- [Tech stack](#tech-stack)
- [Architecture](#architecture)
- [Project structure](#project-structure)
- [Getting started](#getting-started)
- [Available commands](#available-commands)
- [Domain & data model](#domain--data-model)
- [Theming](#theming)
- [Testing & quality checks](#testing--quality-checks)
- [Design documentation](#design-documentation)
- [Conventions & notes](#conventions--notes)
- [License](#license)

---

## What is Saving Jar?

Saving Jar helps you set a savings goal (a "jar"), watch it fill as you add money, and stay consistent with optional recurring deposits and habit streaks. Each jar pairs an explicit saved amount, target amount, and percentage with a physical, animated jar visualization so progress always remains unambiguous.

The primary loop is intentionally short:

1. Open the **Home** dashboard.
2. Open a jar, tap its **+ Add** chip, or expand **Reminders** and select a jar.
3. Add a contribution and immediately see the jar fill.
4. Return to the dashboard with confidence.

---

## Features

- **Per-jar home reminders** — unfinished jars are ordered by their earliest deposit or deadline, with undated jars last. Tap **Reminders** on Home to see the list. Remaining amount, next deposit, and deadline appear on separate lines with a clear `+ Add` action.
- **Goal jars** — one-time goals with a target, optional deadline, emoji, and semantic accent color.
- **Habit jars** — repeatable savings on a daily, weekly, biweekly, or monthly cadence. Streaks credit one period at a time, ignore multiple deposits in the same period and undone entries, and allow one free missed period per calendar month. Visual fill shows progress in the current period instead of an invented lifetime target, and legacy habit JSON defaults safely to `daily`.
- **Gam3eya jars** — rotating savings circles (`kindGam3eya`) with member count, payout turn, instalment amount, cadence (`weekly`, `biweekly`, `monthly`), and local calendar start date. Pure domain math tracks current/paid rounds, missed instalments, catch-up amount, and month-clamped payout dates; Home surfaces `Missed` tags and Detail shows a turn tracker with one-tap catch-up deposit. Backups emit version 3 envelopes when any Gam3eya jar is included while keeping v1/v2 backward compatibility.
- **3-step create flow** — choose Goal, Habit, or Gam3eya with culturally relevant templates (Emergency fund, Travel, New phone, Gam3eya, Ramadan, Eid; Spare change, Coffee money, Round-ups, Future me), name and emoji/accent; enter an exact target, per-period amount, or Gam3eya instalment/circle/turn with a live maths card; then pick a deadline preset/custom date or month-year (goals), cadence (habits), or cadence + start date (Gam3eya).
- **Deposits, withdrawals & rollover** — record contributions and take money back out (withdrawals never undo milestones or streaks). The deposit sheet pairs a live-preview `JarVessel` with a decimal numeric keypad, preset chips (including repeat-last), pinned confirm/cancel actions, and exact minor-unit previews. Goal deposits cap at 100% and offer to roll the excess atomically into another active jar (or fill only the goal). Withdrawals offer `25%` / `50%` / `Withdraw all` chips and ask for confirmation on withdrawals of 75% or more. Funded goals can roll their balance into another jar in one atomic commit.
- **Quick deposit & urgency shelf** — Home displays active jars on a 2-column wooden shelf (1 column at narrow widths or large text), ordered by urgency (`Overdue` / `Due` → `Behind` → closest to full → `Done`) with status tags and a sibling `+ Add` button on each card. Dated goals show the weekly amount needed or remaining amount as the deadline approaches. Tapping a reminder opens the same deposit flow.
- **Recurring saving** — schedule automatic deposits on a daily, weekly, biweekly, or monthly cadence, with deterministic catch-up of missed occurrences.
- **Milestones** — progress is tracked at 25/50/75/100%, with a celebratory overlay and finite confetti burst (disabled under reduced motion) that auto-dismisses after 2.5 seconds into the Undo toast.
- **Progress tab (merged Insights + Activity)** — a single **Progress** tab pairs the streak + monthly summary line, a closest-to-full `JarVessel` spotlight (preferring unfinished jars), a compact glance strip, a 14-week daily deposit heatmap (`depositHeatmap`), 6-month contribution bars (with the current month highlighted in amber), a circular medal shelf (tappable for details/progress), and the filterable day-grouped activity ledger (jar, direction, and 7/30-day local date ranges). Legacy `/activity` and `/stats` routes redirect cleanly to `/progress`.
- **Badges & nudges** — a badge catalogue driven by the pure domain layer, plus deadline countdowns and pace hints.
- **Transaction correction** — tap a jar-history entry to edit its amount/date/note or inspect previous values. A linked Undo record preserves the audit trail and rejects duplicate reversals.
- **File backups** — save or choose a `.jarly` file in Profile, review its date/currency/jars/history and planned merge, then explicitly restore. Existing jars are kept; malformed, oversized, mixed-currency, or conflicting data is refused.
- **Savings plans** — integer weekly requirements, recent deposit pace, and estimated completion after deposits on two recent days. Plan metrics and behind-pace catch-up hints open the deposit sheet prefilled with that exact amount; funded goals offer a balance rollover action. Estimates are qualified and deadlines can be edited.
- **Personal reminders** — per-jar local time/weekdays, pause and one-day snooze; custom schedules stay separate from automatically recorded recurring deposits.
- **Device-to-device transfer** — move personal jars to a new phone over chained QR frames. No account, no server, no cable. Frames can also be shared as text.
- **App Lock** — unlock with your device's biometrics (fingerprint or face) with automatic fallback to your OS screen lock (PIN, pattern, or passcode) via `local_auth`. The app re-locks on foreground return and stays fail-closed while loading or if device authentication becomes unavailable. Existing PIN locks migrate automatically to biometric / device lock and clear legacy PIN records.
- **Reminders & salary-day prompt** — a daily 9 AM local savings check-in showing the active-jar total, local notifications for due recurring deposits, deadlines, and Gam3eya instalments, plus a configurable monthly **Salary-day prompt** (1st–31st or last day of month, clamped for short months). Notifications resync when the app opens or savings change, and survive reboots on Android.
- **Multi-currency display** — balances stay integer minor units; only the displayed symbol changes (USD, EUR, GBP, EGP, SAR, AED, JPY, INR, CAD, AUD).
- **Local-first persistence** — the ledger uses a native file or browser IndexedDB, with a one-generation backup and automatic migration from legacy formats.
- **Light / dark / system theming** — a white-first modern palette with warm, complete dark-mode tokens, persisted per user.
- **Tactile feedback** — haptics on success/error and confirmation for destructive actions.
- **Accessibility** — descriptive labels, explicit numeric progress, and large touch targets.

---

## Tech stack

| Layer           | Technology                                                                                                                        |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| App framework   | [Flutter](https://flutter.dev) 3.47 / Dart 3.13 — Material 3, no custom platform channels                                          |
| Routing         | [go_router](https://pub.dev/packages/go_router) 18 (`StatefulShellRoute` for the tab shell; the deep-link `?action=deposit` convention is preserved) |
| State           | [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) 3 (`AsyncNotifier` controllers over the pure domain)                 |
| Persistence     | Native ledger file or IndexedDB, `shared_preferences` (settings), `flutter_secure_storage` (legacy PIN cleanup)                 |
| App lock        | [local_auth](https://pub.dev/packages/local_auth) (biometrics + OS device lock) + the fail-closed policy in `lib/lock/lock_policy.dart` |
| Notifications   | `flutter_local_notifications` + `timezone` + `flutter_timezone` (schedule rebuild is cancel-all-then-schedule)                     |
| Backup I/O      | `share_plus` (native share sheet), `file_picker`, `package:web` (browser download/upload)                                          |
| QR transfer     | [qr](https://pub.dev/packages/qr) encoder rendered with a single-path `CustomPainter`                                              |
| Testing         | `flutter_test` — 312 tests over the pure domain, codecs, persistence, and widgets, plus targeted browser tests                      |
| Tooling         | `flutter_lints` 6, `flutter_launcher_icons`, `flutter_native_splash`                                                               |

---

## Architecture

The project is a **local-first Flutter app** with a go_router client and device-local ledger and settings storage.

```
┌────────────────────────────────────┐
│  Client (go_router + Riverpod)     │
│  lib/ui/  lib/state/  lib/domain/  │
│  - Screens & navigation            │
│  - Savings domain + controllers    │
│  - Device-local persistence        │
└────────────────────────────────────┘
```

Key decisions:

- **Domain logic is pure and isolated** behind `lib/domain/domain.dart`, the barrel export of focused modules (`money`, `jar`, `schedule`, `insights`, `presets`, `badges`, `transactions`, `reminder`, `time`, `util`). This layer has no Flutter or I/O imports, which keeps it fully unit-testable, and screens import only from the barrel so the split stays internal.
- **The Riverpod controllers** (`lib/state/savings_controller.dart`, `lib/state/settings_controller.dart`) are thin async notifiers around the pure domain layer, persisting to `KeyValueStorage` (`lib/data/key_value_storage.dart`). Appearance handling lives in `lib/state/providers.dart`.
- **All savings data is device-local.** Jars live only in on-device storage — there is no server and no account system.
- **Money is always integer minor units** (cents). Floats are never used for balances; see [Domain & data model](#domain--data-model).
- **The transfer codec is a faithful port of the RN app's** (`lib/transfer/transfer.dart` from the old `shared/transfer.ts`), so QR codes and `.jarly` backups remain interchangeable.

---

## Project structure

```
jarly/
├── android/  ios/  web/  windows/  # Platform hosts (all tracked)
├── lib/
│   ├── main.dart                   # Entry point: ProviderScope + JarlyApp
│   ├── app.dart                    # MaterialApp.router, theme, brightness bridge,
│   │                               #   lock gate / notification resync / storage warning
│   ├── core/                       # Formatting, hex-color helpers, QR matrix, theme tokens
│   │   ├── format.dart             #   money(minor, currency) via intl
│   │   ├── hex_color.dart          #   RN-style #RRGGBBAA helpers for ported call sites
│   │   ├── qr_matrix.dart          #   qr-package wrapper -> boolean module matrix
│   │   └── theme/                  #   palette.dart (light/dark tokens), jar_accents.dart
│   ├── domain/                     # PURE modules (barrel: domain.dart) — no Flutter, no I/O
│   ├── activity/                   # Pure day-grouping (activity_sections) + home reminders
│   ├── data/                       # KeyValueStorage, savings storage, settings repository
│   ├── state/                      # Riverpod controllers + providers (savings, settings, theme)
│   ├── lock/                       # Fail-closed app-lock policy
│   ├── notifications/              # Pure due-notification derivation
│   ├── transfer/                   # QR frame codec (transfer.dart), safe merge, .jarly backups
│   ├── services/                   # Platform plumbing: biometric_auth, ledger_storage, notifications, haptics, backup I/O
│   └── ui/
│       ├── app_theme.dart          # ThemeData built from the token palette
│       ├── router.dart             # go_router 3-branch shell (Jars, Progress, You) + legacy redirects
│       ├── screens/                # Home, Progress, Profile, Jar detail, New jar,
│       │                           #   Transfer hub/send/receive, Lock gate
│       └── widgets/                # JarVessel, ShelfJarCard, Gam3eyaCard, AmountKeypad, ConfettiOverlay, PaperTexture,
│                                   #   DepositHeatmap, MonthlyBars, MedalShelf, ActivityLedger,
│                                   #   sheets, ActionSheet, AppToast, QrCodeView, BackupPanel, ScreenContainer, ...
├── test/                           # flutter_test suite (one file per domain module/codec)
├── assets/
│   ├── fonts/                      # Offline-bundled Bricolage Grotesque & Instrument Sans TTFs + OFL licenses
│   └── images/                     # Home logo, paper-grain texture, launcher icons, and native splash
├── docs/superpowers/               # Design specs and implementation plans
├── analysis_options.yaml           # flutter_lints configuration
└── pubspec.yaml                    # Dependencies + icon/splash generator config
```

---

## Getting started

### 1. Install dependencies

**Flutter 3.47+** (Dart 3.13) is required. Platform SDKs are needed for the targets you build: Android SDK Platform 37 for Android, Xcode for iOS, Visual Studio with the "Desktop development with C++" workload for Windows, and any Chromium browser for web.

```bash
flutter pub get
```

### 2. Run the app

```bash
flutter run                     # picks a connected device
flutter run -d chrome           # web (no native toolchain needed)
flutter run -d windows          # Windows desktop
```

There is no backend and no `.env` file: the app is fully device-local, so a fresh clone runs as-is.

---

## Available commands

| Command                                   | Description                                                                        |
| ----------------------------------------- | ---------------------------------------------------------------------------------- |
| `flutter run`                             | Run on a connected device or emulator.                                             |
| `flutter analyze`                         | Static analysis (`flutter_lints` 6) — must be clean before committing.             |
| `flutter test`                            | Run the Dart test suite.                                                           |
| `dart format .`                           | Format the Dart code.                                                              |
| `flutter build web`                       | Release web bundle into `build/web`.                                               |
| `flutter build apk` / `flutter build ios` | Native release builds.                                                             |
| `flutter build apk --split-per-abi`       | Build a smaller release APK for each Android CPU architecture.                     |
| `dart run flutter_launcher_icons`         | Regenerate Android, web, and Windows launcher icons from `assets/images/` (config in `pubspec.yaml`).        |
| `dart run flutter_native_splash:create`   | Regenerate native splash screens from `assets/images/`.                            |

---

## Domain & data model

The savings domain lives in `lib/domain/` behind the `domain.dart` barrel, and is deliberately pure and framework-agnostic.

| Module                     | Responsibility                                                      |
| -------------------------- | -------------------------------------------------------------------- |
| `domain/money.dart`        | Minor-unit conversion, `intl` formatting, and amount input parsing.  |
| `domain/jar.dart`          | Jar/entry types, milestones, habit streaks, `applyEntry`.            |
| `domain/schedule.dart`     | Recurring-deposit catch-up and cadence maths.                        |
| `domain/gam3eya.dart`      | Gam3eya circle config, month-clamped round/payout dates, missed-instalment status. |
| `domain/insights.dart`     | Monthly charts, 14-week deposit heatmap, shelf urgency order/tags, deadline countdowns, pace, nudges. |
| `domain/presets.dart`      | One-tap deposit suggestions.                                         |
| `domain/badges.dart`       | Badge catalogue and progress.                                        |
| `domain/transactions.dart` | Corrections, Undo records, effective-entry derivation.               |
| `domain/reminder.dart`     | Personal reminder schedules (`nextReminderDates`).                   |

### Money

- All monetary values are **integer minor units** (cents). Changing the display currency never rescales a balance.
- `toMinor('25.50')` → `2550`; decimal text is parsed exactly through the safe minor-unit limit. `minorToDecimal(2550)` → `'25.50'` is the exact formatter for amount inputs.
- `parseAmountInput` validates amounts from the editors. It accepts decimal points and commas and grouped amounts with explicit cents, such as `1,234.56`. Signed, ambiguous, and over-precise values are rejected.
- Numeric `toMinor(25.5)` and `fromMinor(2550)` retain legacy floating-point conversion behavior; legacy v1/v2 numeric storage migration is unchanged. Use decimal text for user-entered amounts.
- `money(minor, currency)` formats integer whole units and cents separately via `intl`; the currency comes from settings and defaults to **USD**.

### Jar

A `Jar` has a `target`, `balance`, `accent` color, `icon`, `kind`, and optional `habitCadence`, `deadline`, `streak`, `recurring` rule, and an `entries[]` transaction log. For habit jars, `target` is the per-period amount and `habitCadence` is one of `daily`, `weekly`, `biweekly`, or `monthly` (missing or invalid values safely default to `daily`).

Optional deadlines accept ISO dates, ISO timestamps, and English month and year text such as `December 2026`. QR transfers and backups preserve these formats within the existing 40-character field.

- `kind: "goal"` — a one-time goal.
- `kind: "habit"` — a repeatable habit with a cadence-aware streak and current-period progress; habit milestones are never awarded.
- `kind: "gam3eya"` — a rotating savings circle with `gam3eya` config (`memberCount`, `yourTurn`, `instalmentAmount`, `cadence`, `startDate`), where `target = memberCount × instalmentAmount`.

### Milestones

- Levels: **25, 50, 75, 100%**.
- `crossedMilestones(...)` records _every_ level crossed by a single deposit, but skips levels already hit.
- Withdrawals never roll back milestones or streaks.

### Recurring deposits

- Cadences: `daily`, `weekly`, `biweekly`, `monthly`.
- `runDueRecurring(...)` deterministically applies missed occurrences and advances `nextDate` past "now", bounded to at most 366 occurrences per call. Startup skips a catch-up that would make the active savings total exceed safe integer precision.

### Persistence

`lib/state/savings_controller.dart` serializes mutations and publishes savings changes after the ledger write completes. `lib/data/savings_storage.dart` keeps `saving-jar:v3` and its one-generation backup (`saving-jar:v3:backup`) and reads legacy `v1`/`v2` stores (converting whole-currency values to minor units).

The ledger adapter copies existing v3 and backup values from preferences into a versioned record and preserves the original preferences. Native saves flush a sibling file before replacing `saving-jar-ledger.json` in application support storage. Browser saves await completion of an IndexedDB transaction using strict durability. Native interruption before replacement leaves the previous record readable. Physical power-loss behavior has not been verified.

An intentionally empty v3 list is preserved. If the current list is corrupt, the store tries its valid backup before older migrations and does not overwrite the corrupt source when recovery fails. Writes run in order; storage read/write failures show a persistent warning in the app.

Startup waits for the ledger and lock settings. If either cannot load, the recovery screen offers a retry against the original store and keeps the routes closed until both are ready.

Startup and foreground catch-up save recurring entries and the next scheduled date in the same ledger commit. Archiving suspends catch-up. Restoring an active rule starts a fresh cadence from the restore time.

Storage and import share ledger checks for safe amounts, funded historical withdrawals, and agreement with the opening balance. The active total must fit the safe integer limit. Archived jars remain outside that total until restored.

Non-jar settings live under their own keys, so clearing jars never clears preferences (`lib/data/settings_repository.dart`):

| Key                         | Contents                                                                                     |
| --------------------------- | --------------------------------------------------------------------------------------------- |
| `saving-jar:appearance`     | `light` / `dark` / `system`.                                                                   |
| `saving-jar:currency`       | Display currency code.                                                                         |
| `saving-jar:reminders`      | Reminder toggle.                                                                               |
| `saving-jar:salary-reminder`| Monthly salary-day prompt toggle.                                                              |
| `saving-jar:salary-day`     | Salary-day prompt day of month (`0` = last day of month, `1..31`).                             |
| `saving-jar:biometric-lock` | Biometric / device-lock app-lock toggle.                                                     |

Legacy PIN lock keys (`saving-jar:pin-lock`, `saving-jar:pin-attempts`, `saving-jar.app-lock.pin`) are migrated to `saving-jar:biometric-lock` (fail-closed if active) and removed on startup.

Lock, currency, and reminder settings update after a successful save. Enabling or disabling App Lock requires OS verification first.

---

## Theming

Theme tokens are defined in `lib/core/theme/palette.dart` and consumed by both `MaterialApp` (`lib/ui/app_theme.dart`) and the Riverpod palette provider.

- Modes: **light**, **dark**, **system** (default is `system`).
- The chosen mode is persisted (`saving-jar:appearance`); the app also bridges `MediaQuery.platformBrightnessOf` into the provider so non-Material widgets follow the OS.
- Jar accent colors (coral, amber, mint, ocean, berry, clay) have dedicated dark-scheme variants (`jarAccentDark`) so alpha-tinted chips stay legible.

Design tokens (`lib/core/theme/palette.dart`):

| Token        | Light     | Dark      |
| ------------ | --------- | --------- |
| `primary`    | `#22302B` | `#108068` |
| `background` | `#F6F0E4` | `#101A24` |
| `surface`    | `#FFFDF7` | `#182635` |
| `foreground` | `#22302B` | `#EEF2EC` |
| `muted`      | `#626657` | `#93A3AD` |
| `border`     | `#E3DDD0` | `#2A3A4A` |
| `success`    | `#0E7A62` | `#3FD3AE` |
| `warning`    | `#9A5B00` | `#F5B942` |
| `error`      | `#B3403B` | `#E98C85` |

Typography is bundled offline under `assets/fonts/`: **Instrument Sans** (400–700) for body/UI and **Bricolage Grotesque** (500, 700, 800) for display headings. A subtle static grain texture (`assets/images/paper-grain.png`) is painted behind screen content via `PaperTexture`.

---

## Testing & quality checks

The domain layer is the most heavily tested part of the codebase.

```bash
flutter test      # 322 tests
flutter analyze   # static analysis
dart format .     # formatting
```

All three checks run on every push to `master` and on every pull request via GitHub Actions (`.github/workflows/ci.yml`).

**Coverage (`test/`):**

- `money_test.dart`, `jar_test.dart` — money conversion, amount parsing, milestones, deposits/withdrawals, habit streaks.
- `jar_detail_screen_test.dart`, `deposit_sheet_phase2_test.dart` — exact large-amount previews, persisted deposits, note-only corrections, decimal keypad, cap-and-rollover atomic flow, large-withdrawal confirmation, plan-card quick-fill, and reduced-motion confetti.
- `accessibility_test.dart` — keyboard activation, focus restoration, contrast, and 200% text layout.
- `schedule_test.dart` — recurring catch-up boundaries.
- `insights_test.dart`, `shelf_order_test.dart`, `progress_phase3_test.dart`, `phase4_create_habit_test.dart`, `phase5_phase6_test.dart`, `badges_test.dart`, `presets_test.dart` — monthly charts, 14-week deposit heatmap, pace, shelf urgency order/tags, merged Progress tab and 3-tab navigation, 3-step goal/habit/Gam3eya creation, cadence streaks/grace, current-period habit progress, Gam3eya math/backup/UI, salary-day clamping, contrast & touch targets, backward-compatible JSON, badge thresholds, deposit presets.
- `transactions_test.dart` — safe corrections/Undo and audit history.
- `reminder_test.dart`, `due_notifications_test.dart`, `jar_reminders_test.dart` — reminder schedules, OS ping derivation, ordered home reminders.
- `activity_sections_test.dart` — local-day grouping, ordering, combined filters.
- `transfer_test.dart`, `transfer_merge_test.dart`, `backup_test.dart` — transfer validation (including frames produced by the original RN app), conflict-safe imports, bounded backup parsing.
- `savings_storage_test.dart` — empty-store preservation, backup recovery, ordered writes.
- `lock_policy_test.dart`, `lock_gate_test.dart` — lock policy, private route semantics, and focus across biometric/device-lock flows.
- `settings_controller_test.dart` — failed lock and preference writes, legacy PIN-lock migration and cleanup, and policy after restart.

---

## Design documentation

- [`design.md`](design.md) — mobile interface design plan: screen list, user flows, layout rules, visual components.
- [`docs/superpowers/specs/`](docs/superpowers/specs) — feature design specs (local notifications).
- [`docs/superpowers/plans/`](docs/superpowers/plans) — the implementation plans those specs were built from.

---

## Conventions & notes

- **Money math:** always integer minor units — never floats. Changing the display currency never rescales a balance.
- **Pure domain code stays pure.** `lib/domain/*` and `lib/transfer/*` take data and return data: no Flutter, no storage, no network. Import from `domain.dart`, not individual files, so the split stays internal.
- **Styles live in `lib/ui/`**, not in route widgets. Screens under `lib/ui/screens/` are routes to go_router; reusable pieces belong in `lib/ui/widgets/`.
- **Colors:** ported call sites build tints with the `hexAlpha`/`parseHex` helpers in `lib/core/hex_color.dart` (RN-style `#RRGGBBAA` suffixes). New code should prefer `Color(0xAARRGGBB)` or the palette directly.
- **All data is device-local.** Jars use the native ledger file or IndexedDB. Settings use `shared_preferences`. No custom PIN is stored (legacy PIN keys are removed on upgrade). There is no server, account system, or network dependency.
- **Biometrics & device lock** go through `lib/services/biometric_auth.dart` (`biometricOnly: false`). Web is a no-op there by design (`kIsWeb`).
- **Notifications** go through `lib/services/notification_service.dart`. Web is a no-op there by design (`notificationsSupported`); never touch the plugin from a code path that also runs on web without that guard.
- **Platform folders are tracked.** `android/` and `ios/` are normal Flutter hosts now — commit changes to them; their inner `.gitignore` files exclude generated artifacts (`local.properties`, Pods, ephemeral).
- Home bundles `assets/images/home-logo.png`, a 128-pixel copy of `icon.png` for the 32-point wordmark. When replacing the artwork, resize the new icon to update this copy. The native splash uses the same transparent source as the Android foreground.
- **Fonts are bundled offline** under `assets/fonts/` (`Instrument Sans` and `Bricolage Grotesque`, both OFL). Do not introduce runtime font fetching.
- **Paper grain texture** (`assets/images/paper-grain.png`) is a static tileable PNG rendered behind screens via `PaperTexture` in `ScreenContainer`.
- **Regenerate icons/splash** with the commands above after changing `assets/images/`; do not hand-edit generated launcher resources.

---

## License

Private / proprietary. No open-source license is provided in this repository.
