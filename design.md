# Saving Jar — Mobile Interface Design Plan

**Last updated:** 2026-12-21 (Replace custom PIN app lock with biometric + OS device-lock authentication)

## Experience direction

Saving Jar is a warm, tactile savings companion for portrait mobile use. The experience makes progress feel physical through colorful glass jars, visible liquid fills, tactile rounded cards, and a calm paper-like backdrop. Every visual progress cue is reinforced by an explicit saved amount, target amount, and percentage so the product remains clear and accessible.

The interface follows an iOS-native hierarchy: a quiet, content-led home screen, a persistent three-tab bottom bar (**Jars**, **Progress**, **You**), large touch targets, and sheets for focused actions. The primary user loop is intentionally short: open a jar, add a contribution, immediately see the jar fill, and return to the dashboard with confidence.

## Screen list

| Screen             | Primary content                                                                                                                                         | Core actions                                                                           |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Home               | Quiet total summary card, collapsible reminders for unfinished jars, 2-column urgency-ordered jar shelf with wooden planks, status tags, and per-jar `+ Add` chips | Open a jar, add money, create a jar, inspect the overview                              |
| Jar detail         | Accent-tinted jar hero, saved/target figures, remaining and deposit-count stat cards, progress, deadline, deposit/withdraw actions, tappable savings plan card (or `Gam3eyaCard` turn tracker with catch-up on Gam3eya jars), transaction history | Deposit, withdraw, manage recurring saving, catch up missed instalments, roll over balance, review activity |
| Create jar wizard  | 3 steps: Goal/Habit/Gam3eya + template, name, emoji and accent; exact target, per-period amount, or Gam3eya instalment/members/turn with live maths card; deadline presets/custom date, habit cadence, or Gam3eya cadence + start date | Create a goal, habit, or Gam3eya jar                                                   |
| Deposit sheet      | Live-preview jar vessel, preset/repeat-last chips (or withdraw chips), decimal numeric keypad, balance impact, overflow cap & rollover picker, pinned confirm footer | Add a manual contribution or withdrawal, roll excess past 100%, trigger progress feedback |
| Progress           | Quiet streak + monthly summary line, closest-to-full `JarVessel` spotlight, compact glance strip, 14-week deposit heatmap, 6-month contribution bars, tappable circular medal shelf, and filterable day-grouped activity ledger | Open the spotlight jar, inspect a medal's progress, filter or reset transaction history |
| Profile / settings | Theme (light/dark/system), saving reminders toggle, configurable salary-day prompt & day picker, biometric/device-lock app lock, default currency, archived jars | Change personal preferences, lock the app, restore or permanently delete archived jars |

## Core user flows

### Add money to a goal

The user opens the home screen, taps a reminder or a jar card's `+ Add` chip, or opens a jar card directly, then taps a preset, uses the decimal keypad, or types an amount and confirms the deposit. The deposit sheet updates a live `JarVessel` preview and the balance → new-balance percentage transition before confirmation, keeping the confirm/cancel actions pinned at the bottom on small screens. When a goal deposit exceeds the remaining target amount, it caps the jar at 100% and offers to roll the excess into another active unfinished jar (or just fill the goal) atomically. On withdrawal, quick chips (`25%`, `50%`, `Withdraw all`) are offered, and withdrawals of 75% or more require a second confirmation tap. Milestone celebrations display a finite confetti burst (disabled under reduced motion) and auto-dismiss after 2.5 seconds into the Undo toast.

### Correct or undo a recorded transaction

A success toast offers Undo for either deposits or withdrawals; milestone celebrations finish before its timer starts. Tapping an entry in a jar’s history opens its amount/date/note editor, previous values, and an Undo action. Corrections preserve original values with a correction timestamp. Undo adds a linked opposite entry instead of deleting data, and cannot be repeated. Both audit rows remain visible; statistics, pace, and habit streaks exclude reversed contributions. Corrections reject future/invalid dates, unsafe money, and changes that leave an effective historical withdrawal unfunded. Legacy starting balances are preserved.

### Recover from a file backup

Profile exports a versioned `.jarly` file containing all jars and history, including archived/completed jars, reminders, and correction records. Export uses a browser download or the native share sheet; the user chooses where to save it. Restore picks a local file, validates its bounded contents, and previews export date, currency, counts, balance and merge outcome before an explicit Restore. Conflicts and mismatched currencies are refused atomically; unrelated local jars remain. App security settings are excluded. Backup files contain readable savings data and should be kept private.

### Create a goal or habit jar

The user opens the 3-step create wizard from the dashboard. Step 1 chooses Goal or Habit, offers starter templates (Emergency fund, Travel, New phone, Gam3eya, Ramadan, Eid; Spare change, Coffee money, Round-ups, Future me), and sets a custom name, emoji, and accent. Step 2 collects an exact decimal target (goal) or per-period amount (habit) with a live maths card. Step 3 offers deadline presets plus a custom date or month-year field (goal), or a Daily/Weekly/Every 2 weeks/Monthly cadence picker (habit). The preview updates throughout the flow. Creating a goal ends with `Put it on the shelf`; creating a habit ends with `Start the habit` and no deadline. On creation, the jar appears immediately in the collection and is available for deposits.

Habit jars never invent a lifetime finish line: their vessel fill and percentage reflect progress in the current period (`today`, `this week`, `these two weeks`, or `this month`), detail omits 25/50/75 milestone lines, and streak copy uses the cadence unit (`day`, `week`, `two-week`, `month`). Multiple deposits in one period count once, undone entries are excluded, and each calendar month allows one free missed period. Legacy habit jars without a cadence default to `daily`.

Gam3eya jars (`kindGam3eya`) track a rotating savings circle with member count, your payout turn, instalment amount, cadence (`weekly`, `biweekly`, `monthly`), and local calendar start date. Monthly dates anchor to the original day-of-month so short months clamp without drifting. Home surfaces `Missed` tags ahead of ordinary jars; Detail renders `Gam3eyaCard` with a segmented turn tracker, payout countdown, and a one-tap `Catch up` action prefilling the deposit sheet.

### Accessibility and salary-day reminders

Profile includes a **Salary-day prompt** switch with a selectable day-of-month (`1st`–`31st` or `Last day`), clamping short months and scheduling a dedicated local notification. Interactive controls (`+ Add`, `New jar`, theme switcher, Profile rows, wizard chips, and `AppToast` Undo) use `Pressable`, explicit `Semantics` (`toggled`, `selected`, `liveRegion`), ≥ 48×48dp touch targets, and dark-mode-legible foreground/background pairings. Arabic RTL localization and Arabic-Indic numerals remain deferred to a follow-up release.

### Check progress and activity

The user opens a jar card to see its physical jar visualization paired with saved, target, and percentage values. The detail screen exposes recent contributions and a focused activity link rather than overwhelming the dashboard with dense financial data.

New jars require a positive target in the selected currency. Amount conversion and deposits reject values outside safe integer minor-unit precision. A new or changed recurring schedule starts at its next cadence; resuming a paused schedule also begins from the resume time. Monthly dates clamp to the last valid day of the month, and bounded catch-up retains the first unapplied date for the next pass.

Due recurring entries and their next scheduled date are saved together on startup and foreground return. Archive suspends automatic contributions. Restore starts the next cadence from the restore time, and manually paused rules stay paused. The editor opens with the saved amount and cadence. Invalid stored schedules stay paused until repaired.

Accepted decimal amounts, currency displays, and amount prefills preserve exact cents through the supported limit of 90,071,992,547,409.91. Editing only a transaction note preserves its amount; target edits, presets, and recurring amount hints use the same exact decimal formatter.

Amount fields accept `1234.56`, `1234,56`, and grouped values with cents such as `1,234.56`. Ambiguous, signed, or over-precise input stays visible with guidance and cannot be saved.

Date-only deadlines (`YYYY-MM-DD`) and month-year deadlines (for example, `December 2026`) resolve to local calendar days. Countdown and pace calculations compare calendar dates so midnight and daylight-saving changes do not shift a deadline by a day.

Create, edit, QR transfer, and backup accept the same optional deadline formats, including ISO timestamps. The edit sheet explains how to replace or clear an invalid saved deadline.

If local jar storage cannot be read or a save fails, a persistent warning explains the problem. A failed mutation preserves the previously saved balance and leaves the transaction draft available to retry. Valid empty stores stay empty, and corrupt current data is not copied over a valid recovery backup.

The app shows a loading state while the ledger and security settings open. If either is unavailable, a retry screen keeps the savings routes closed. After loading, the app lock applies the saved policy and stays closed when device authentication is unavailable. Transfers reject invalid money and mixed code sessions; imports require matching currency and preserve local jars when histories conflict.

### Saving plans and activity filters

Jar details show an integer weekly amount based on actual calendar days left, recent deposits averaged over 28 days, and a qualified finish estimate after deposits on two separate recent days. A deadline within six days shows the full remaining amount by the deadline; due-today, overdue, undated and funded states have specific copy. The weekly/remaining amounts and behind-pace catch-up hints are one-tap actions that open the deposit sheet prefilled with that exact minor-unit amount. Funded goal jars offer a `Roll into another jar` action that transfers the full balance atomically. The estimate may use the recurring schedule and can be delayed by withdrawals. Jar options allow editing or clearing the deadline. Progress merges the former Insights and Activity tabs behind a single tab. Activity filters sit beneath the insights cards (and legacy `/activity` routes scroll directly to Recent activity), combining jar, direction, and all/7/30-day local date ranges; Reset restores the full log and no-match states differ from no-history states.

### Gentle support: reminders and OS notifications

Home provides one compact reminder card per active, unfinished jar (`jarReminders`), ordered by the earliest active deposit or deadline, with undated jars last. The Reminders button starts collapsed. Opening it builds the list and announces the expanded state to assistive technology. Remaining savings, next scheduled deposit (when active), and deadline (when set) appear on separate lines. Each reminder has a visible `+ Add` action and opens that jar's deposit sheet. These cards stay available independently of the OS notification toggle. Completed and archived jars never remind. OS local notifications also include a daily 09:00 local savings check-in with the total balance from active jars, plus at most one due-deposit or due-day deadline ping per jar using default reminders. The total reflects the latest app sync; local notifications cannot refresh savings while the app is closed.

The schedule is rebuilt on every app foreground and on every jars/settings change (cancel-all-then-schedule, so edits and deposits self-heal). Scheduling waits for both savings and settings to hydrate, and overlapping rebuilds coalesce so the latest setting wins. Scheduler errors go through the existing error capture; permission-check failures show an in-app notice. The Profile toggle requests OS permission on enable; denial leaves the toggle off with a note pointing at system Settings, and disabling is an instant kill-switch. Web is a no-op; Android uses a `reminders` channel. No push or background tasks.

Personal reminder settings start collapsed in jar detail. A labeled Set/Edit action exposes 24-hour local time, weekdays, enable/pause, one-day snooze and clear snooze. Saving preserves the pause state; these reminders never record deposits or change automatic recurring saving. The global Profile toggle and OS permission still govern native delivery; web only saves settings. Custom schedules share 63 one-shot OS slots, allocated round-robin across eligible jars, plus the separate repeating 09:00 summary. The queue is replenished on foreground and jar/settings changes; the app must be reopened before it is exhausted and after timezone changes. With more than 63 eligible jars, some jars have no queued slot. Local times skipped by daylight saving are omitted. Existing jars without custom settings keep their prior due-deposit/deadline behavior.

### Lock, currency, and archiving

Profile holds theme, default currency, and App Lock. App Lock uses a single toggle backed by OS biometrics with automatic fallback to the device screen lock (PIN, pattern, or passcode) via `local_auth` (`biometricOnly: false`). On web or devices without a configured screen lock, the toggle stays disabled with explanatory copy. Existing active legacy PIN locks migrate automatically to biometric / device lock before removing old PIN keys. Archiving removes a jar from active goals while keeping its history available in Profile.

Lock settings reflect the saved policy. Both enabling and disabling App Lock require OS verification first. Returning from the background requires fresh verification. If verification fails or saving fails, the switch reflects the protection still in effect.

While locked, only the lock screen is available to assistive technology, pointer input, and keyboard focus. Unlock restores the previous route focus when that control is still available.

Restore and automatic contributions use the full active balance to check the supported savings limit. A refused change leaves the saved ledger intact.

## Layout and interaction rules

Home opens with the jar wordmark, the original greeting, and a shortcut to Profile. A quiet surface summary card formats the total in the selected currency alongside active jar count and weekly additions. Reminders open on demand and each row leads to its jar's deposit sheet. Dated, unfinished goals show the weekly amount needed or the balance remaining by a deadline within six days.

Active jars render on a two-column shelf (`ShelfJarCard`) with wooden shelf planks beneath each jar, collapsing to a single column on narrow widths (`< 340dp`) or large text (`> 1.3x`). Cards are ordered by urgency (`shelfOrder`): overdue and due soon first (earliest first, overdue before due), then behind pace, then remaining unfunded jars by progress descending, and funded jars last. Status tags surface `Overdue`, `Due`, `Behind`, and `Done` states. Each card shows its saved amount, target, percentage, optional dated pace, and habit streak. Opening a jar and tapping `+ Add` are separate sibling touch targets (at least 44 points high). An empty dashboard shows the jar illustration and a Create your first jar button. The web startup background follows the device’s color scheme while Flutter loads. Android retains its branded native splash and adaptive launcher artwork.

Focused entry tasks use bottom sheets with clear cancellation and confirmation actions. Money fields use a large numeric treatment, adequate contrast, and clear currency labels. Deposits show a live preview row (current balance → new balance, with the resulting percentage) while withdrawals preview the remaining balance, so both directions are unambiguous before committing. Icons support labels rather than replacing them. Primary controls provide restrained press feedback; destructive actions remain visually distinct and must require confirmation.

A deposit or withdrawal confirmation can save one transaction. A failed save leaves the draft ready to retry. Cancelling clears the amount and note.

Progress opens with a quiet cadence-aware streak and monthly summary line, a closest-to-full spotlight card (preferring unfinished active goal jars with a small `JarVessel`; habits and all-full states stay safe), a compact total/completed/deposits strip, a 14-week deposit heatmap (`DepositHeatmap` using `palette.success` alpha tiers and an amber today ring), 6-month contribution bars (`MonthlyBars` with the current month in a warm amber gradient and a clean baseline when empty), a circular medal shelf (`MedalShelf` with 2–4 responsive columns and a detail bottom sheet on tap), and the filterable day-grouped activity ledger (`ActivityFilterBar` + `ActivityGroupCard`). Filter choices appear in sheets, selected values appear on the chips, and Reset clears all selections. The filter bar wraps at large text sizes.

Core controls support Tab traversal with a visible focus outline and activate with Enter or Space. Opening a deposit or withdrawal sheet moves focus to its amount field. Dismissing it restores the previous control. Tab labels, money actions, and Insights charts can grow or wrap as text size increases.

Below the jar-detail hero sit two compact stat cards — **Remaining** (amount to goal; **This period** for habits) and **Deposits** (contribution count) — giving at-a-glance momentum without opening the activity log. Habit detail shows a habit streak chip and a **Habit rhythm** savings card instead of goal pace/deadline copy.

## Color choices

The neutral app base is warm paper with dark forest-ink accents: background **#F6F0E4**, elevated surface **#FFFDF7**, primary/action ink **#22302B**, secondary ink **#626657**, and soft border **#E3DDD0**. Semantic colors are **#0E7A62** (success), **#9A5B00** (warning), and **#B3403B** (error). Six jar accents provide identity without changing application chrome: coral **#DE7D68**, amber **#E5B847**, mint **#73BDA3**, ocean **#6FA8BF**, berry **#B981AB**, and clay **#B68767**.

Dark mode uses the **Night shelf** palette: **#101A24** for the canvas, **#182635** for surfaces, **#EEF2EC** for primary text, deep teal **#108068** for the action color (preserving contrast with existing light button text), **#93A3AD** for muted text, **#2A3A4A** for borders, and bright accents (**#3FD3AE** success, **#F5B942** warning, **#E98C85** error). Jar colors remain recognizable in both themes.

A subtle static tileable PNG (`assets/images/paper-grain.png`) renders behind screen content via `PaperTexture` at full opacity in light mode and half opacity in dark mode — avoiding expensive runtime blend layers.

## Typography

Fonts are bundled offline under `assets/fonts/` (no runtime fetching):

- **Bricolage Grotesque** (weights 500, 700, 800) for display titles and headings (`displaySmall`, `headlineMedium`, `headlineSmall`, `titleLarge`).
- **Instrument Sans** (weights 400, 500, 600, 700) as the default body and UI font.

The Jarly launcher mark uses the same warm visual language at a smaller scale: a bold cocoa field, pale jar glass, teal savings fill, coral lid, and gold coin. The jar silhouette, liquid line, and coin are intentionally oversized and high-contrast so the mark remains recognizable in launcher grids and adaptive-icon masks.

## Visual components

The shared jar vessel (`JarVessel`) clips its liquid to the glass chamber, tops it with a wooden lid gradient, and places the category badge on the shoulder. Empty jars show glass and reflected light. A finite arrival/deposit slosh and rising bubbles settle inside the liquid painter, crossed milestone lines (25/50/75%) brighten, and dark mode adds a soft accent glow. All motion is finite (no infinite idle loops) and disabled under reduced motion, placing the liquid at its new level immediately. The amount and percentage give the visible progress alongside the illustration.

## Implementation decisions

Savings data is device-local. The native ledger file or browser IndexedDB holds `saving-jar:v3` and its one-generation backup, with migration from older preference stores. The PIN record uses secure storage on native. Money is always integer minor units. Withdrawals never roll back milestones or streaks. Recurring rules (daily/weekly/biweekly/monthly, pausable) catch up deterministically, capped at 366 occurrences per call. The main navigation consists of **Jars**, **Progress**, and **You** tabs (legacy `/activity` and `/stats` redirect to `/progress` and `/profile` redirects to `/you`), with jar detail and creation/deposit experiences presented as routes or bottom sheets. Backup envelopes are written as version 2 and still accept version 1 files; local JSON stays backward compatible via optional `habitCadence` with a `daily` default, and the QR transfer wire format is unchanged. Progress derives entirely from local entries (14-week `depositHeatmap`, 6-month `monthlyDeposits`, streaks, closest unfinished goal, badges, and day-grouped activity). There is no server.

The app is implemented in Flutter 3.47 (Material 3) with go_router navigation, Riverpod controllers over a pure Dart domain layer, and flutter_local_notifications for reminders. The visual system above is reproduced 1:1: the same tokens, sheet behaviour, press feedback (opacity + 0.98 scale), and jar vessel animation as the original React Native build. Launcher icons and the native splash are generated from the same brand assets.
